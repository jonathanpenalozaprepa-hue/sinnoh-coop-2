extends Node
## Prueba de integracion del servidor con el juego REAL (autoloads Net y Game) y un companero simulado
## (id 2, sin red: lo que el servidor le mandaria llega a _sink). Cubre puertas, NPC, carteles, guardado y
## TODO el capitulo 1: intro, zona del laboratorio, escena del lago, eleccion de inicial, combate contra los
## Starly, regreso al laboratorio, caidas del companero en mitad de una escena y encuentros salvajes.
## Se ejecuta como ESCENA (los autoloads no existen con "-s"):
##   godot --headless --path . res://tests/test_game_sim.tscn
## Abre un servidor ENet local en el puerto 7777.

const GUEST_ID := "bbbb2222"

var _fails := 0
var _checks := 0
var _dialogs: Array = []        # cartel/NPC del anfitrion: [hablante, texto, mirada, indice]
var _says: Array = []           # dialogos de escena del anfitrion: [seq, hablante, texto]
var _guest: Array = []          # lo que el servidor manda al companero (id 2): [metodo, argumentos]
var _fx: Array = []             # efectos de escena del anfitrion: [nombre, texto, seg]
var _picks_log: Array = []      # eventos de la pantalla de eleccion del anfitrion: [tipo, dato]
var _resets := 0
var _gate_events: Array = []


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _ready() -> void:
	await get_tree().process_frame
	await _run()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# ---------------------------------------------------------------- ayudas

func _sink(peer: int, method: String, args: Array) -> void:
	if peer == 2:
		_guest.append([method, args])


func _guest_msgs(method: String) -> Array:
	var out: Array = []
	for m in _guest:
		if str((m as Array)[0]) == method:
			out.append((m as Array)[1])
	return out


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait_until(cond: Callable, max_frames: int = 300) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return bool(cond.call())


func _wait_idle(id: int) -> void:
	for i in 200:
		await get_tree().physics_frame
		var p: Dictionary = Game._players[id]
		if not bool(p["moving"]) and p["input"] == Vector2i.ZERO:
			return


func _walk_peer(id: int, dir: Vector2i, steps: int) -> void:
	Game._apply_input(id, dir)
	await get_tree().create_timer(Game.STEP_TIME * steps - 0.08).timeout
	Game._apply_input(id, Vector2i.ZERO)
	await _wait_idle(id)


func _place(id: int, map_id: String, tile: Vector2i, facing: Vector2i) -> void:
	var p: Dictionary = Game._players[id]
	p["map"] = map_id
	p["tile"] = tile
	p["from"] = tile
	p["to"] = tile
	p["pos"] = Vector2(tile * Game.TILE)
	p["moving"] = false
	p["input"] = Vector2i.ZERO
	p["facing"] = facing


## Salta las esperas de la escena (en vez de esperar de verdad).
func _skip_timers() -> void:
	var d: StoryDirector = Game._director
	if d.running and not d.paused and d.wait_kind == "timer":
		Game._story_exec(d.tick(100.0))


## Hace de los dos jugadores: cierra los dialogos de la escena hasta que se detiene en una eleccion o un combate,
## o termina. Devuelve true si la escena sigue en marcha. `only`: si se indica, se detiene en cuanto deja de ser
## esa escena (el servidor arranca solo la siguiente en cuanto termina la anterior).
func _pump_scene(only: String = "", max_frames: int = 800) -> bool:
	for i in max_frames:
		await get_tree().physics_frame
		_skip_timers()
		var d: StoryDirector = Game._director
		if not d.running or (only != "" and d.scene != only):
			return false
		if d.paused:
			continue
		match d.wait_kind:
			"ack":
				var seq: int = d._seq
				Game.scene_ack(seq)
				Game._server_scene_ack(2, seq)
			"pick", "battle", "closed":
				return true
	return true


var _mark := 0


func _waiting_ack() -> bool:
	_skip_timers()
	return Game._director.wait_kind == "ack"


func _says_grew() -> bool:
	_skip_timers()
	return _says.size() > _mark


func _scene_is(name: String) -> bool:
	return Game._director.running and Game._director.scene == name


func _says_text() -> String:
	var out := ""
	for s in _says:
		out += str((s as Array)[2]) + "\n"
	return out


func _find_tile(map_id: String, ch: String) -> Vector2i:
	var m: MapDef = MapData.get_map(map_id)
	for y in m.height():
		for x in m.width():
			if m.tile_at(Vector2i(x, y)) == ch:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- prueba

func _run() -> void:
	Game.dialog_received.connect(func(speaker, text, face, idx): _dialogs.append([speaker, text, face, idx]))
	Game.scene_say.connect(func(seq, speaker, text): _says.append([seq, speaker, text]))
	Game.scene_fx.connect(func(n, t, s): _fx.append([n, t, s]))
	Game.scene_pick_open.connect(func(p): _picks_log.append(["open", p]))
	Game.scene_pick_state.connect(func(p): _picks_log.append(["state", p]))
	Game.scene_pick_close.connect(func(): _picks_log.append(["close", null]))
	Game.scene_pick_denied.connect(func(r): _picks_log.append(["denied", r]))
	Game.scene_reset.connect(func(): _resets += 1)
	Game.gate_wait_changed.connect(func(w): _gate_events.append(w))
	Game._net_sink = _sink

	var w: Dictionary = WorldSave.new_world("Sim")
	Game.pending_world = w
	Net.host()
	await _frames(10)
	_check(Game._players.has(1), "el anfitrion aparece en el mundo")
	var p: Dictionary = Game._players[1]
	_check(str(p["map"]) == "casa_roja" and p["tile"] == Vector2i(5, 7), "un mundo nuevo empieza dentro de su casa (%s %s)" % [str(p["map"]), str(p["tile"])])
	_check(Game.story_step == 0 and not Game.scene_active and not Game.has_teams(), "paso 0, sin escena y sin Pokemon")
	var snap: Dictionary = Game._build_snapshot()
	_check((snap[1] as Array).size() == 6 and int((snap[1] as Array)[5]) == MapData.index_of("casa_roja"), "la instantanea lleva el indice de mapa")

	# --- eleccion de chico/chica: solo una vez, se guarda y viaja en el reparto
	_check(WorldSave.slot_body(Game._world, 0) == -1, "al empezar no hay aspecto elegido")
	Game.choose_body(1)
	_check(WorldSave.slot_body(Game._world, 0) == 1, "se guarda el aspecto elegido (chica)")
	Game.choose_body(0)
	_check(WorldSave.slot_body(Game._world, 0) == 1, "no se puede cambiar una vez elegido")
	Game.choose_body(7)
	_check(WorldSave.slot_body(Game._world, 0) == 1, "un valor invalido se ignora")
	_check(int((Game.roster[1] as Dictionary).get("body", -9)) == 1, "el reparto lleva el aspecto")

	# --- con el anfitrion solo la historia no avanza
	await _frames(40)
	_check(not Game._director.running and Game.story_step == 0, "con el anfitrion solo la historia no avanza")

	# --- hablar con la mama: esta en (9,6) de la casa roja
	var room: MapDef = MapData.get_map("casa_roja")
	_place(1, "casa_roja", Vector2i(8, 6), Vector2i.RIGHT)
	_dialogs.clear()
	Game.request_interact()
	await get_tree().process_frame
	_check(_dialogs.size() == 1, "A frente a un NPC abre un dialogo")
	if _dialogs.size() == 1:
		var d: Array = _dialogs[0]
		_check(str(d[0]) == "Mamá" and int(d[3]) == 0, "habla Mama")
		_check(d[2] == Vector2i.LEFT, "el NPC se gira hacia el jugador")
		_check(not str(d[1]).contains("{"), "los marcadores {..} se reemplazan: %s" % str(d[1]).left(60))
	_dialogs.clear()
	_place(1, "casa_roja", Vector2i(8, 5), Vector2i.LEFT)
	Game.request_interact()
	await get_tree().process_frame
	_check(_dialogs.is_empty(), "A frente a nada no abre dialogo")
	_check(not _all_text(room).contains("anos "), "los dialogos usan la enie")

	# --- el NPC bloquea el paso
	_place(1, "casa_roja", Vector2i(8, 6), Vector2i.RIGHT)
	await _walk_peer(1, Vector2i.RIGHT, 2)
	p = Game._players[1]
	_check(p["tile"] == Vector2i(8, 6), "no se puede atravesar a un NPC (%s)" % str(p["tile"]))

	# --- salir por la puerta de abajo (esteras X en 5,8 y 6,8; llegan al pueblo en 7,8)
	_place(1, "casa_roja", Vector2i(5, 7), Vector2i.DOWN)
	await _walk_peer(1, Vector2i.DOWN, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "pueblo", "al pisar la salida vuelve al pueblo (mapa=%s)" % str(p["map"]))
	_check(p["tile"] == Vector2i(7, 9), "sale frente a la puerta (%s)" % str(p["tile"]))

	# --- entrar a la casa roja caminando hacia la puerta (D en 7,7)
	await _walk_peer(1, Vector2i.UP, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "casa_roja" and p["tile"] == Vector2i(5, 7), "al pisar la puerta entra a la casa roja (%s %s)" % [str(p["map"]), str(p["tile"])])
	_check(p["facing"] == Vector2i.UP, "mira hacia dentro")
	_check(int((Game._build_snapshot()[1] as Array)[5]) == MapData.index_of("casa_roja"), "la instantanea indica el mapa de dentro")

	# --- cartel (el de la casa roja esta en 9,9)
	_place(1, "pueblo", Vector2i(8, 9), Vector2i.RIGHT)
	_dialogs.clear()
	Game.request_interact()
	await get_tree().process_frame
	_check(_dialogs.size() == 1 and str(_dialogs[0][1]).begins_with("Casa de "), "A frente a un cartel lo lee")
	_check(_dialogs.size() == 1 and str(_dialogs[0][0]) == "", "un cartel no tiene hablante")

	# --- cada jugador en su mapa: un companero a mano en el pueblo y el anfitrion dentro
	Game._players[2] = {
		"map": "pueblo", "tile": Vector2i(7, 9), "from": Vector2i(7, 9), "to": Vector2i(7, 9), "t": 0.0,
		"moving": false, "facing": Vector2i.DOWN, "input": Vector2i.ZERO, "pos": Vector2(7 * 32, 9 * 32),
		"name": "Companero", "color": 1, "slot": 1,
	}
	Game._slot_of_peer[2] = 1
	_check(Game._tile_taken(Vector2i(7, 9), 1, "pueblo"), "el companero ocupa su casilla en el pueblo")
	_check(not Game._tile_taken(Vector2i(7, 9), 1, "casa_roja"), "no ocupa casillas de otros mapas")
	_place(1, "casa_roja", Vector2i(5, 7), Vector2i.DOWN)
	await _walk_peer(1, Vector2i.DOWN, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "pueblo" and p["tile"] != Vector2i(7, 9), "con la salida ocupada se usa una casilla cercana (%s)" % str(p["tile"]))
	Game._players.erase(2)
	Game._slot_of_peer.erase(2)

	# --- guardado del mapa y la posicion
	_place(1, "laboratorio", MapData.get_map("laboratorio").spawn_for(0), Vector2i.UP)
	Game._save_player_position(1)
	_check(WorldSave.slot_map(Game._world, 0) == "laboratorio", "el mundo guarda el mapa del jugador")
	_check(Game._save_now(), "se guarda en disco")
	var wid := str(Game._world["world_id"])
	var res: Dictionary = SaveStore.load_world(wid)
	_check(bool(res["ok"]) and WorldSave.slot_map(res["world"], 0) == "laboratorio", "al recargar sigue en el laboratorio")

	await _chapter(wid)

	SaveStore.delete_world(wid)
	Net.leave("")


## Capitulo 1 completo con los dos jugadores.
func _chapter(wid: String) -> void:
	var p: Dictionary
	# --- el companero se une: la escena no empieza hasta que los dos eligieron aspecto
	var slot := WorldSave.claim_guest_slot(Game._world, GUEST_ID, "Marta")
	_check(slot == 1, "el companero toma el hueco 1")
	Game._server_add_player(2, 1)
	await _frames(40)
	_check(not Game._director.running, "con los dos conectados pero sin aspecto del invitado no empieza la escena")
	Game._server_choose_body(2, 0)
	var started: bool = await _wait_until(func(): return _scene_is("intro"), 120)
	_check(started, "cuando los dos estan listos empieza la intro")
	var g_state: Array = _guest_msgs("_c_story_state")
	_check(Game.scene_active and not g_state.is_empty() and bool((g_state.back() as Array)[2]), "los dos saben que hay una escena")
	p = Game._players[1]
	_check(str(p["map"]) == "casa_roja" and p["tile"] == Vector2i(5, 7), "la intro coloca al anfitrion en su casa (%s %s)" % [str(p["map"]), str(p["tile"])])
	var q: Dictionary = Game._players[2]
	_check(str(q["map"]) == "casa_azul" and q["tile"] == Vector2i(6, 7), "y al invitado en la suya (%s %s)" % [str(q["map"]), str(q["tile"])])
	var shown: bool = await _wait_until(_waiting_ack, 200)
	_check(shown and _says.size() >= 1, "los padres hablan")
	var host_name := str(((Game._world["slots"] as Array)[0] as Dictionary)["name"])
	if _says.size() >= 1:
		var s0: Array = _says[0]
		_check(str(s0[1]) == "Mamá" and not str(s0[2]).contains("{") and str(s0[2]).contains("Marta"), "la madre habla al anfitrion y nombra al companero")
	var g_say: Array = _guest_msgs("_c_scene_say")
	_check(g_say.size() == 1 and str((g_say[0] as Array)[1]) == "Papá" and str((g_say[0] as Array)[2]).contains(host_name), "el invitado recibe su propio texto (Papa)")
	var names_fx: Array = []
	for f in _fx:
		names_fx.append(str((f as Array)[0]))
	_check(names_fx.has("fade") and names_fx.has("banner"), "la intro hace fundido y titulo")
	# controles bloqueados durante la escena
	Game._apply_input(1, Vector2i.UP)
	_check((Game._players[1] as Dictionary)["input"] == Vector2i.ZERO, "durante la escena los controles estan bloqueados")
	var dialogs_before := _dialogs.size()
	Game.request_interact()
	_check(_dialogs.size() == dialogs_before, "durante la escena no se puede hablar con nadie")
	# un ack con numero equivocado se ignora; con el correcto avanza solo cuando los dos confirman
	Game.scene_ack(9999)
	Game.scene_ack(int(_says.back()[0]))
	_check(Game._director.wait_kind == "ack", "con un solo ack la escena espera al otro")
	var still: bool = await _pump_scene()
	var finished := not still
	_check(finished and Game.story_step == 1 and not Game.scene_active, "la intro termina en el paso 1 y devuelve los controles")
	_check(WorldSave.story_step(Game._world) == 1, "el paso 1 queda guardado en el mundo")
	var disk: Dictionary = SaveStore.load_world(wid)
	_check(bool(disk["ok"]) and WorldSave.story_step(disk["world"]) == 1, "y en el disco")

	# --- paso 1: los obreros cierran el camino del norte
	_place(1, "pueblo", Vector2i(20, 3), Vector2i.UP)
	_place(2, "pueblo", Vector2i(21, 3), Vector2i.UP)
	await _walk_peer(1, Vector2i.UP, 2)
	p = Game._players[1]
	_check(p["tile"] == Vector2i(20, 3), "los obreros cierran el camino del norte en el paso 1 (%s)" % str(p["tile"]))
	await _walk_peer(2, Vector2i.UP, 2)
	p = Game._players[2]
	_check(p["tile"] == Vector2i(21, 3), "tampoco deja pasar por el otro carril (%s)" % str(p["tile"]))

	# --- paso 1: la puerta del laboratorio no se abre hasta que lleguen los dos
	_place(1, "pueblo", Vector2i(28, 8), Vector2i.UP)
	_place(2, "pueblo", Vector2i(29, 8), Vector2i.UP)
	await _walk_peer(1, Vector2i.UP, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "pueblo" and p["tile"] == Vector2i(28, 7), "el primero llega a la puerta y no entra solo (%s %s)" % [str(p["map"]), str(p["tile"])])
	await _frames(10)
	_check(Game.gate_waiting and _gate_events.has(true), "el que espera ve el aviso de espera")
	_check(not Game._director.running, "la escena del laboratorio no empieza con uno solo")
	_check(_guest_msgs("_c_gate_wait").is_empty(), "el que aun no esta en la zona no recibe aviso")
	await _walk_peer(2, Vector2i.UP, 2)
	var lab_started: bool = await _wait_until(func(): return _scene_is("lab"), 150)
	_check(lab_started, "cuando los dos estan en la puerta empieza la escena del laboratorio")
	_check(not Game.gate_waiting, "el aviso de espera desaparece")
	p = Game._players[1]
	q = Game._players[2]
	_check(str(p["map"]) == "laboratorio" and p["tile"] == Vector2i(7, 9) and q["tile"] == Vector2i(8, 9), "los dos entran juntos al laboratorio (%s %s %s)" % [str(p["map"]), str(p["tile"]), str(q["tile"])])

	# --- el companero se cae en mitad de la escena: pausa y reanudacion
	var in_lab: bool = await _wait_until(_waiting_ack, 200)
	_check(in_lab and str(_says.back()[1]) == "Dalia", "Dalia recibe a los jugadores")
	var first_text := str(_says.back()[2])
	var says_before := _says.size()
	var resets_before := _resets
	Game._on_peer_disconnected(2)
	await _frames(2)
	_check(Game._director.paused and Game.scene_paused, "si el companero se cae la escena se pausa")
	_check(_resets > resets_before, "el que queda recibe la orden de cerrar lo abierto")
	Game.scene_ack(int(_says.back()[0]))
	await _frames(5)
	_check(_says.size() == says_before and Game._director.paused, "en pausa los dialogos no avanzan")
	Game._server_add_player(2, 1)
	var resumed: bool = await _wait_until(func(): return not Game.scene_paused, 150)
	_check(resumed, "al volver el companero la escena se reanuda")
	_mark = says_before
	var again: bool = await _wait_until(_says_grew, 200)
	_check(again and str(_says.back()[2]) == first_text, "se reanuda desde el punto anterior y repite el primer dialogo")
	_check(Game.scene_active and not Game.scene_paused, "tras reanudar los controles siguen bloqueados")
	still = await _pump_scene()
	finished = not still
	_check(finished and Game.story_step == 2, "la escena del laboratorio termina en el paso 2")
	p = Game._players[1]
	q = Game._players[2]
	_check(str(p["map"]) == "pueblo" and p["tile"] == Vector2i(28, 8) and q["tile"] == Vector2i(29, 8), "los dos salen frente al laboratorio (%s %s %s)" % [str(p["map"]), str(p["tile"]), str(q["tile"])])
	_check(_says_text().contains("Lago Veraz"), "el profesor nombra el Lago Veraz")

	# --- paso 2: ya se puede entrar al laboratorio y pasar por el camino del norte
	_place(1, "pueblo", Vector2i(28, 8), Vector2i.UP)
	await _walk_peer(1, Vector2i.UP, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "laboratorio", "tras la escena la puerta del laboratorio ya se abre (%s)" % str(p["map"]))
	_place(1, "pueblo", Vector2i(20, 3), Vector2i.UP)
	await _walk_peer(1, Vector2i.UP, 6)
	p = Game._players[1]
	_check(str(p["map"]) == "ruta_201", "los obreros se fueron: el camino del norte llega a la Ruta 201 (%s)" % str(p["map"]))
	_check(int((Game._build_snapshot()[1] as Array)[5]) == MapData.index_of("ruta_201"), "la instantanea indica la Ruta 201")

	# --- paso 2: la escena del lago empieza cuando los dos estan junto al profesor
	var lake: MapDef = MapData.get_map("lago_veraz")
	var zone: Dictionary = lake.zone_at(Vector2i(14, 5), 2)
	_check(not zone.is_empty() and str(zone["event"]) == "lago", "la zona del lago esta en 14,5")
	_place(1, "lago_veraz", Vector2i(14, 5), Vector2i.LEFT)
	_place(2, "lago_veraz", Vector2i(14, 6), Vector2i.LEFT)
	var lake_started: bool = await _wait_until(func(): return _scene_is("lago"), 150)
	_check(lake_started, "la escena del lago empieza al llegar los dos")
	var running: bool = await _pump_scene()
	_check(running and Game._director.wait_kind == "pick", "la escena llega a la eleccion de inicial")
	_check(Game.story_flags.has("maletin") and Game.story_flags.has("aves_jugadores"), "aparecen el maletin y las aves")
	_check(_says_text().contains("Mesprit") and _says_text().contains("Serbal"), "se cuenta la leyenda y el maletin del Profesor Serbal")
	_check(not _picks_log.is_empty() and str((_picks_log[0] as Array)[0]) == "open", "se abre la eleccion en el anfitrion")
	_check(_guest_msgs("_c_pick_open").size() == 1, "y en el companero")
	_check(Game._director.wait_kind == "pick" and not Game.has_teams(), "todavia nadie tiene Pokemon")

	# --- eleccion: invalido, repetido y valido
	_picks_log.clear()
	Game.submit_pick("quagsire")
	_check(str((_picks_log.back() as Array)[0]) == "denied" and str((_picks_log.back() as Array)[1]) == "invalido", "un Pokemon que no es inicial se rechaza")
	Game._server_pick(2, "chimchar")
	_check(str((_picks_log.back() as Array)[0]) == "state" and ((_picks_log.back() as Array)[1] as Array) == ["", "chimchar"], "el anfitrion ve que el companero eligio")
	Game.submit_pick("chimchar")
	_check(str((_picks_log.back() as Array)[0]) == "denied" and str((_picks_log.back() as Array)[1]) == "ocupado", "no se puede repetir el inicial del companero")
	_check(Game._director.wait_kind == "pick", "la escena espera mientras falte uno")
	Game.submit_pick("turtwig")
	await _frames(2)
	var kinds: Array = []
	for e in _picks_log:
		kinds.append(str((e as Array)[0]))
	_check(kinds.has("close"), "al elegir los dos se cierra la pantalla")
	_check(Game.story_step == 3, "elegir termina la escena del lago en el paso 3")
	_check(str(WorldSave.lead_spec(Game._world, 0).get("species", "")) == "turtwig" and int(WorldSave.lead_spec(Game._world, 0).get("level", 0)) == 5, "el anfitrion recibe a Turtwig nivel 5")
	_check(str(WorldSave.lead_spec(Game._world, 1).get("species", "")) == "chimchar" and int(WorldSave.lead_spec(Game._world, 1).get("level", 0)) == 5, "el invitado recibe a Chimchar nivel 5")
	var tw: Dictionary = WorldSave.story(Game._world)["twins"]
	_check(str(tw["dante"]) == StoryData.counter_pick("turtwig", ["turtwig", "chimchar"]) and str(tw["dalia"]) != "", "se guardan los iniciales de los gemelos (%s)" % str(tw))
	await _frames(2)
	_check(Game.has_teams(), "ya hay Pokemon en los dos equipos")

	# --- paso 3: el combate contra los Starly empieza solo (con una caida y repeticion)
	var combat_scene: bool = await _wait_until(func(): return _scene_is("lago_combate"), 150)
	_check(combat_scene, "tras elegir empieza solo la escena del combate")
	running = await _pump_scene("lago_combate")
	_check(running and Game._director.wait_kind == "battle" and Game._battle != null and Game._story_battle, "la escena arranca el combate de la historia")
	_check(_says_text().contains(str(tw["dalia"]).capitalize()) and _says_text().contains(str(tw["dante"]).capitalize()), "los gemelos nombran a sus Pokemon")
	var ps: Array = Game._battle.public_state()
	_check(ps.size() == 4, "combate de 2 contra 2")
	if ps.size() == 4:
		_check(str((ps[2] as Dictionary)["species"]) == "starly" and str((ps[3] as Dictionary)["species"]) == "starly", "los rivales son dos Starly")
		_check(int((ps[2] as Dictionary)["level"]) == 2 and int((ps[3] as Dictionary)["level"]) == 2 and int((ps[0] as Dictionary)["level"]) == 5, "Starly nivel 2 contra iniciales nivel 5")
	_check(Game._battle.protect_players, "los jugadores estan protegidos: no se puede perder")
	# el companero se cae durante el combate y el combate se cancela: la escena se repite al volver
	Game._on_peer_disconnected(2)
	await _frames(2)
	_check(Game._battle_paused and not Game._director.paused, "en combate la caida pausa el combate, no la escena")
	Game._abort_battle("prueba")
	await _frames(2)
	_check(Game._battle == null and Game._director.paused and Game.scene_paused, "al cancelarse el combate la escena queda en pausa")
	Game._server_add_player(2, 1)
	var repeat: bool = await _wait_until(func(): return Game._battle != null, 200)
	_check(repeat and Game._story_battle, "al volver el companero se repite el combate")
	# se juega el combate entero con la IA de los dos jugadores
	var turns := 0
	while Game._battle != null and turns < 80:
		turns += 1
		for idx in [0, 1]:
			if Game._battle != null and Game._battle.hp_of(idx) > 0 and not Game._choices.has(idx):
				var a: Dictionary = Game._battle.ai_action(idx)
				Game._server_receive_choice(int(Game._battle_peers[idx]), int(a["slot"]), int(a["target"]))
		await _frames(1)
	_check(Game._battle == null, "el combate de la historia termina (%d turnos)" % turns)
	_check(int((Game._world["stats"] as Dictionary)["wins"]) >= 1, "se cuenta como victoria")
	_check(Game._director.wait_kind == "closed", "tras el combate la escena espera a que los dos cierren la pantalla")
	Game.notify_battle_closed()
	await _frames(2)
	_check(Game._director.wait_kind == "closed", "con uno solo que cierre sigue esperando")
	Game._server_battle_closed(2)
	running = await _pump_scene("lago_combate")
	_check(not running and Game.story_step == 4, "tras el combate la escena termina en el paso 4")
	_check(_says_text().contains("otros tres Starly"), "se cuenta que el profesor se enfrento a otros tres Starly")

	# --- paso 4: de vuelta al laboratorio y el encargo
	var fin: bool = await _wait_until(func(): return _scene_is("lago_fin"), 150)
	_check(fin, "empieza sola la escena del regreso")
	running = await _pump_scene("lago_fin")
	await _frames(2)
	_check(Game.story_step == 5, "tras el encargo toca el combate con los gemelos")
	var rivals: bool = await _wait_until(func(): return _scene_is("gemelos"), 150)
	_check(rivals, "empieza sola la escena de los gemelos")
	running = await _pump_scene("gemelos")
	for intento in 3:
		var began: bool = await _wait_until(func(): return Game._battle != null, 200)
		if not began:
			break
		var t := 0
		while Game._battle != null and t < 80:
			t += 1
			for idx in [0, 1]:
				if Game._battle != null and Game._battle.hp_of(idx) > 0 and not Game._choices.has(idx):
					var act: Dictionary = Game._battle.ai_action(idx)
					Game._server_receive_choice(int(Game._battle_peers[idx]), int(act["slot"]), int(act["target"]))
			await _frames(1)
		Game.notify_battle_closed()
		Game._server_battle_closed(2)
		await _frames(2)
		if Game._director.wait_kind == "ack":
			break
	running = await _pump_scene("gemelos")
	await _frames(2)
	_check(not running and Game.story_step == 6 and not Game.scene_active, "el capitulo termina en el paso 6")
	p = Game._players[1]
	q = Game._players[2]
	_check(str(p["map"]) == "laboratorio" and str(q["map"]) == "laboratorio", "los dos estan en el laboratorio al terminar")
	_check(_says_text().contains("Pueblo Arena"), "el profesor pide llevar el maletin a Pueblo Arena")
	_check(StoryData.objective_for(Game.story_step).contains("Pueblo Arena"), "el objetivo en pantalla habla de Pueblo Arena")
	disk = SaveStore.load_world(wid)
	_check(bool(disk["ok"]) and WorldSave.story_step(disk["world"]) == 6, "el paso 6 esta en el disco")
	if bool(disk["ok"]):
		var dw: Dictionary = disk["world"]
		_check(str(WorldSave.lead_spec(dw, 0).get("species", "")) == "turtwig" and str(WorldSave.lead_spec(dw, 1).get("species", "")) == "chimchar", "y los iniciales tambien")
	await _frames(30)
	_check(not Game._director.running, "sin escena nueva en el paso 5")

	# --- encuentros salvajes: solo con Pokemon, fuera de escenas y con la tabla del mapa
	_place(1, "ruta_201", Vector2i(14, 43), Vector2i.UP)
	_place(2, "ruta_201", Vector2i(15, 43), Vector2i.UP)
	var species_seen := {}
	var levels_ok := true
	for i in 12:
		Game._grace_steps = 0
		Game._start_battle("ruta_201")
		if Game._battle == null:
			levels_ok = false
			break
		var st: Array = Game._battle.public_state()
		for k in [2, 3]:
			species_seen[str((st[k] as Dictionary)["species"])] = true
			var lv := int((st[k] as Dictionary)["level"])
			if lv < 2 or lv > 4:
				levels_ok = false
		_check(not Game._story_battle, "un combate salvaje no es de la historia")
		Game._abort_battle("prueba")
	_check(levels_ok and species_seen.size() >= 1, "los salvajes de la Ruta 201 son nivel 2 a 4 (%s)" % str(species_seen.keys()))
	for sp in species_seen:
		_check(["starly", "bidoof", "pidgey", "sentret", "rattata", "zigzagoon", "spearow", "hoothoot", "poochyena", "taillow"].has(str(sp)), "solo salen Pokemon de la tabla (%s)" % str(sp))
	var slot0: Dictionary = (Game._world["slots"] as Array)[0]
	var team0: Array = slot0["team"]
	slot0["team"] = []
	Game._start_battle("ruta_201")
	_check(Game._battle == null, "sin Pokemon no hay combate")
	var grass := _find_tile("ruta_201", ",")
	for i in 300:
		Game._grace_steps = 0
		Game._check_encounter(grass, "ruta_201")
	_check(Game._battle == null, "sin Pokemon pisar hierba alta no provoca combates")
	slot0["team"] = team0
	for i in 400:
		Game._grace_steps = 0
		Game._check_encounter(grass, "ruta_201")
		if Game._battle != null:
			break
	_check(Game._battle != null, "con Pokemon, pisar hierba alta acaba provocando un combate")
	Game._abort_battle("prueba")
	_check(MapData.get_map("pueblo").encounters.is_empty(), "el pueblo no tiene encuentros salvajes")
	await _follow_tests()


func _follow_tests() -> void:
	_place(1, "ruta_201", Vector2i(14, 43), Vector2i.UP)
	_place(2, "ruta_201", Vector2i(15, 43), Vector2i.UP)
	Game._start_battle("ruta_201", 1)
	_check(Game._battle != null and Game._battle_peers.values() == [1] and Game._battle.is_absent(1), "encuentro individual solo para quien lo pisa")
	Game._start_battle("ruta_201", 2)
	_check(Game._sessions.size() == 2, "cada jugador puede tener su propio combate a la vez")
	while not Game._sessions.is_empty():
		Game._abort_battle("prueba")
	_place(1, "ruta_201", Vector2i(14, 43), Vector2i.RIGHT)
	Game._server_follow(1, true)
	_check(Game.follower == 1, "se puede seguir al companero de al lado")
	var leader: Dictionary = Game._players[2]
	var dir := Vector2i.ZERO
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
		var t: Vector2i = (leader["tile"] as Vector2i) + d
		if MapData.get_map("ruta_201").is_walkable(t, Game._ctx()) and t != Game._players[1]["tile"]:
			dir = d
			break
	var old: Vector2i = leader["tile"]
	Game._grace_steps = 99
	Game._apply_input(2, dir)
	await _frames(4)
	Game._apply_input(2, Vector2i.ZERO)
	await _frames(20)
	var mine: Vector2i = Game._players[1]["tile"]
	var diff: Vector2i = (leader["tile"] as Vector2i) - mine
	_check(leader["tile"] != old and absi(diff.x) + absi(diff.y) == 1, "el seguidor va detras (%s %s)" % [mine, leader["tile"]])
	Game._start_battle("ruta_201", 2)
	_check(Game._battle != null and Game._battle_peers.size() == 2, "siguiendose, el combate es doble")
	Game._abort_battle("prueba")
	Game._server_follow(1, false)
	_check(Game.follower == 0, "se puede dejar de seguir")
	_place(1, "ruta_202", Vector2i(14, 8), Vector2i.UP)
	_place(2, "ruta_202", Vector2i(14, 30), Vector2i.UP)
	_check(Game._check_trainers(1) and Game._battle != null and Game._battle_peers.values() == [1], "el entrenador reta al verte")
	Game._abort_battle("prueba")
	_check(not Game._check_trainers(1), "no vuelve a retar sin salir de su vista")
	WorldSave.set_beaten(Game._world, 0, "r202_nico")
	Game._ignored.clear()
	_check(not Game._check_trainers(1), "un entrenador vencido no reta")
	_place(1, "gimnasio_pirita", Vector2i(7, 9), Vector2i.UP)
	_place(2, "ruta_202", Vector2i(14, 30), Vector2i.UP)
	_check(not Game._check_trainers(1) and Game._battle == null, "el gimnasio exige a los dos")
	_place(2, "gimnasio_pirita", Vector2i(8, 12), Vector2i.UP)
	Game._ignored.clear()
	_check(Game._check_trainers(1) and Game._battle_peers.size() == 2, "en el gimnasio el combate es doble")
	Game._abort_battle("prueba")
	_check(not Game._start_trainer_battle(1, "gym_roco"), "el lider espera a que venzan a los tres")
	for gid in ["gym_1", "gym_2", "gym_3"]:
		WorldSave.set_beaten(Game._world, 0, gid)
		WorldSave.set_beaten(Game._world, 1, gid)
	Game._director.step = StoryData.GYM
	_check(Game._start_trainer_battle(1, "gym_roco") and Game._battle.mons[3]["species"] == "sandshrew", "lider y ayudante contra los dos")
	Game._abort_battle("prueba")
	await _chapter_tests()


## Juega las escenas 6 a 16, la tienda, el Centro Pokemon y la derrota.
func _chapter_tests() -> void:
	Game._director.step = 6
	WorldSave.set_story_step(Game._world, 6)
	for step in [6, 7, 8, 9, 10, 11, 12, 13]:
		var z: Array = StoryData.ZONES[step]
		if step == 10:
			for slot in 2:
				for who in StoryData.COUPON_NPCS:
					WorldSave.add_to_list(Game._world, slot, "coupons", who)
		_place(1, str(z[0]), Vector2i(int(z[2]), int(z[3])), Vector2i.UP)
		_place(2, str(z[0]), Vector2i(int(z[2]) + 1, int(z[3])), Vector2i.UP)
		var began: bool = await _wait_until(func(): return Game._director.running, 100)
		_check(began, "paso %d: empieza la escena" % step)
		await _pump_scene()
		var guard := 0
		while Game._director.running and guard < 200:
			guard += 1
			if Game._battle != null:
				for idx in [0, 1]:
					if Game._battle != null and Game._battle.needs_choice(idx) and not Game._choices.has(idx):
						var a: Dictionary = Game._battle.ai_action(idx)
						Game._server_receive_choice(int(Game._battle_peers[idx]), int(a["slot"]), int(a["target"]))
			elif Game._director.wait_kind == "closed":
				Game._server_battle_closed(1)
				Game._server_battle_closed(2)
			await _pump_scene()
		_check(Game.story_step == step + 1, "paso %d: termina (esta en %d)" % [step, Game.story_step])
	_check(WorldSave.item_count(Game._world, 0, "potion") > 0 and (WorldSave.slot_data(Game._world, 1).get("keys", []) as Array).has("pokedex"), "se entregan objetos a los dos")
	_place(1, "tienda_arena", Vector2i(3, 6), Vector2i.UP)
	var before := WorldSave.money(Game._world, 0)
	var had := WorldSave.item_count(Game._world, 0, "potion")
	Game.request_buy("potion")
	_check(WorldSave.money(Game._world, 0) == before - 300 and WorldSave.item_count(Game._world, 0, "potion") == had + 1, "se puede comprar")
	var mon: Dictionary = WorldSave.slot_data(Game._world, 0)["team"][0]
	mon["hp"] = 1
	Game.request_use_item("potion", 0)
	_check(int(mon.get("hp", 99)) > 1, "la pocion cura fuera de combate")
	mon["hp"] = 1
	_place(1, "centro_arena", Vector2i(6, 4), Vector2i.UP)
	Game.request_interact()
	_check(not mon.has("hp"), "el Centro Pokemon cura")
	_place(1, "ruta_201", Vector2i(14, 43), Vector2i.UP)
	for m in WorldSave.slot_data(Game._world, 0)["team"]:
		m["hp"] = 1
	Game._director.step = 16
	Game._start_battle("ruta_201", 1)
	var turns := 0
	while Game._battle != null and turns < 60:
		turns += 1
		Game._battle.mons[2]["level"] = 90
		Game._battle.mons[2]["atk"] = 900
		Game._battle.mons[2]["spa"] = 900
		Game._battle.mons[2]["spe"] = 900
		Game._battle.mons[2]["hp"] = 9999
		Game._server_receive_choice(1, 0, 2)
		await _frames(1)
	_check(str(Game._players[1]["map"]) == "centro_arena" and not WorldSave.team_down(Game._world, 0), "al perder vuelve curado al Centro Pokemon")


func _all_text(m: MapDef) -> String:
	var out := ""
	for n in m.npcs:
		out += str((n as Dictionary)["text"]) + "\n"
	return out
