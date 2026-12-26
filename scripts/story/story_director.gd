class_name StoryDirector
extends RefCounted
## Director de la historia (SOLO el servidor lo usa). Logica pura: no toca la red ni el disco.
##
## Ejecuta una escena de StoryScenes operacion por operacion y devuelve ORDENES (Dictionary con "cmd") que
## Game ejecuta: say, tp, flags, fx, pick_open, pick_state, pick_close, give, battle, step, done.
## Cuando una operacion hay que esperarla (un dialogo que los dos deben cerrar, un temporizador, la
## eleccion de inicial, un combate) el director se detiene hasta recibir la respuesta correspondiente.
##
## Reglas de seguridad:
##  - Solo hay UNA escena a la vez y solo corre con los dos jugadores conectados.
##  - Si alguien se cae (interrupt) la escena se PAUSA; al volver (resume) sigue desde el ultimo punto
##    de reanudacion (op "cp"), no desde un punto intermedio cualquiera.
##  - El paso de la historia solo cambia con la op "step" (se guarda en ese momento): lo que no llego a un
##    "step" se repite entero, asi nunca se queda a medias.

var step := 0
var picks: Array = ["", ""]                 # elecciones de la pantalla de iniciales (aun sin guardar)
var twins: Dictionary = {"dante": "", "dalia": ""}
var flags: Dictionary = {}                  # marcas visuales activas (aves, maletin...)
var scene := ""
var running := false
var paused := false
var wait_kind := ""                         # "" | "ack" | "timer" | "pick" | "battle" | "closed"

var _ops: Array = []
var _i := 0                                 # siguiente operacion
var _cp := 0                                # punto de reanudacion
var _resume_at := -1                        # si >= 0, la reanudacion va a esta operacion en vez de a _cp
var _seq := 0
var _need: Array = [0, 1]
var _acked: Dictionary = {}
var _closed: Dictionary = {}
var _timer := 0.0
var _battle_i := -1


## Carga el estado guardado en el mundo ({step, picks, twins}).
func load_state(story: Dictionary) -> void:
	step = int(story.get("step", 0))
	var p: Array = story.get("picks", ["", ""])
	picks = [str(p[0]), str(p[1])] if p.size() == 2 else ["", ""]
	var tw: Dictionary = story.get("twins", {})
	twins = {"dante": str(tw.get("dante", "")), "dalia": str(tw.get("dalia", ""))}
	flags = {}
	running = false
	paused = false
	wait_kind = ""
	scene = ""


func state() -> Dictionary:
	return {"step": step, "picks": picks.duplicate(), "twins": twins.duplicate()}


## Hay una escena en marcha (o pausada): los controles de los jugadores estan bloqueados.
func is_locked() -> bool:
	return running


## Empieza una escena. `slots`: los huecos conectados (deben ser los dos). Devuelve las ordenes iniciales.
func start(scene_name: String, slots: Array = [0, 1]) -> Array:
	if running:
		return []
	var ops := StoryScenes.scene(scene_name)
	if ops.is_empty() or slots.size() < 2:
		return []
	scene = scene_name
	_ops = ops
	_i = 0
	_cp = 0
	_resume_at = -1
	_battle_i = -1
	_need = slots.duplicate()
	running = true
	paused = false
	wait_kind = ""
	return _run()


## Alguien se cayo. Un combate en curso se las arregla solo (Game lo pausa); lo demas se pausa aqui.
func interrupt() -> void:
	if not running or paused:
		return
	if wait_kind == "battle":
		return
	if wait_kind == "closed":
		_resume_at = _i          # el combate ya termino: al volver se sigue DESPUES del combate
	paused = true
	wait_kind = ""


## Este jugador aun tiene que cerrar el dialogo en curso.
func owes_ack(slot: int) -> bool:
	return running and not paused and wait_kind == "ack" and _need.has(slot) and not _acked.has(slot)


## Los dos estan otra vez. Sigue desde el ultimo punto de reanudacion.
func resume(slots: Array = [0, 1]) -> Array:
	if not running or not paused or slots.size() < 2:
		return []
	paused = false
	_need = slots.duplicate()
	_i = _resume_at if _resume_at >= 0 else _cp
	_resume_at = -1
	wait_kind = ""
	return _run()


func tick(dt: float) -> Array:
	if not running or paused or wait_kind != "timer":
		return []
	_timer -= dt
	if _timer > 0.0:
		return []
	wait_kind = ""
	return _run()


## Un jugador cerro el dialogo `seq`.
func ack(slot: int, seq: int) -> Array:
	if not running or paused or wait_kind != "ack" or seq != _seq or not _need.has(slot):
		return []
	_acked[slot] = true
	for s in _need:
		if not _acked.has(s):
			return []
	wait_kind = ""
	return _run()


## Un jugador elige inicial. Devuelve {"ok", "reason", "cmds"}.
func pick(slot: int, species: String) -> Dictionary:
	if not running or paused or wait_kind != "pick" or slot < 0 or slot > 1:
		return {"ok": false, "reason": "no_toca", "cmds": []}
	if not StoryData.is_starter(species):
		return {"ok": false, "reason": "invalido", "cmds": []}
	if str(picks[slot]) != "":
		return {"ok": false, "reason": "ya_elegiste", "cmds": []}
	if str(picks[1 - slot]) == species:
		return {"ok": false, "reason": "ocupado", "cmds": []}
	picks[slot] = species
	var cmds: Array = [{"cmd": "pick_state", "picks": picks.duplicate()}]
	if str(picks[0]) != "" and str(picks[1]) != "":
		wait_kind = ""
		cmds.append({"cmd": "pick_close"})
		cmds.append_array(_run())
	return {"ok": true, "reason": "", "cmds": cmds}


## El combate de la historia termino (resultado "win"/"lose"). Falta que ambos cierren la pantalla.
func battle_ended(won: bool) -> void:
	if running and wait_kind == "battle":
		wait_kind = "closed"
		_closed = {}
		if not won:
			# No deberia pasar (los jugadores estan protegidos); si pasa, se repite el combate.
			_resume_at = _battle_i


## Un jugador cerro la pantalla de combate.
func battle_closed(slot: int) -> Array:
	if not running or paused or wait_kind != "closed" or not _need.has(slot):
		return []
	_closed[slot] = true
	for s in _need:
		if not _closed.has(s):
			return []
	wait_kind = ""
	if _resume_at >= 0:
		_i = _resume_at
		_resume_at = -1
	return _run()


## El combate se cancelo (el companero no volvio a tiempo): la escena se pausa y repetira el combate.
func battle_aborted() -> void:
	if running and (wait_kind == "battle" or wait_kind == "closed"):
		paused = true
		wait_kind = ""
		_resume_at = _battle_i


# ---------------------------------------------------------------- interior

func _run() -> Array:
	var cmds: Array = []
	var guard := 0
	while running and not paused and wait_kind == "" and _i < _ops.size() and guard < 500:
		guard += 1
		var op: Dictionary = _ops[_i]
		_i += 1
		_exec(op, cmds)
	return cmds


func _finish(cmds: Array) -> void:
	running = false
	paused = false
	wait_kind = ""
	scene = ""
	cmds.append({"cmd": "done"})


func _wait_timer(sec: float) -> void:
	_timer = sec
	wait_kind = "timer"


func _exec(op: Dictionary, cmds: Array) -> void:
	match str(op["op"]):
		"say":
			_seq += 1
			_acked = {}
			wait_kind = "ack"
			var t := str(op["text"])
			cmds.append({"cmd": "say", "seq": _seq, "who": [str(op["who"]), str(op["who"])], "texts": [t, t]})
		"each":
			_seq += 1
			_acked = {}
			wait_kind = "ack"
			var who: Array = op["who"]
			var text: Array = op["text"]
			cmds.append({"cmd": "say", "seq": _seq, "who": [str(who[0]), str(who[1])], "texts": [str(text[0]), str(text[1])]})
		"tp":
			var maps: Array = op["maps"]
			var tiles: Array = op["tiles"]
			var face: Array = op["face"]
			var sec := float(op.get("sec", 0.7))
			cmds.append({"cmd": "tp", "maps": maps.duplicate(), "tiles": tiles.duplicate(true), "faces": face.duplicate(), "sec": sec})
			_wait_timer(sec)
		"flags":
			if bool(op.get("clear", false)):
				flags = {}
			var setf: Dictionary = op.get("set", {})
			for k in setf:
				if bool(setf[k]):
					flags[str(k)] = true
				else:
					flags.erase(str(k))
			cmds.append({"cmd": "flags", "flags": flags.duplicate()})
		"fx":
			cmds.append({"cmd": "fx", "name": str(op["name"]), "text": str(op.get("text", "")), "sec": float(op.get("sec", 0.8))})
			_wait_timer(float(op.get("sec", 0.8)))
		"wait":
			_wait_timer(float(op.get("sec", 0.5)))
		"cp":
			_cp = _i
		"pick":
			picks = ["", ""]
			wait_kind = "pick"
			cmds.append({"cmd": "pick_open", "picks": picks.duplicate()})
		"twins":
			var dante := StoryData.counter_pick(str(picks[0]), [str(picks[0]), str(picks[1])])
			var dalia := StoryData.counter_pick(str(picks[1]), [str(picks[0]), str(picks[1]), dante])
			twins = {"dante": dante, "dalia": dalia}
		"give":
			cmds.append({"cmd": "give", "picks": picks.duplicate(), "twins": twins.duplicate()})
		"gift":
			cmds.append({"cmd": "gift", "gift": op.duplicate(true)})
		"battle":
			_battle_i = _i - 1
			wait_kind = "battle"
			cmds.append({"cmd": "battle", "kind": str(op["kind"])})
		"step":
			step = int(op["to"])
			cmds.append({"cmd": "step", "step": step})
		"end":
			_finish(cmds)
