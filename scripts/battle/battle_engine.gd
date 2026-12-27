class_name BattleEngine
extends RefCounted
## Motor de combate 2v2. LOGICA PURA: no toca la red ni la interfaz.
## Solo el servidor lo ejecuta. Los clientes reciben el registro de eventos y lo reproducen.
##
## Puestos en el campo: 0 y 1 = jugadores (0 = anfitrion, 1 = invitado), 2 y 3 = rivales. Un puesto sin
## usar (combate individual) lleva un Pokemon "absent". Cada jugador tiene su propia banca (bench[i]) y los
## rivales comparten la reserva (reserve).
##
## Todos los ataques de DexData funcionan; los especiales se resuelven por su codigo de efecto ("fx").
## Cada Pokemon tiene una habilidad de su especie (reglas de la 4.a generacion).
## Cada ataque gasta PP. Objetos: mochila (medicinas, mejoras, balls) y equipados (ItemData).

const Data = preload("res://scripts/battle/battle_data.gd")

const HIDDEN_CHANCE := 5     # % de salvajes con habilidad oculta

const STAGE_MIN := -6
const STAGE_MAX := 6
const BALL := -2          # accion: lanzar una Poke Ball (solo combates salvajes)
const STRUGGLE := -3      # accion: Forcejeo, cuando ningun ataque se puede usar
const STRUGGLE_MOVE := {"name": "Forcejeo", "type": "none", "category": "physical", "power": 50, "acc": 0, "prio": 0,
	"target": "foe", "stat": [], "fx": 0, "meta": 0, "ail": "", "ail_p": 0, "flinch": 0, "stat_p": 0, "drain": 0,
	"crit": 0, "hits": [], "turns": []}
const ITEM := -6          # accion: objeto de la mochila; "target" = posicion en ITEM_IDS + 100 * sub
## sub: 0 = el que esta en el campo, 1.. = banca (sub - 1); en las balls, el puesto rival.
const ITEM_IDS := ["potion", "super_potion", "antidote", "paralyze_heal", "awakening", "burn_heal", "ice_heal", "revive",
	"oran_berry", "sitrus_berry", "pecha_berry", "x_attack", "x_defense", "dire_hit", "great_ball", "heal_ball", "dusk_ball",
	"ultra_ball", "master_ball", "max_revive"]
const RUN := -4           # accion: huir (solo combates salvajes)
const SWITCH := -5        # accion: cambiar de Pokemon; "target" es la posicion en la banca
const CRIT_ODDS := [16, 8, 4, 3, 2]
const PHAZE_FX := [8, 29, 128, 154]    # la eleccion automatica de un jugador no huye ni se autodestruye
const STATUS_TEXT := {"par": "¡%s está paralizado! Quizá no se mueva.", "slp": "%s se quedó dormido.",
	"frz": "¡%s quedó congelado!", "brn": "¡%s se quemó!", "psn": "¡%s quedó envenenado!",
	"tox": "¡%s quedó gravemente envenenado!"}
# Habilidades del objetivo que Rompemoldes atraviesa.
const BREAKABLE := ["keen_eye", "tangled_feet", "sand_veil", "inner_focus", "damp", "sturdy", "flash_fire", "insomnia",
	"vital_spirit", "limber", "own_tempo", "big_pecks", "leaf_guard", "water_veil", "shell_armor", "heavy_metal", "shield_dust", "thick_fat", "simple", "unaware", "storm_drain", "flower_gift"]
const SIDE_NAMES := {"reflect": "Reflejo", "light": "Pantalla de Luz", "safeguard": "Velo Sagrado",
	"mist": "Neblina", "tailwind": "Viento Afín"}

var rng := RandomNumberGenerator.new()
var mons: Array = []
var sides: Array = [{}, {}]
var weather := ""                # "" | "rain" | "sand"
var weather_turns := 0
var trick_room := 0
var gravity := 0
var turn := 1
var over := false
var result := ""                 # "win" | "lose" | "flee" cuando over == true
## Combates de historia que no se pueden perder: los Pokemon de los jugadores nunca bajan de 1 PS.
var protect_players := false
var pvp := false               # duelo entre los dos jugadores: el equipo 1 tambien lo controla una persona
var owners: Array = ["", ""]    # nombre de cada bando en un duelo
var wild := false
var smart := false             # IA de entrenador: no desperdicia turnos al azar
var balls: Array = [0, 0]      # Poke Balls que le quedan a cada jugador en este combate
var captured: Array = []       # [{owner, species, level}] pendientes de guardar
var _log: Array = []
var _plan: Dictionary = {}     # acciones de este turno por combatiente
var _future: Array = []        # ataques de Premonicion pendientes
var _magnitude := 0.0
var items: Array = [{}, {}]     # objetos de combate de cada jugador
var room: Array = [true, true]  # le cabe otro Pokemon (equipo o PC)
var dark := false               # noche o cueva (Ocaso Ball)
var bench: Array = [[], []]    # Pokemon de cada jugador que no estan en el campo
var reserve: Array = []        # rivales que aun no han salido
var _gone: Array = []          # rivales debilitados o atrapados que ya dejaron su puesto
var _participants: Array = [{}, {}]
var _run_tries := 0
## Aviso al caer o ser atrapado un rival (el servidor reparte ahi la experiencia).
var on_defeat := Callable()
var _attacker := -1          # quien esta usando un ataque ahora (para Rompemoldes)
var _entered := false        # ya se activaron las habilidades de salida


func setup(seed_value: int, player_specs: Array, enemy_specs: Array, options: Dictionary = {}) -> void:
	rng.seed = seed_value
	protect_players = bool(options.get("protect_players", false))
	pvp = false
	wild = bool(options.get("wild", false))
	smart = bool(options.get("smart", false))
	balls = (options.get("balls", [0, 0]) as Array).duplicate()
	captured = []
	items = (options.get("items", [{}, {}]) as Array).duplicate(true)
	room = (options.get("room", [true, true]) as Array).duplicate()
	dark = bool(options.get("dark", false))
	mons = []
	bench = [[], []]
	reserve = []
	_gone = []
	_participants = [{}, {}]
	_run_tries = 0
	_attacker = -1
	_entered = false
	for i in 2:
		var spec: Variant = player_specs[i] if i < player_specs.size() else {}
		var list: Array = spec if spec is Array else ([] if (spec as Dictionary).is_empty() else [spec])
		if list.is_empty():
			mons.append(_absent_mon(0))
			continue
		var built: Array = []
		for k in list.size():
			var m := _make_mon(list[k], 0)
			m["idx"] = int((list[k] as Dictionary).get("idx", k))
			var saved: Dictionary = list[k]
			if saved.has("hp"):
				m["hp"] = clampi(int(saved["hp"]), 0, int(m["max_hp"]))
			m["status"] = str(saved.get("status", ""))
			if m["status"] == "slp":
				m["count"] = 3
			built.append(m)
		var lead := 0
		for k in built.size():
			if int(built[k]["hp"]) > 0:
				lead = k
				break
		var first: Dictionary = built.pop_at(lead)
		bench[i] = built
		mons.append(first)
		(_participants[i] as Dictionary)[int(first["idx"])] = true
	var active := int(options.get("enemy_active", 2))
	var foes: Array = enemy_specs.filter(func(e): return not (e as Dictionary).is_empty())
	for slot in 2:
		# Con "owner" (lider y ayudante) cada puesto rival usa solo los suyos.
		var pick := -1
		for k in foes.size():
			if int((foes[k] as Dictionary).get("owner", slot)) == slot:
				pick = k
				break
		if slot < active and pick >= 0:
			var m := _make_mon(foes[pick], 1)
			m["owner"] = int((foes[pick] as Dictionary).get("owner", -1))
			foes.remove_at(pick)
			mons.append(m)
		else:
			mons.append(_absent_mon(1))
	for e in foes:
		var m := _make_mon(e, 1)
		m["owner"] = int((e as Dictionary).get("owner", -1))
		reserve.append(m)
	sides = [{}, {}]
	weather = ""
	weather_turns = 0
	gravity = 0
	trick_room = 0
	_future = []
	turn = 1
	over = false
	result = ""


## Duelo entre jugadores. `teams` = [equipo del anfitrion, del invitado]. Combatientes 0 y 1 son del primero,
## 2 y 3 del segundo (en individual 1 y 3 quedan vacios). Todos empiezan curados y sin mochila.
func setup_pvp(seed_value: int, teams: Array, doubles: bool, names: Array) -> void:
	setup(seed_value, [[], []], [])
	pvp = true
	owners = names.duplicate()
	mons = []
	bench = []
	for side in 2:
		var built: Array = []
		for k in (teams[side] as Array).size():
			var spec: Dictionary = (teams[side][k] as Dictionary).duplicate(true)
			for key in ["hp", "status", "pp"]:
				spec.erase(key)
			var m := _make_mon(spec, side)
			m["idx"] = int(spec.get("idx", k))
			built.append(m)
		for slot in 2:
			mons.append(built.pop_front() if (slot == 0 or doubles) and not built.is_empty() else _absent_mon(side))
		bench.append(built)     # la banca se comparte entre los dos puestos del mismo jugador
		bench.append(built)


## El puesto `i` lo controla una persona (y tiene banca propia).
func _player(i: int) -> bool:
	return i < 2 or pvp


func _make_mon(spec: Dictionary, team: int) -> Dictionary:
	var species := str(spec["species"])
	var sp: Dictionary = Data.SPECIES[species]
	var lvl: int = int(spec["level"])
	var st := Data.calc_stats(species, lvl)
	var moves: Array = (spec.get("moves", Data.moves_at_level(species, lvl)) as Array).duplicate()
	# Sin relevos, un Pokemon propio sin ningun ataque de dano (Abra) no podria subir de nivel.
	if team == 0 and not spec.has("moves") and moves.size() < 4 and not moves.any(Data.is_damaging):
		moves.append("tackle")
	var types: Array = (sp["types"] as Array).duplicate()
	var pp := {}
	var pp_max := {}
	var spent: Dictionary = spec.get("pp", {})
	var ups: Dictionary = spec.get("ppup", {})
	for id in moves:
		var top := int(Data.MOVES[id]["pp"])
		top += top * int(ups.get(id, 0)) / 5      # Mas PP: un quinto mas por cada uso
		pp_max[id] = top
		pp[id] = clampi(int(spent.get(id, top)), 0, top)
	var ab_slot := int(spec["ab"]) if spec.has("ab") else (rng.randi() % 2 if (sp["abilities"] as Array).size() > 1 else 0)
	if team == 1 and wild and not spec.has("ab") and rng.randi_range(1, 100) <= HIDDEN_CHANCE:
		ab_slot = Data.HIDDEN_SLOT
	var sex_roll := int(spec["sx"]) if spec.has("sx") else rng.randi_range(0, 99)
	return {
		"ab": ab_slot, "sx": sex_roll,
		"ability": str(spec.get("ability", Data.ability_of(species, ab_slot))), "sex": Data.sex_of(species, sex_roll),
		"species": species, "name": str(sp["name"]), "types": types, "type": str(types[0]),
		"level": lvl, "team": team, "weight": int(sp["weight"]),
		"max_hp": int(st["hp"]), "hp": int(st["hp"]),
		"atk": int(st["atk"]), "def": int(st["def"]), "spa": int(st["spa"]), "spd": int(st["spd"]), "spe": int(st["spe"]),
		"stages": {"atk": 0, "def": 0, "spa": 0, "spd": 0, "spe": 0, "acc": 0, "eva": 0},
		"moves": moves, "pp": pp, "pp_max": pp_max,
		"status": "", "count": 0, "v": {}, "fled": false,
		"item": str(spec.get("item", "")), "item0": str(spec.get("item", "")),
	}


func _absent_mon(team: int) -> Dictionary:
	return {"species": "", "name": "", "types": ["normal"], "type": "normal", "level": 0, "team": team, "weight": 0,
		"max_hp": 1, "hp": 0, "atk": 1, "def": 1, "spa": 1, "spd": 1, "spe": 1,
		"stages": {"atk": 0, "def": 0, "spa": 0, "spd": 0, "spe": 0, "acc": 0, "eva": 0},
		"moves": [], "status": "", "count": 0, "v": {}, "fled": false, "item": "", "item0": "", "absent": true, "ability": "", "sex": ""}


# ---------------------------------------------------------------- habilidades

## El Pokemon `m` tiene la habilidad `name` y el atacante actual no la atraviesa.
func _has(m: Dictionary, name: String) -> bool:
	if str(m.get("ability", "")) != name:
		return false
	if _attacker >= 0 and BREAKABLE.has(name):
		var a: Dictionary = mons[_attacker]
		if not is_same(a, m) and str(a.get("ability", "")) == "mold_breaker":
			return false
	return true


## Alguien en pie en el campo tiene la habilidad.
func _on_field(name: String, team: int = -1) -> bool:
	for m in mons:
		if int(m["hp"]) > 0 and (team < 0 or int(m["team"]) == team) and _has(m, name):
			return true
	return false


## Clima que se nota (Aclimatacion lo anula).
func _sky() -> String:
	return "" if weather == "" or _on_field("cloud_nine") else weather


func _say_ability(i: int, text: String) -> void:
	_msg("[%s de %s] %s" % [Data.ability_name(str(mons[i]["ability"])), _name(i), text])


## Habilidades que actuan al salir al campo.
func _on_entry(i: int) -> void:
	if int(mons[i]["hp"]) <= 0:
		return
	var foes := alive_of_team(1 - int(mons[i]["team"]))
	match str(mons[i]["ability"]):
		"intimidate":
			for f in foes:
				_say_ability(i, "¡Intimida a %s!" % _name(f))
				_boost(f, "atk", -1, i)
		"anticipation":
			for f in foes:
				for id in (mons[f]["moves"] as Array):
					var mv: Dictionary = Data.MOVES[id]
					if str(mv["category"]) != "status" and (_eff(mv, mons[i]) > 1.0 or [8, 39].has(int(mv["fx"]))):
						_say_ability(i, "¡Se estremece!")
						return
		"cloud_nine":
			_say_ability(i, "El clima deja de notarse.")
		"mold_breaker":
			_say_ability(i, "¡Rompe los moldes!")


## Efectos de retirarse del campo o terminar el combate.
## Magia Guardia: solo le dañan los ataques.
func _guarded(i: int) -> bool:
	return _has(mons[i], "magic_guard")


func _sand_proof(m: Dictionary) -> bool:
	return ["sand_veil", "sand_rush", "sand_force", "overcoat", "magic_guard"].any(func(a): return _has(m, a))


func _natural_cure(m: Dictionary) -> void:
	if str(m.get("ability", "")) == "natural_cure":
		m["status"] = ""


# ---------------------------------------------------------------- objetos

## Objeto equipado que esta haciendo efecto (Embargo lo anula).
func _held(m: Dictionary) -> String:
	return "" if (m.get("v", {}) as Dictionary).has("embargo") else str(m.get("item", ""))


func _held_info(m: Dictionary) -> Dictionary:
	return ItemData.info(_held(m))


func _consume(m: Dictionary) -> void:
	m["item"] = ""
	m["used"] = true


## Objeto con el que debe quedarse un Pokemon del jugador despues del combate.
func final_item(m: Dictionary) -> String:
	if m.has("stole") or (wild and m.has("swapped")):
		return str(m["item"])
	if m.has("knocked") or m.has("swapped"):
		return "" if m.has("used") else str(m["item0"])
	return str(m["item"])


## Bayas equipadas que se comen solas.
func _berries() -> void:
	for i in mons.size():
		var m: Dictionary = mons[i]
		if int(m["hp"]) <= 0:
			continue
		var id := _held(m)
		var d := ItemData.info(id)
		if (d.has("heal") or d.has("heal_frac")) and int(m["hp"]) * 2 <= int(m["max_hp"]):
			_consume(m)
			_heal(i, int(d["heal"]) if d.has("heal") else int(m["max_hp"]) / int(d["heal_frac"]),
				"%s come su " + ItemData.item_name(id) + " y recupera PS.")
		elif d.has("cure") and (d["cure"] as Array).has(str(m["status"])):
			_consume(m)
			_cure(i, "%s se cura con su " + ItemData.item_name(id) + ".")


## El Pokemon sobre el que actua un objeto de la mochila ({} si no existe).
func _item_target(i: int, sub: int) -> Dictionary:
	if sub == 0:
		return mons[i]
	var pool: Array = bench[i]
	return pool[sub - 1] if sub - 1 < pool.size() else {}


func _item_ok(i: int, code: int) -> bool:
	var index := code % 100
	var sub := code / 100
	if i > 1 or code < 0 or index >= ITEM_IDS.size():
		return false
	var id: String = ITEM_IDS[index]
	if int((items[i] as Dictionary).get(id, 0)) <= 0:
		return false
	var d := ItemData.info(id)
	if d.has("ball"):
		return wild and bool(room[i]) and sub >= 2 and sub < mons.size() and int(mons[sub]["hp"]) > 0
	if d.has("boost"):
		return sub == 0 and int(mons[i]["stages"][d["boost"]]) < STAGE_MAX
	if d.has("focus"):
		return sub == 0 and not (mons[i]["v"] as Dictionary).has("focus")
	var m := _item_target(i, sub)
	if m.is_empty():
		return false
	var hp := int(m["hp"])
	if d.has("revive"):
		return hp <= 0
	if hp <= 0:
		return false
	if d.has("cure"):
		return (d["cure"] as Array).has(str(m["status"]))
	return hp < int(m["max_hp"])


func _use_item(i: int, code: int) -> void:
	if not _item_ok(i, code):
		_fail()
		return
	var id: String = ITEM_IDS[code % 100]
	var sub := code / 100
	var d := ItemData.info(id)
	items[i][id] = int(items[i][id]) - 1
	if d.has("ball"):
		_throw_ball(i, sub, id)
		return
	_msg("¡%s usa %s!" % ["El anfitrión" if i == 0 else "El invitado", ItemData.item_name(id)])
	if d.has("boost"):
		_boost(i, str(d["boost"]), 1, i)
		return
	if d.has("focus"):
		mons[i]["v"]["focus"] = true
		_msg("¡%s se está concentrando!" % _name(i))
		return
	var m := _item_target(i, sub)
	if d.has("revive"):
		m["hp"] = int(m["max_hp"]) if d.has("full") else maxi(1, int(m["max_hp"]) / 2)
		m["status"] = ""
		_msg("¡%s se recupera!" % str(m["name"]))
		return
	if d.has("cure"):
		if sub == 0:
			_cure(i, "¡%s se curó!")
		else:
			m["status"] = ""
			_msg("¡%s se curó!" % str(m["name"]))
		return
	var amount: int = int(d["heal"]) if d.has("heal") else int(m["max_hp"]) / int(d["heal_frac"])
	if sub == 0:
		_heal(i, amount, "%s recupera PS.")
	else:
		m["hp"] = mini(int(m["max_hp"]), int(m["hp"]) + amount)
		_msg("%s recupera PS." % str(m["name"]))


# ---------------------------------------------------------------- banca, cambios y huida

func is_absent(i: int) -> bool:
	return (mons[i] as Dictionary).has("absent")


## Posiciones de la banca del jugador `i` que aun pueden combatir.
func bench_alive(i: int) -> Array:
	var out: Array = []
	if _player(i):
		for k in (bench[i] as Array).size():
			if int(bench[i][k]["hp"]) > 0:
				out.append(k)
	return out


func trapped(i: int) -> bool:
	var v: Dictionary = mons[i]["v"]
	if (wild and str(mons[i]["ability"]) == "run_away") or _held(mons[i]) == "shed_shell":
		return false
	if (mons[i]["types"] as Array).has("steel") and _on_field("magnet_pull", 1 - int(mons[i]["team"])):
		return true
	return (v.has("trapped") or v.has("trap") or v.has("ingrain")) and not (mons[i]["types"] as Array).has("ghost")


## Puestos de jugador que deben elegir relevo antes de seguir (debilitado o tras Relevo).
func waiting_replace() -> Array:
	var out: Array = []
	if over:
		return out
	var asked := [0, 0]     # en un duelo doble no se piden mas relevos que Pokemon quedan
	for i in mons.size():
		if _player(i) and not is_absent(i) and not bench_alive(i).is_empty() \
				and (int(mons[i]["hp"]) <= 0 or (mons[i]["v"] as Dictionary).has("pivot")):
			var side := int(mons[i]["team"])
			if pvp and int(asked[side]) >= bench_alive(i).size():
				continue
			asked[side] = int(asked[side]) + 1
			out.append(i)
	return out


func needs_choice(i: int) -> bool:
	if over:
		return false
	var waiting := waiting_replace()
	if not waiting.is_empty():
		return waiting.has(i)
	return int(mons[i]["hp"]) > 0 and forced_move(i) == ""


## Indices (en el equipo guardado) de los Pokemon de `i` que salieron al campo y siguen en pie.
func participants(i: int) -> Array:
	var out: Array = []
	var all: Array = [mons[i]] + (bench[i] as Array)
	for m in all:
		if int(m["hp"]) > 0 and (_participants[i] as Dictionary).has(int(m.get("idx", -1))):
			out.append(int(m["idx"]))
	out.sort()
	return out


## Rivales vencidos o atrapados.
func defeated() -> Array:
	var out: Array = _gone.duplicate()
	for i in [2, 3]:
		if not is_absent(i) and int(mons[i]["hp"]) <= 0 and not bool(mons[i]["fled"]):
			out.append(mons[i])
	return out


func _leave_field(m: Dictionary, slot: int) -> void:
	for k in m["stages"]:
		m["stages"][k] = 0
	m["v"] = {}
	if str(m["status"]) == "tox":
		m["count"] = 0
	for other in mons:
		if int(other["team"]) != int(m["team"]):
			(other["v"] as Dictionary).erase("trapped")
			if int((other["v"] as Dictionary).get("seed", -1)) == slot and int(m["hp"]) <= 0:
				(other["v"] as Dictionary).erase("seed")


## Mete en el puesto `i` al Pokemon `k` de su banca (jugadores) o de la reserva (rivales).
func _send_in(i: int, k: int, keep: bool = false) -> void:
	var pool: Array = bench[i] if _player(i) else reserve
	var incoming: Dictionary = pool[k]
	var out: Dictionary = mons[i]
	var stages: Dictionary = (out["stages"] as Dictionary).duplicate()
	var passed := {}
	for key in ["conf", "seed", "curse", "perish", "lock_on", "trapped"]:
		if keep and (out["v"] as Dictionary).has(key):
			passed[key] = out["v"][key]
	var was_alive := int(out["hp"]) > 0
	_leave_field(out, i)
	if was_alive:
		_natural_cure(out)
	pool.remove_at(k)
	if _player(i) or was_alive:
		pool.append(out)
	else:
		_gone.append(out)
	mons[i] = incoming
	if keep:
		incoming["stages"] = stages
		incoming["v"] = passed
	_plan.erase(i)
	if i < 2 and not pvp:
		(_participants[i] as Dictionary)[int(incoming["idx"])] = true
	var call: String = ("¡Adelante, %s!" if i < 2 else "El rival saca a %s.") % _name(i)
	if pvp:
		call = "%s saca a %s." % [str(owners[int(incoming["team"])]), str(incoming["name"])]
	_log.append({"t": "switch", "slot": i, "mon": public_mon(i), "text": call})
	_spikes_on(i)
	if _entered:
		_on_entry(i)


func _spikes_on(i: int) -> void:
	var side: Dictionary = sides[int(mons[i]["team"])]
	var layers := int(side.get("spikes", 0))
	var types: Array = mons[i]["types"]
	if side.has("rocks") and not _guarded(i):
		var mult := 1.0
		for ty in types:
			mult *= float((Data.TYPE_CHART.get("rock", {}) as Dictionary).get(str(ty), 1.0))
		_hurt(i, int(int(mons[i]["max_hp"]) * mult / 8.0), "¡Las rocas se clavan en %s!")
	if layers <= 0 or (types.has("flying") and gravity == 0):
		return
	if types.has("poison"):
		side.erase("spikes")
		_msg("%s absorbió las púas tóxicas." % _name(i))
		return
	_inflict(i, "psn" if layers == 1 else "tox", i, false)


## Cambio voluntario. Persecucion golpea antes al que se va, con el doble de fuerza.
func _switch(i: int, k: int) -> void:
	for j in [0, 1, 2, 3]:
		if int(mons[j]["team"]) == int(mons[i]["team"]) or int(mons[j]["hp"]) <= 0 or int(mons[i]["hp"]) <= 0:
			continue
		var p: Dictionary = _plan.get(j, {})
		if str(p.get("move", "")) == "" or (mons[j]["v"] as Dictionary).has("moved"):
			continue
		if int(_move_data(str(p["move"]))["fx"]) == 129 and int(p["target"]) == i:
			(mons[j]["v"] as Dictionary)["boost"] = 2.0
			_act(j, str(p["move"]), i)
			(mons[j]["v"] as Dictionary).erase("boost")
	if int(mons[i]["hp"]) <= 0 or k < 0 or k >= (bench[i] as Array).size():
		return
	_msg("¡Vuelve, %s!" % _name(i))
	_send_in(i, k)


func _bench_index(i: int, mon: Dictionary) -> int:
	for k in (bench[i] as Array).size():
		if is_same(bench[i][k], mon):
			return k
	return -1


func _run_away(i: int) -> void:
	_run_tries += 1
	var fastest := 1
	for j in [2, 3]:
		if int(mons[j]["hp"]) > 0:
			fastest = maxi(fastest, _speed(j))
	var mine := _speed(i)
	if str(mons[i]["ability"]) == "run_away" or mine >= fastest or rng.randi_range(0, 255) < int(mine * 128.0 / fastest) + 30 * _run_tries:
		_escape("¡Escaparon sin problemas!")
	else:
		_msg("%s no consigue huir." % _name(i))


## Rugido / Remolino contra entrenadores: saca a otro al azar. Devuelve false si no hay a quien.
func _drag_out(t: int) -> bool:
	var pool: Array = bench[t] if _player(t) else reserve
	var alive: Array = []
	for k in pool.size():
		if int(pool[k]["hp"]) > 0 and (_player(t) or _owned(k, t)):
			alive.append(k)
	if alive.is_empty():
		return false
	_msg("¡%s fue arrastrado fuera!" % _name(t))
	_send_in(t, int(alive[rng.randi_range(0, alive.size() - 1)]))
	return true


func _owned(k: int, slot: int) -> bool:
	var owner := int((reserve[k] as Dictionary).get("owner", -1))
	return owner < 0 or owner == slot - 2


## Relevos obligatorios de los rivales (al final de cada turno).
func _enemy_replacements() -> void:
	for i in [2, 3]:
		var next := -1
		for k in reserve.size():
			if int(reserve[k]["hp"]) > 0 and _owned(k, i):
				next = k
				break
		if is_absent(i) or next < 0:
			continue
		var pivot: String = str((mons[i]["v"] as Dictionary).get("pivot", ""))
		if int(mons[i]["hp"]) <= 0 or pivot != "":
			_send_in(i, next, pivot == "baton" and int(mons[i]["hp"]) > 0)


# ---------------------------------------------------------------- consultas

func hp_of(i: int) -> int:
	return int(mons[i]["hp"])


func hp_list() -> Array:
	var out: Array = []
	for m in mons:
		out.append(int(m["hp"]))
	return out


func alive_of_team(team: int) -> Array:
	var out: Array = []
	for i in mons.size():
		if int(mons[i]["team"]) == team and int(mons[i]["hp"]) > 0:
			out.append(i)
	return out


## Ataque que el combatiente esta obligado a seguir usando (carga, racha, Venganza) o "".
func forced_move(i: int) -> String:
	var v: Dictionary = mons[i]["v"]
	if v.has("recharge"):
		return str(v["recharge"])
	if v.has("charge"):
		return str(v["charge"])
	if v.has("lock"):
		return str((v["lock"] as Dictionary)["move"])
	return ""


func can_use(i: int, slot: int) -> bool:
	var u: Dictionary = mons[i]
	var v: Dictionary = u["v"]
	var id := str((u["moves"] as Array)[slot])
	if pp_of(i, id) <= 0:
		return false
	if v.has("disable") and str((v["disable"] as Array)[0]) == id:
		return false
	if v.has("taunt") and not Data.is_damaging(id):
		return false
	if v.has("torment") and str(v.get("last", "")) == id:
		return false
	return true


## PP que le quedan al combatiente en ese ataque.
func pp_of(i: int, id: String) -> int:
	return int((mons[i].get("pp", {}) as Dictionary).get(id, pp_top(i, id)))


## PP maximos (con Mas PP).
func pp_top(i: int, id: String) -> int:
	return int((mons[i].get("pp_max", {}) as Dictionary).get(id, Data.MOVES[id]["pp"]))


func usable_slots(i: int) -> Array:
	var out: Array = []
	for slot in (mons[i]["moves"] as Array).size():
		if can_use(i, slot):
			out.append(slot)
	return out


func needs_target(i: int, mv: Dictionary) -> bool:
	var kind := str(mv["target"])
	if kind == "foe" or kind == "me_first":
		return true
	return int(mv["fx"]) == 110 and (mons[i]["types"] as Array).has("ghost")


## Lo que los clientes necesitan saber de cada combatiente ademas de los PS.
func state_of(i: int) -> Dictionary:
	var off: Array = []
	for slot in (mons[i]["moves"] as Array).size():
		if not can_use(i, slot):
			off.append(slot)
	var pp: Array = []
	for id in mons[i]["moves"]:
		pp.append([pp_of(i, str(id)), pp_top(i, str(id))])
	var team_bench: Array = []
	if _player(i):
		for m in bench[i]:
			team_bench.append({"name": m["name"], "level": m["level"], "hp": m["hp"], "max_hp": m["max_hp"], "status": m["status"]})
	var usable := {}
	if i < 2:
		for id in items[i]:
			if int(items[i][id]) > 0 and (wild and bool(room[i]) or not ItemData.info(str(id)).has("ball")):
				usable[id] = int(items[i][id])
	return {"status": str(mons[i]["status"]), "pp": pp, "conf": (mons[i]["v"] as Dictionary).has("conf"),
		"ability": Data.ability_name(str(mons[i]["ability"])),
		"forced": forced_move(i), "off": off, "bench": team_bench, "replace": waiting_replace().has(i),
		"can_switch": _player(i) and not trapped(i) and not bench_alive(i).is_empty(),
		"can_run": wild and i < 2 and not trapped(i), "items": usable, "focus": (mons[i]["v"] as Dictionary).has("focus")}


func states() -> Array:
	var out: Array = []
	for i in mons.size():
		out.append(state_of(i))
	return out


func public_mon(i: int) -> Dictionary:
	var m: Dictionary = mons[i]
	var d := {
		"species": m["species"], "name": m["name"], "types": (m["types"] as Array).duplicate(),
		"type": m["type"], "level": m["level"], "team": m["team"],
		"hp": m["hp"], "max_hp": m["max_hp"],
		"moves": (m["moves"] as Array).duplicate(), "absent": is_absent(i),
	}
	d.merge(state_of(i))
	return d


## Copia de lo que necesitan los clientes para dibujar el combate.
func public_state() -> Array:
	var out: Array = []
	for i in mons.size():
		out.append(public_mon(i))
	return out


## Valida una accion de un combatiente. El servidor la usa con lo que envia el cliente.
func valid_action(i: int, move_slot: int, target: int) -> bool:
	if over or i < 0 or i >= mons.size():
		return false
	if move_slot == SWITCH:
		if not _player(i) or not bench_alive(i).has(target):
			return false
		if waiting_replace().has(i):
			return true
		return waiting_replace().is_empty() and int(mons[i]["hp"]) > 0 and not trapped(i) and forced_move(i) == ""
	if int(mons[i]["hp"]) <= 0 or not waiting_replace().is_empty():
		return false
	if move_slot == ITEM:
		return _item_ok(i, target)
	if move_slot == RUN:
		return wild and i < 2 and not trapped(i)
	var moves: Array = mons[i]["moves"]
	if move_slot == BALL:
		return wild and i < 2 and int(balls[i]) > 0 and target >= 2 and target < mons.size() and int(mons[target]["hp"]) > 0
	if forced_move(i) != "":
		return true
	var mv: Dictionary = STRUGGLE_MOVE
	if move_slot == STRUGGLE:
		if not usable_slots(i).is_empty():
			return false
	else:
		if move_slot < 0 or move_slot >= moves.size() or not can_use(i, move_slot):
			return false
		mv = Data.MOVES[moves[move_slot]]
	if needs_target(i, mv):
		if target < 0 or target >= mons.size():
			return false
		if int(mons[target]["team"]) == int(mons[i]["team"]):
			return false
		if int(mons[target]["hp"]) <= 0:
			return false
	return true


# ---------------------------------------------------------------- estadisticas y dano

static func stage_mult(stage: int) -> float:
	if stage >= 0:
		return (2.0 + float(stage)) / 2.0
	return 2.0 / (2.0 - float(stage))


func _eff_stat(m: Dictionary, key: String) -> float:
	return float(m[key]) * stage_mult(_stage(m, key))


func _stage(m: Dictionary, key: String) -> int:
	var s := int((m["stages"] as Dictionary)[key])
	return clampi(s * 2, STAGE_MIN, STAGE_MAX) if _has(m, "simple") else s


func _speed(i: int) -> int:
	var m: Dictionary = mons[i]
	var s := _eff_stat(m, "spe")
	if _has(m, "quick_feet") and str(m["status"]) != "":
		s *= 1.5
	elif str(m["status"]) == "par":
		s *= 0.25
	if (_has(m, "swift_swim") and _sky() == "rain") or (_has(m, "chlorophyll") and _sky() == "sun") \
			or (_has(m, "sand_rush") and _sky() == "sand"):
		s *= 2.0
	if (sides[int(m["team"])] as Dictionary).has("tailwind"):
		s *= 2.0
	return int(floor(s))


## Dano base sin modificadores (formula de la 4.a generacion).
func _base_damage(u: Dictionary, mv: Dictionary, t: Dictionary, crit: bool, power: float = -1.0) -> float:
	var physical := str(mv["category"]) == "physical"
	var a_key := "atk" if physical else "spa"
	var d_key := "def" if physical else "spd"
	var a_stage := _stage(u, a_key)
	var d_stage := _stage(t, d_key)
	if not is_same(u, t):
		if _has(t, "unaware"):
			a_stage = 0
		if _has(u, "unaware"):
			d_stage = 0
	if crit:
		a_stage = maxi(0, a_stage)     # un critico ignora lo que baja el ataque propio...
		d_stage = mini(0, d_stage)     # ...y lo que sube la defensa rival
	var a: float = float(u[a_key]) * stage_mult(a_stage)
	var d: float = maxf(1.0, float(t[d_key]) * stage_mult(d_stage))
	var pw: float = float(mv["power"]) if power < 0.0 else power
	if _has(u, "guts") and physical and str(u["status"]) != "":
		a *= 1.5
	if _has(u, "hustle") and physical:
		a *= 1.5
	if _has(u, "solar_power") and not physical and _sky() == "sun":
		a *= 1.5
	if _has(u, "technician") and pw <= 60.0:
		pw *= 1.5
	if _has(u, "iron_fist") and bool(mv.get("punch", false)):
		pw *= 1.2
	if _has(u, "reckless") and int(mv.get("drain", 0)) < 0:
		pw *= 1.2
	if _has(u, "sheer_force") and _has_side_effect(mv):
		pw *= 1.3
	if _has(u, "sand_force") and _sky() == "sand" and ["rock", "ground", "steel"].has(str(mv["type"])):
		pw *= 1.3
	if _sky() == "sun" and a_key == "atk" and _on_field("flower_gift", int(u["team"])):
		a *= 1.5
	if _sky() == "sun" and d_key == "spd" and _on_field("flower_gift", int(t["team"])):
		d *= 1.5
	var pinch: String = {"grass": "overgrow", "fire": "blaze", "water": "torrent", "bug": "swarm"}.get(str(mv["type"]), "-")
	if _has(u, pinch) and int(u["hp"]) * 3 <= int(u["max_hp"]):
		pw *= 1.5
	if _has(t, "thick_fat") and (str(mv["type"]) == "fire" or str(mv["type"]) == "ice"):
		pw *= 0.5
	if str(mv["type"]) == "fire" and (u.get("v", {}) as Dictionary).has("flash"):
		pw *= 1.5
	if _has(u, "rivalry") and str(u["sex"]) != "" and str(t["sex"]) != "":
		pw *= 1.25 if str(u["sex"]) == str(t["sex"]) else 0.75
	return floor(floor(floor(2.0 * float(u["level"]) / 5.0 + 2.0) * pw * a / d) / 50.0) + 2.0


func _has_side_effect(mv: Dictionary) -> bool:
	return str(mv["category"]) != "status" and (str(mv["ail"]) != "" and str(mv["ail"]) != "trap" or int(mv["flinch"]) > 0 \
		or ([6, 7].has(int(mv["meta"])) and int(mv["stat_p"]) > 0))


func _stab(u: Dictionary, mv: Dictionary) -> float:
	return 1.5 if (u["types"] as Array).has(str(mv["type"])) else 1.0


func _eff(mv: Dictionary, t: Dictionary) -> float:
	var kind := str(mv["type"])
	var v: Dictionary = t.get("v", {})
	if kind == "ground" and v.has("rise") and gravity == 0:
		return 0.0
	var row: Dictionary = Data.TYPE_CHART.get(kind, {})
	var out := 1.0
	for ty in (t["types"] as Array):
		var name := str(ty)
		if name == "flying" and v.has("roost"):
			continue
		var x := float(row.get(name, 1.0))
		if x == 0.0:
			if (name == "flying" and kind == "ground" and gravity > 0) \
					or (name == "ghost" and (v.has("foresight") or (_attacker >= 0 and str(mons[_attacker]["ability"]) == "scrappy")) and (kind == "normal" or kind == "fighting")) \
					or (name == "dark" and kind == "psychic" and v.has("miracle")):
				x = 1.0
		out *= x
	return out


## Potencia real de los ataques de potencia variable.
func _power(i: int, t: int, mv: Dictionary) -> float:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	var v: Dictionary = u["v"]
	var p := float(mv["power"])
	var hp := float(u["hp"])
	var full := float(u["max_hp"])
	match int(mv["fx"]):
		122, 124:      # sin amistad: potencia media fija
			p = 70.0
		231:
			p *= 2.0 if (tg["v"] as Dictionary).has("moved") else 1.0
		234:
			var held := ItemData.info(_held(u))
			p = float(held.get("fling", 10 if held.has("berry") else 30))
		100:
			var k := int(48.0 * hp / full)
			p = 200.0 if k < 2 else 150.0 if k < 5 else 100.0 if k < 10 else 80.0 if k < 17 else 40.0 if k < 33 else 20.0
		127:
			p = _magnitude if _magnitude > 0.0 else 70.0
		118:
			p *= pow(2.0, int(v.get("roll", 0))) * (2.0 if v.has("curl") else 1.0)
		120:
			p = minf(160.0, p * pow(2.0, int(v.get("fury", 0))))
		152:
			p *= 1.0 if _sky() == "" or _sky() == "sun" else 0.5
		170:
			p *= 2.0 if ["brn", "psn", "tox", "par"].has(str(u["status"])) else 1.0
		172:
			p *= 2.0 if str(tg["status"]) == "par" else 1.0
		186:
			p *= 2.0 if int(v.get("took_from", -1)) == t else 1.0
		191:
			p = floor(150.0 * hp / full)
		197:
			var kg := float(tg["weight"]) / 10.0 * (2.0 if _has(tg, "heavy_metal") else 1.0)
			p = 20.0 if kg < 10.0 else 40.0 if kg < 25.0 else 60.0 if kg < 50.0 else 80.0 if kg < 100.0 else 100.0 if kg < 200.0 else 120.0
		218:
			p *= 2.0 if str(tg["status"]) == "slp" else 1.0
		220:
			p = minf(150.0, floor(25.0 * _speed(t) / maxf(1.0, float(_speed(i)))) + 1.0)
		222:
			p *= 2.0 if int(tg["hp"]) * 2 <= int(tg["max_hp"]) else 1.0
		232:
			p *= 2.0 if (tg["v"] as Dictionary).has("took") else 1.0
		246:
			var boosts := 0
			for k in (tg["stages"] as Dictionary):
				boosts += maxi(0, int((tg["stages"] as Dictionary)[k]))
			p = minf(200.0, 60.0 + 20.0 * boosts)
	return maxf(1.0, p)


func _sport(key: String) -> bool:
	for m in mons:
		if int(m["hp"]) > 0 and (m["v"] as Dictionary).has(key):
			return true
	return false


func _damage(i: int, t: int, mv: Dictionary, power: float, eff: float, crit: bool, targets: int) -> int:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	var physical := str(mv["category"]) == "physical"
	var base := _base_damage(u, mv, tg, crit, power) - 2.0
	if physical and str(u["status"]) == "brn" and int(mv["fx"]) != 170 and not _has(u, "guts"):
		base = floor(base / 2.0)
	if not crit and not _has(u, "infiltrator") and (sides[int(tg["team"])] as Dictionary).has("reflect" if physical else "light"):
		base = floor(base * 2.0 / 3.0)
	if _sky() == "sand" and not physical and (tg["types"] as Array).has("rock"):
		base = floor(base / 1.5)
	base += 2.0
	var m := _stab(u, mv) * eff
	if targets > 1:
		m *= 0.75
	if crit:
		m *= 1.5
		if _has(u, "sniper"):
			m *= 1.5
	if eff < 1.0 and _has(u, "tinted_lens"):
		m *= 2.0
	var kind := str(mv["type"])
	if _sky() == "sun":
		m *= 1.5 if kind == "fire" else (0.5 if kind == "water" else 1.0)
	if _sky() == "rain":
		m *= 1.5 if kind == "water" else (0.5 if kind == "fire" else 1.0)
	if (kind == "electric" and _sport("mud_sport")) or (kind == "fire" and _sport("water_sport")):
		m *= 0.5
	var v: Dictionary = u["v"]
	if v.has("helped"):
		m *= 1.5
	m *= float(v.get("boost", 1.0))
	if str(_held_info(u).get("power_type", "-")) == kind:
		m *= 1.2
	if _held(u) == "metronome":
		m *= 1.0 + 0.1 * mini(10, int(v.get("metro", 0)))
	var resist := str(_held_info(tg).get("resist", ""))
	if resist == kind and (eff > 1.0 or kind == "normal"):
		m *= 0.5
		_msg("¡%s debilita el golpe con su %s!" % [_name(t), ItemData.item_name(_held(tg))])
		_consume(tg)
	var roll: float = float(rng.randi_range(85, 100)) / 100.0
	return maxi(1, int(floor(base * m * roll)))


# ---------------------------------------------------------------- IA basica

func _estimate(i: int, mv: Dictionary, t: int) -> float:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	var fx := int(mv["fx"])
	if str(mv["category"]) == "status":
		if [33, 38, 133, 215].has(fx):
			return 1000.0 if int(u["hp"]) * 2 < int(u["max_hp"]) else 0.0
		if [2, 67, 68, 188].has(fx):
			return 1.0 if str(tg["status"]) == "" else 0.0
		# Un cambio de estadistica solo vale algo si todavia puede moverse; asi la IA prefiere atacar.
		var changes: Array = mv["stat"]
		if not changes.is_empty():
			var e: Array = changes[0]
			var cur := int((tg["stages"] as Dictionary)[str(e[0])])
			if (int(e[1]) < 0 and cur <= STAGE_MIN) or (int(e[1]) > 0 and cur >= STAGE_MAX):
				return 0.0
			return 1.0
		return 0.5
	var acc: float = 100.0 if int(mv["acc"]) == 0 else float(mv["acc"])
	var eff := _eff(mv, tg)
	if eff == 0.0:
		return 0.0
	match fx:
		39:
			return float(tg["hp"]) * 0.3 if int(tg["level"]) <= int(u["level"]) else 0.0
		41:
			return float(tg["hp"]) * 0.5 * acc / 100.0
		42:
			return 40.0
		88:
			return float(u["level"])
		131:
			return 20.0
		190:
			return maxf(0.0, float(int(tg["hp"]) - int(u["hp"])))
		27, 228:
			return 2.0
		223, 234:
			return 0.0
		9:
			if str(tg["status"]) != "slp":
				return 0.0
		159:
			if int((u["v"] as Dictionary).get("active", 0)) > 0:
				return 0.0
	var s := _base_damage(u, mv, tg, false, _power(i, t, mv)) * eff * _stab(u, mv) * acc / 100.0
	if fx == 8:
		s *= 0.4
	if [40, 76, 146, 149, 152, 156, 257, 264].has(fx):
		s *= 0.6
	if not (mv["hits"] as Array).is_empty():
		s *= 2.0 if int((mv["hits"] as Array)[1]) == 2 else 3.0
	return s


## Elige la accion de un combatiente: casi siempre la de mayor dano esperado, a veces al azar.
## Los rivales la usan siempre; para los jugadores es la eleccion automatica al agotarse el tiempo.
func ai_action(i: int) -> Dictionary:
	if waiting_replace().has(i):
		return {"slot": SWITCH, "target": int(bench_alive(i)[0])}
	var u: Dictionary = mons[i]
	var team: int = int(u["team"])
	var foes: Array = alive_of_team(1 - team)
	var moves: Array = u["moves"]
	var first_foe := -1 if foes.is_empty() else int(foes[0])
	var slots := usable_slots(i)
	if team == 0:
		var safe := slots.filter(func(s): return not PHAZE_FX.has(int(Data.MOVES[moves[s]]["fx"])))
		if not safe.is_empty():
			slots = safe
	if slots.is_empty():
		return {"slot": STRUGGLE, "target": first_foe}

	if rng.randi_range(1, 100) <= (0 if smart and team == 1 else 20):
		var rs := int(slots[rng.randi_range(0, slots.size() - 1)])
		var rt := -1
		if needs_target(i, Data.MOVES[moves[rs]]) and not foes.is_empty():
			rt = int(foes[rng.randi_range(0, foes.size() - 1)])
		return {"slot": rs, "target": rt}

	var best_score := -INF
	var best := {"slot": int(slots[0]), "target": first_foe}
	for slot in slots:
		var mv: Dictionary = Data.MOVES[moves[slot]]
		var kind: String = str(mv["target"])
		if needs_target(i, mv):
			for f in foes:
				var s: float = _estimate(i, mv, f)
				if s > best_score:
					best_score = s
					best = {"slot": slot, "target": int(f)}
			continue
		var total := 0.0
		if kind == "all_foes" or kind == "all_others" or kind == "random_foe":
			for f in foes:
				total += _estimate(i, mv, f) * 0.75
			if kind == "all_others":
				for a in alive_of_team(team):
					if int(a) != i:
						total -= _estimate(i, mv, a) * 0.75
		else:
			total = _estimate(i, mv, i) if str(mv["category"]) == "status" else 2.0
		if total > best_score:
			best_score = total
			best = {"slot": slot, "target": -1}
	return best


# ---------------------------------------------------------------- resolucion de un turno

func _move_data(id: String) -> Dictionary:
	return STRUGGLE_MOVE if id == "struggle" else Data.MOVES[id]


func _choose(i: int, actions: Dictionary) -> Dictionary:
	var forced := forced_move(i)
	if forced == "" and _player(i) and actions.has(i):
		var special: Dictionary = actions[i]
		if [SWITCH, RUN, ITEM].has(int(special["slot"])) and valid_action(i, int(special["slot"]), int(special["target"])):
			return {"slot": int(special["slot"]), "move": "", "target": int(special["target"])}
	var ball: bool = actions.has(i) and int((actions[i] as Dictionary)["slot"]) == BALL
	if forced != "" and not (ball and valid_action(i, BALL, int((actions[i] as Dictionary)["target"]))):
		return {"slot": 0, "move": forced, "target": int((mons[i]["v"] as Dictionary).get("aim", -1))}
	var act: Dictionary = {}
	if _player(i) and actions.has(i):
		var a: Dictionary = actions[i]
		if valid_action(i, int(a["slot"]), int(a["target"])):
			act = a
	if act.is_empty():
		act = ai_action(i)
	var slot := int(act["slot"])
	var id := ""
	if slot == STRUGGLE:
		id = "struggle"
	elif slot != BALL:
		id = str((mons[i]["moves"] as Array)[slot])
	return {"slot": slot, "move": id, "target": int(act["target"])}


## actions: {indice_combatiente: {"slot": int, "target": int}}
## Devuelve el registro de eventos del turno. Cada evento es un Dictionary con clave "t".
func resolve_turn(actions: Dictionary) -> Array:
	_log = []
	if over:
		return _log
	_attacker = -1
	if not _entered:
		_entered = true
		var first := [0, 1, 2, 3]
		first.sort_custom(func(a, b): return _speed(a) > _speed(b))
		for i in first:
			_on_entry(i)
	var waiting := waiting_replace()
	if not waiting.is_empty():      # fase de relevo: no gasta turno
		_plan = {}
		var wanted := {}
		for i in waiting:
			var a: Dictionary = actions.get(i, {})
			if not a.is_empty() and valid_action(i, int(a["slot"]), int(a["target"])):
				wanted[i] = bench[i][int(a["target"])]
		for i in waiting:
			var k := _bench_index(i, wanted.get(i, {}))
			if k < 0:
				if bench_alive(i).is_empty():
					continue
				k = int(bench_alive(i)[0])
			# Si ambos relevan a la vez, cada uno usa su propia banca (en un duelo doble, la comparten).
			_send_in(i, k, str((mons[i]["v"] as Dictionary).get("pivot", "")) == "baton" and int(mons[i]["hp"]) > 0)
		_check_end()
		if over:
			_log.append({"t": "end", "result": result})
		return _log
	for m in mons:
		for k in ["flinch", "protect", "endure", "helped", "follow", "took", "took_from", "moved", "roost", "snatch", "subhit"]:
			(m["v"] as Dictionary).erase(k)
	_plan = {}
	var order: Array = []
	for i in mons.size():
		if int(mons[i]["hp"]) <= 0:
			continue
		var act := _choose(i, actions)
		if int(act["slot"]) == SWITCH and int(act["target"]) < (bench[i] as Array).size():
			act["mon"] = bench[i][int(act["target"])]
		_plan[i] = act
		var kind_slot := int(act["slot"])
		var prio := 8 if kind_slot == RUN else 7 if kind_slot == SWITCH or kind_slot == ITEM else 6 if kind_slot == BALL \
			else int(_move_data(str(act["move"]))["prio"])
		var claw := 0
		if kind_slot >= 0 and _held(mons[i]) == "quick_claw" and rng.randi_range(1, 5) == 1:
			claw = 1
			_msg("¡La Garra Rápida de %s le da ventaja!" % _name(i))
		order.append({"i": i, "prio": prio, "claw": claw, "spe": -_speed(i) if trick_room > 0 else _speed(i), "tie": rng.randi()})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["prio"] != b["prio"]:
			return a["prio"] > b["prio"]
		if a["claw"] != b["claw"]:
			return a["claw"] > b["claw"]
		if a["spe"] != b["spe"]:
			return a["spe"] > b["spe"]
		return a["tie"] > b["tie"])

	for entry in order:
		var i: int = entry["i"]
		if int(mons[i]["hp"]) <= 0 or not _plan.has(i):
			continue
		var act: Dictionary = _plan[i]
		if int(act["slot"]) == RUN:
			_run_away(i)
		elif int(act["slot"]) == ITEM:
			_use_item(i, int(act["target"]))
		elif int(act["slot"]) == SWITCH:
			_switch(i, _bench_index(i, act.get("mon", {})))
		elif (mons[i]["v"] as Dictionary).has("moved"):
			pass      # ya actuo (Persecucion)
		elif int(act["slot"]) == BALL:
			_throw_ball(i, int(act["target"]))
		else:
			_act(i, str(act["move"]), int(act["target"]))
		_berries()
		if _check_end():
			break

	if not over:
		_end_of_turn()
		_berries()
		if not _check_end():
			if not pvp:
				_enemy_replacements()
			# Un Relevo sin nadie a quien pasar se anula.
			for i in mons.size():
				if _player(i) and bench_alive(i).is_empty():
					(mons[i]["v"] as Dictionary).erase("pivot")
	turn += 1
	if over:
		_log.append({"t": "end", "result": result})
	return _log


# ---------------------------------------------------------------- eventos

func _msg(text: String) -> void:
	_log.append({"t": "msg", "text": text})


func _fail() -> void:
	_msg("Pero falló.")


func _name(i: int) -> String:
	if pvp:
		return "%s (%s)" % [str(mons[i]["name"]), str(owners[int(mons[i]["team"])])]
	return str(mons[i]["name"])


func _badge(i: int, text: String) -> void:
	_log.append({"t": "status", "target": i, "status": str(mons[i]["status"]),
		"conf": (mons[i]["v"] as Dictionary).has("conf"), "text": text})


func _damage_event(i: int, amount: int, eff: float, crit: bool, text: String) -> void:
	_log.append({"t": "damage", "target": i, "amount": amount, "hp": int(mons[i]["hp"]),
		"eff": eff, "crit": crit, "text": text})


func _faint(i: int) -> void:
	mons[i]["hp"] = 0
	mons[i]["v"] = {}
	mons[i]["status"] = ""
	_log.append({"t": "faint", "target": i, "text": "%s se debilita." % _name(i)})
	_report_defeat(mons[i])


func _report_defeat(m: Dictionary) -> void:
	if pvp or int(m["team"]) != 1 or m.has("paid") or not on_defeat.is_valid():
		return
	m["paid"] = true
	on_defeat.call(m)


## Pone a un Pokemon propio (equipo `idx`) en su nuevo nivel, en medio del combate.
func level_up(i: int, idx: int, level: int, learned: Array) -> void:
	for m in [mons[i]] + (bench[i] as Array):
		if int(m.get("idx", -1)) != idx:
			continue
		var st := Data.calc_stats(str(m["species"]), level)
		if int(m["hp"]) > 0:
			m["hp"] = int(m["hp"]) + maxi(0, int(st["hp"]) - int(m["max_hp"]))
		m["level"] = level
		m["max_hp"] = int(st["hp"])
		for k in ["atk", "def", "spa", "spd", "spe"]:
			m[k] = int(st[k])
		for id in learned:
			if not (m["moves"] as Array).has(id) and (m["moves"] as Array).size() < 4:
				(m["moves"] as Array).append(id)
				(m["pp"] as Dictionary)[id] = int(Data.MOVES[id]["pp"])
				(m["pp_max"] as Dictionary)[id] = int(Data.MOVES[id]["pp"])
		if is_same(m, mons[i]):
			_log.append({"t": "level", "target": i, "mon": public_mon(i)})


func _protected(i: int) -> bool:
	return protect_players and int(mons[i]["team"]) == 0


## Perdida de PS que no viene de un golpe (veneno, retroceso, clima...).
func _hurt(i: int, amount: int, text: String) -> void:
	var m: Dictionary = mons[i]
	if int(m["hp"]) <= 0:
		return
	var dmg := mini(maxi(1, amount), int(m["hp"]) - (1 if _protected(i) else 0))
	if dmg <= 0:
		return
	m["hp"] = int(m["hp"]) - dmg
	_damage_event(i, dmg, 1.0, false, text % _name(i))
	if int(m["hp"]) <= 0:
		_faint(i)


func _heal(i: int, amount: int, text: String) -> bool:
	var m: Dictionary = mons[i]
	var gain := mini(amount, int(m["max_hp"]) - int(m["hp"]))
	if int(m["hp"]) <= 0 or gain <= 0:
		return false
	m["hp"] = int(m["hp"]) + gain
	_log.append({"t": "heal", "target": i, "amount": gain, "hp": int(m["hp"]), "text": text % _name(i)})
	return true


func _inflict(t: int, status: String, from: int, loud: bool) -> bool:
	var tg: Dictionary = mons[t]
	if int(tg["hp"]) <= 0:
		return false
	if str(tg["status"]) != "":
		if loud:
			_fail()
		return false
	if from != t and (sides[int(tg["team"])] as Dictionary).has("safeguard") and not (from >= 0 and _has(mons[from], "infiltrator")):
		if loud:
			_msg("¡%s está protegido por Velo Sagrado!" % _name(t))
		return false
	var types: Array = tg["types"]
	var immune: bool = (status == "brn" and types.has("fire")) or (status == "frz" and types.has("ice")) \
		or (status == "par" and types.has("electric")) \
		or (status == "brn" and _has(tg, "water_veil")) or (status == "par" and _has(tg, "limber")) or (_has(tg, "leaf_guard") and _sky() == "sun") \
		or ((status == "psn" or status == "tox") and (types.has("poison") or types.has("steel"))) \
		or (status == "slp" and ((tg["v"] as Dictionary).has("no_sleep") or _sport("uproar") or _has(tg, "insomnia") or _has(tg, "vital_spirit")))
	if immune:
		if loud:
			_msg("No afecta a %s…" % _name(t))
		return false
	tg["status"] = status
	tg["count"] = rng.randi_range(2, 5) if status == "slp" else 0
	_badge(t, str(STATUS_TEXT[status]) % _name(t))
	if from >= 0 and from != t and _has(tg, "synchronize") and status != "slp" and status != "frz" and str(mons[from]["status"]) == "":
		_say_ability(t, "Devuelve el problema.")
		_inflict(from, "psn" if status == "tox" else status, t, false)
	return true


func _cure(i: int, text: String) -> void:
	mons[i]["status"] = ""
	_badge(i, text % _name(i))


func _confuse(t: int, from: int, loud: bool) -> void:
	var v: Dictionary = mons[t]["v"]
	if int(mons[t]["hp"]) <= 0:
		return
	if v.has("conf") or (from != t and (sides[int(mons[t]["team"])] as Dictionary).has("safeguard")):
		if loud:
			_fail()
		return
	if _has(mons[t], "own_tempo"):
		if loud:
			_say_ability(t, "No se confunde.")
		return
	v["conf"] = rng.randi_range(2, 5)
	_badge(t, "%s está confuso." % _name(t))


func _boost(t: int, key: String, change: int, from: int) -> void:
	var tg: Dictionary = mons[t]
	if int(tg["hp"]) <= 0:
		return
	if change < 0 and int(mons[from]["team"]) != int(tg["team"]) and (sides[int(tg["team"])] as Dictionary).has("mist") \
			and not _has(mons[from], "infiltrator"):
		_msg("¡La neblina protege a %s!" % _name(t))
		return
	if change < 0 and key == "acc" and from != t and _has(tg, "keen_eye"):
		_say_ability(t, "Su precisión no baja.")
		return
	if change < 0 and key == "def" and from != t and _has(tg, "big_pecks"):
		_say_ability(t, "Su Defensa no baja.")
		return
	var stages: Dictionary = tg["stages"]
	var old := int(stages[key])
	var now := clampi(old + change, STAGE_MIN, STAGE_MAX)
	var sname: String = str(Data.STAT_LABELS.get(key, key))
	if now == old:
		_msg("%s de %s no puede %s más." % [sname, _name(t), "subir" if change > 0 else "bajar"])
		return
	stages[key] = now
	var word := "subió" if change > 0 else "bajó"
	if absi(change) >= 2:
		word += " mucho"
	_log.append({"t": "stat", "target": t, "stat": key, "change": change, "stage": now,
		"text": "%s de %s %s." % [sname, _name(t), word]})
	if change < 0 and int(mons[from]["team"]) != int(tg["team"]) and _has(tg, "defiant"):
		_say_ability(t, "¡No se achica!")
		_boost(t, "atk", 2, t)


func _apply_stats(t: int, changes: Array, from: int) -> void:
	for entry in changes:
		var e: Array = entry
		_boost(t, str(e[0]), int(e[1]), from)


## El Pokemon abandona el combate (salvajes que huyen).
func _flee(i: int, text: String) -> void:
	mons[i]["hp"] = 0
	mons[i]["fled"] = true
	mons[i]["v"] = {}
	_log.append({"t": "flee", "target": i, "text": text % _name(i)})


func _escape(text: String) -> void:
	over = true
	result = "flee"
	_msg(text)


# ---------------------------------------------------------------- captura

## Probabilidad de captura (formula de la 3.a/4.a generacion, en una sola tirada).
func capture_chance(t: int, ball: float = 1.0) -> float:
	var m: Dictionary = mons[t]
	var rate := float((Data.SPECIES[str(m["species"])] as Dictionary)["catch"])
	var full := float(m["max_hp"])
	var status := str(m["status"])
	var bonus := 2.0 if status == "slp" or status == "frz" else (1.5 if status != "" else 1.0)
	return clampf((3.0 * full - 2.0 * float(m["hp"])) * rate / (3.0 * full) / 255.0 * bonus * ball, 0.02, 1.0)


func _throw_ball(i: int, target: int, id: String = "ball") -> void:
	var label := ItemData.item_name(id)
	if int(mons[target]["hp"]) <= 0:
		_msg("Ya no hay a quién lanzar la %s." % label)
		return
	if id == "ball":
		balls[i] = int(balls[i]) - 1
	var tg: Dictionary = mons[target]
	_msg("¡%s lanza una %s!" % ["El anfitrión" if i == 0 else "El invitado", label])
	var power := 3.5 if id == "dusk_ball" and dark else float(ItemData.info(id)["ball"])
	var ok := id == "master_ball" or rng.randf() < capture_chance(target, power)
	if ok:
		var got := {"owner": i, "species": tg["species"], "level": tg["level"], "ab": tg["ab"], "sx": tg["sx"]}
		if str(tg["item"]) != "":
			got["item"] = tg["item"]
		if id != "heal_ball":
			if int(tg["hp"]) < int(tg["max_hp"]):
				got["hp"] = int(tg["hp"])
			if str(tg["status"]) != "":
				got["status"] = tg["status"]
		tg["hp"] = 0
		captured.append(got)
	_log.append({"t": "ball", "target": target, "owner": i, "ok": ok,
		"text": ("¡%s atrapado!" if ok else "¡%s se escapó de la ball!") % tg["name"]})
	if ok:
		_report_defeat(tg)


# ---------------------------------------------------------------- un ataque

## Interrumpe cargas y rachas.
func _stop(i: int) -> void:
	for k in ["charge", "lock", "roll", "uproar", "bide", "bide_from", "fury", "chain"]:
		(mons[i]["v"] as Dictionary).erase(k)


func _can_act(i: int, id: String, mv: Dictionary) -> bool:
	var u: Dictionary = mons[i]
	var v: Dictionary = u["v"]
	if v.has("flinch") and not _has(u, "inner_focus"):
		if _has(u, "steadfast"):
			_say_ability(i, "¡No se rinde!")
			_boost(i, "spe", 1, i)
		_msg("¡%s retrocedió y no pudo moverse!" % _name(i))
		return false
	match str(u["status"]):
		"slp":
			u["count"] = int(u["count"]) - (2 if _has(u, "early_bird") else 1)
			if int(u["count"]) > 0 and not _sport("uproar"):
				_msg("%s está dormido." % _name(i))
				if int(mv["fx"]) != 98:
					return false
			else:
				_cure(i, "¡%s se despertó!")
		"frz":
			if int(mv["fx"]) != 126 and int(mv["fx"]) != 254 and rng.randi_range(1, 100) > 20:
				_msg("¡%s está congelado!" % _name(i))
				return false
			_cure(i, "¡%s se descongeló!")
		"par":
			if rng.randi_range(1, 4) == 1:
				_msg("¡%s está paralizado! No se puede mover." % _name(i))
				return false
	if v.has("conf"):
		v["conf"] = int(v["conf"]) - 1
		if int(v["conf"]) <= 0:
			v.erase("conf")
			_badge(i, "¡%s ya no está confuso!" % _name(i))
		else:
			_msg("%s está confuso…" % _name(i))
			if rng.randi_range(1, 2) == 1:
				var self_hit := _base_damage(u, STRUGGLE_MOVE, u, false, 40.0)
				_hurt(i, int(self_hit * rng.randi_range(85, 100) / 100.0), "¡%s se hirió a sí mismo por la confusión!")
				return false
	if v.has("love"):
		var crush := int(v["love"])
		if int(mons[crush]["hp"]) <= 0:
			v.erase("love")
		elif rng.randi_range(1, 2) == 1:
			_msg("El enamoramiento impide que %s ataque." % _name(i))
			return false
	if v.has("disable") and str((v["disable"] as Array)[0]) == id:
		_msg("¡%s tiene ese ataque anulado!" % _name(i))
		return false
	if v.has("taunt") and str(mv["category"]) == "status":
		_msg("%s no puede usar %s por la Mofa." % [_name(i), mv["name"]])
		return false
	return true


func _act(i: int, id: String, target: int) -> void:
	var mv := _move_data(id)
	(mons[i]["v"] as Dictionary)["moved"] = true
	if (mons[i]["v"] as Dictionary).has("recharge"):     # tras Hiperrayo se pierde un turno
		(mons[i]["v"] as Dictionary).erase("recharge")
		_msg("%s necesita recuperarse." % _name(i))
		return
	var continuing := forced_move(i) == id    # el segundo turno de una carga o racha no gasta PP
	if not _can_act(i, id, mv):
		_stop(i)
		return
	if not continuing and (mons[i]["moves"] as Array).has(id):
		mons[i]["pp"][id] = maxi(0, pp_of(i, id) - 1)
	_attacker = i
	_use_move(i, id, target)
	_attacker = -1
	(mons[i]["v"] as Dictionary)["last"] = id


func _pick_foe(i: int, target: int) -> int:
	var foes := alive_of_team(1 - int(mons[i]["team"]))
	if foes.is_empty():
		return -1
	for f in foes:
		if (mons[f]["v"] as Dictionary).has("follow"):
			return f
	return target if foes.has(target) else int(foes[0])


func _use_move(i: int, id: String, target: int) -> void:
	var u: Dictionary = mons[i]
	var v: Dictionary = u["v"]
	var mv := _move_data(id)
	var fx := int(mv["fx"])
	if fx == 204 and _sky() != "":     # Meteorobola
		mv = mv.duplicate()
		mv["type"] = {"rain": "water", "sand": "rock", "sun": "fire", "hail": "ice"}[_sky()]
		mv["power"] = 100
	var held := ItemData.info(_held(u))
	if fx == 223 and held.has("berry"):     # Don Natural: tipo segun la baya
		mv = mv.duplicate()
		mv["type"] = held["berry"]
		mv["power"] = 60
	_log.append({"t": "move", "user": i, "move": id, "text": "%s usa %s." % [u["name"], mv["name"]]})
	if fx == 86:
		_msg("¡Pero no pasó nada!")
		return
	if (fx == 223 and not held.has("berry")) or (fx == 234 and _held(u) == ""):
		_fail()
		return
	if fx == 171 and v.has("took"):
		_msg("¡%s perdió la concentración!" % _name(i))
		return
	if fx == 98:      # Sonambulo
		var pool: Array = (u["moves"] as Array).filter(func(x): return not [98, 171, 27, 40, 76, 146, 156, 257, 264, 152].has(int(_move_data(str(x))["fx"])))
		if str(u["status"]) != "slp" or pool.is_empty():
			_fail()
			return
		_use_move(i, str(pool[rng.randi_range(0, pool.size() - 1)]), target)
		return
	if fx == 181:     # Ayuda: un ataque al azar de los companeros en reserva
		var others: Array = bench[i] if _player(i) else reserve
		var known: Array = []
		for m in others:
			known.append_array((m as Dictionary)["moves"])
		known = known.filter(func(x): return not [181, 98, 10, 242, 27, 112, 117, 128].has(int(_move_data(str(x))["fx"])))
		if known.is_empty():
			_fail()
			return
		_use_move(i, str(known[rng.randi_range(0, known.size() - 1)]), target)
		return
	if fx == 169:     # Legado: el usuario se debilita y el rival pierde Ataque y At. Especial
		var foe := _pick_foe(i, target)
		if foe < 0:
			_fail()
			return
		_boost(foe, "atk", -2, i)
		_boost(foe, "spa", -2, i)
		_faint(i)
		return
	if str(mv["category"]) == "status" and str(mv["target"]) == "self":
		for j in mons.size():
			if j != i and int(mons[j]["hp"]) > 0 and (mons[j]["v"] as Dictionary).has("snatch"):
				(mons[j]["v"] as Dictionary).erase("snatch")
				_msg("¡%s roba el movimiento!" % _name(j))
				_use_move(j, id, -1)
				return
	v["metro"] = int(v.get("metro", 0)) + 1 if str(v.get("metro_move", "")) == id else 0
	v["metro_move"] = id
	if str(v.get("fury_move", "")) != id:
		v.erase("fury")
	v["fury_move"] = id
	if fx != 112 and fx != 117:
		v.erase("chain")
	if fx != 82:
		v.erase("rage")

	if fx == 10:      # Movimiento Espejo
		var copy := str(v.get("hit_move", ""))
		if copy == "" or [10, 242].has(int(_move_data(copy)["fx"])):
			_fail()
		else:
			_use_move(i, copy, int(v.get("hit_by", -1)))
		return
	if fx == 242:     # Yo Primero
		var foe := _pick_foe(i, target)
		if foe >= 0 and _plan.has(foe) and not (mons[foe]["v"] as Dictionary).has("moved"):
			var theirs := str((_plan[foe] as Dictionary)["move"])
			if theirs != "" and str(_move_data(theirs)["category"]) != "status" and int(_move_data(theirs)["fx"]) != 242:
				v["boost"] = 1.5
				_use_move(i, theirs, foe)
				(mons[i]["v"] as Dictionary).erase("boost")
				return
		_fail()
		return

	if [40, 76, 146, 156, 257, 264].has(fx) or (fx == 152 and _sky() != "sun"):      # cargan un turno
		if str(v.get("charge", "")) == id:
			v.erase("charge")
		else:
			v["charge"] = id
			v["aim"] = target
			_msg("%s está acumulando energía." % _name(i))
			if fx == 146:
				_boost(i, "def", 1, i)
			return

	if fx == 27:
		_bide(i, id, mv, target)
		return
	if fx == 128:     # Relevo
		var pool_ok: bool = not bench_alive(i).is_empty() if _player(i) else not reserve.is_empty()
		if not pool_ok:
			_fail()
			return
		v["pivot"] = "baton"
		_msg("%s prepara el relevo." % _name(i))
		return
	if fx == 179:     # copiar habilidad: sin efecto
		_fail()
		return
	if fx == 159 and int(v.get("active", 0)) > 0:
		_fail()
		return
	if fx == 249:     # Golpe Bajo: solo si el rival va a atacar y aun no lo ha hecho
		var foe := _pick_foe(i, target)
		var ok := false
		if foe >= 0 and _plan.has(foe) and not (mons[foe]["v"] as Dictionary).has("moved"):
			var theirs := str((_plan[foe] as Dictionary)["move"])
			ok = theirs != "" and str(_move_data(theirs)["category"]) != "status"
		if not ok:
			_fail()
			return
	if fx == 8:
		for j in mons.size():
			if int(mons[j]["hp"]) > 0 and _has(mons[j], "damp"):
				_say_ability(j, "La humedad impide la explosión.")
				return
	if fx == 127:
		var r := rng.randi_range(1, 100)
		var mag := 4 if r <= 5 else 5 if r <= 15 else 6 if r <= 35 else 7 if r <= 65 else 8 if r <= 85 else 9 if r <= 95 else 10
		_magnitude = [10.0, 30.0, 50.0, 70.0, 90.0, 110.0, 150.0][mag - 4]
		_msg("¡Magnitud %d!" % mag)
	if _field_move(i, mv):
		return

	var targets := _targets(i, mv, target)
	var connected := false
	if targets.is_empty():
		_msg("Pero no hay objetivo." if fx != 228 and fx != 177 else "Pero falló.")
	for t in targets:
		if over:
			break
		if _on_target(i, int(t), id, mv, targets.size()):
			connected = true
	if (fx == 223 or fx == 234) and str(u["item"]) != "":
		_consume(u)
	_after_use(i, id, mv, connected, target)


func _targets(i: int, mv: Dictionary, target: int) -> Array:
	var team: int = int(mons[i]["team"])
	var kind := str(mv["target"])
	var fx := int(mv["fx"])
	match kind:
		"foe", "me_first", "special":
			if fx == 228:      # Represion Metal: contra quien lo golpeo
				var from := int((mons[i]["v"] as Dictionary).get("took_from", -1))
				return [from] if from >= 0 and int(mons[from]["hp"]) > 0 and int(mons[from]["team"]) != team else []
			if fx == 110 and not (mons[i]["types"] as Array).has("ghost"):
				return [i]
			var t := _pick_foe(i, target)
			if t >= 0 and str(mv["type"]) == "water" and not _has(mons[t], "storm_drain"):
				for j in mons.size():
					if j != i and int(mons[j]["hp"]) > 0 and _has(mons[j], "storm_drain"):
						_say_ability(j, "¡Atrae el agua!")
						return [j]
			return [] if t < 0 else [t]
		"all_foes":
			return alive_of_team(1 - team)
		"all_others":
			var others := alive_of_team(0) + alive_of_team(1)
			others.erase(i)
			return others
		"self":
			return [i]
		"self_allies":
			return alive_of_team(team)
		"ally":
			var allies := alive_of_team(team)
			allies.erase(i)
			return allies
		"random_foe":
			var foes := alive_of_team(1 - team)
			return [] if foes.is_empty() else [foes[rng.randi_range(0, foes.size() - 1)]]
	return []


func _bide(i: int, id: String, mv: Dictionary, target: int) -> void:
	var v: Dictionary = mons[i]["v"]
	if not v.has("bide"):
		v["bide"] = 0
		v["lock"] = {"move": id, "n": 2}
		v["aim"] = target
		_msg("%s está aguantando." % _name(i))
		return
	var lock: Dictionary = v["lock"]
	lock["n"] = int(lock["n"]) - 1
	if int(lock["n"]) > 0:
		_msg("%s está aguantando." % _name(i))
		return
	var stored := int(v["bide"])
	var from := int(v.get("bide_from", -1))
	v.erase("lock")
	v.erase("bide")
	v.erase("bide_from")
	var t := _pick_foe(i, from if from >= 0 else target)
	if stored <= 0 or t < 0:
		_fail()
		return
	_msg("¡%s liberó su energía!" % _name(i))
	if _eff(mv, mons[t]) == 0.0:
		_msg("No afecta a %s…" % _name(t))
		return
	_strike(i, t, mv, stored * 2, 1.0, false)
	if int(mons[t]["hp"]) <= 0:
		_faint(t)


func _screen(team: int, key: String, turns: int, text: String) -> void:
	var side: Dictionary = sides[team]
	if side.has(key):
		_fail()
		return
	side[key] = turns
	_msg(text)


func _set_weather(kind: String, text: String) -> void:
	if weather == kind:
		_fail()
		return
	weather = kind
	weather_turns = 5
	_msg(text)


## Ataques que actuan sobre el campo, un equipo o el propio usuario. Devuelve false si no es uno de ellos.
func _field_move(i: int, mv: Dictionary) -> bool:
	var u: Dictionary = mons[i]
	var v: Dictionary = u["v"]
	var team := int(u["team"])
	var ours := "tu equipo" if team == 0 else "el equipo rival"
	if pvp:
		ours = "el equipo de %s" % str(owners[team])
	var fx := int(mv["fx"])
	match fx:
		36:
			_screen(team, "light", 5, "Una pantalla de luz protege a %s." % ours)
		66:
			_screen(team, "reflect", 5, "Un reflejo protege a %s." % ours)
		47:
			_screen(team, "mist", 5, "La neblina cubre a %s." % ours)
		125:
			_screen(team, "safeguard", 5, "Un velo sagrado protege a %s." % ours)
		226:
			_screen(team, "tailwind", 4, "¡Sopla un viento a favor de %s!" % ours)
		250:
			var side: Dictionary = sides[1 - team]
			if int(side.get("spikes", 0)) >= 2:
				_fail()
			else:
				side["spikes"] = int(side.get("spikes", 0)) + 1
				_msg("¡El suelo del rival se llenó de púas tóxicas!" if not pvp else "¡El suelo de %s se llenó de púas tóxicas!" % str(owners[1 - team]))
		165:
			_set_weather("hail", "¡Empezó a granizar!")
		80:
			var cost := int(u["max_hp"]) / 4
			if v.has("sub") or int(u["hp"]) <= cost:
				_fail()
			else:
				u["hp"] = int(u["hp"]) - cost
				v["sub"] = cost
				_damage_event(i, cost, 1.0, false, "%s crea un sustituto." % _name(i))
		185:
			if str(u["item"]) == "" and u.has("used") and str(u["item0"]) != "":
				u["item"] = u["item0"]
				u.erase("used")
				_msg("%s recuperó su objeto." % _name(i))
			else:
				_fail()
		196:
			v["snatch"] = true
			_msg("%s espera para robar un movimiento." % _name(i))
		260:
			trick_room = 0 if trick_room > 0 else 5
			_msg("¡Se distorsionaron las dimensiones!" if trick_room > 0 else "Las dimensiones volvieron a la normalidad.")
		267:
			if (sides[1 - team] as Dictionary).has("rocks"):
				_fail()
			else:
				sides[1 - team]["rocks"] = true
				_msg("¡Flotan rocas puntiagudas alrededor del rival!" if not pvp else "¡Flotan rocas puntiagudas alrededor de %s!" % str(owners[1 - team]))
		116:
			_set_weather("sand", "¡Se levantó una tormenta de arena!")
		137:
			_set_weather("rain", "¡Empezó a llover!")
		138:
			_set_weather("sun", "¡El sol pega fuerte!")
		241:
			_screen(team, "lucky", 5, "Un conjuro protege a %s de los golpes críticos." % ours)
		182:
			if v.has("ingrain"):
				_fail()
			else:
				v["ingrain"] = true
				_msg("%s echó raíces." % _name(i))
		214:
			u["types"] = ["normal"]
			_msg("%s cambió a tipo Normal." % _name(i))
		26:
			for m in mons:
				for k in (m["stages"] as Dictionary):
					(m["stages"] as Dictionary)[k] = 0
			_msg("Se anularon todos los cambios de estadísticas.")
		202:
			v["mud_sport"] = true
			_msg("Los ataques eléctricos perdieron potencia.")
		211:
			v["water_sport"] = true
			_msg("Los ataques de fuego perdieron potencia.")
		216:
			if gravity > 0:
				_fail()
			else:
				gravity = 5
				for m in mons:
					(m["v"] as Dictionary).erase("rise")
				_msg("¡La gravedad se intensificó!")
		115:
			var any := false
			for m in mons:
				if int(m["hp"]) > 0 and not (m["v"] as Dictionary).has("perish"):
					(m["v"] as Dictionary)["perish"] = 4
					any = true
			if any:
				_msg("Quien oiga el canto se debilitará en tres turnos.")
			else:
				_fail()
		103:
			_msg("Un suave aroma envuelve a %s." % ours)
			for a in alive_of_team(team):
				if str(mons[a]["status"]) != "":
					_cure(a, "%s se curó.")
		173:
			v["follow"] = true
			_msg("%s se convirtió en el centro de atención." % _name(i))
		112, 117:
			var n := int(v.get("chain", 0))
			if rng.randi_range(1, 1 << mini(n, 3)) == 1:
				v["protect" if fx == 112 else "endure"] = true
				v["chain"] = n + 1
				_msg(("%s se protege." if fx == 112 else "%s se prepara para aguantar.") % _name(i))
			else:
				v.erase("chain")
				_fail()
		_:
			return false
	return true


func _accurate(i: int, t: int, mv: Dictionary) -> bool:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	if t == i or (u["v"] as Dictionary).has("lock_on") or _has(u, "no_guard") or _has(tg, "no_guard"):
		return true
	var hidden := str((tg["v"] as Dictionary).get("charge", ""))
	if hidden == "dig" or hidden == "bounce" or hidden == "fly":      # bajo tierra o en el aire
		return false
	var acc := float(mv["acc"])
	var afx := int(mv["fx"])
	if (afx == 261 and _sky() == "hail") or (afx == 153 and _sky() == "rain"):
		return true
	if afx == 153 and _sky() == "sun":
		acc = 50.0
	if int(mv["fx"]) == 39:
		acc = 30.0 + int(u["level"]) - int(tg["level"])
	elif acc <= 0.0:
		return true
	var eva := 0 if _has(u, "unaware") else _stage(tg, "eva")
	if eva > 0 and (tg["v"] as Dictionary).has("foresight"):
		eva = 0
	var s := clampi((0 if _has(tg, "unaware") else _stage(u, "acc")) - eva, STAGE_MIN, STAGE_MAX)
	acc *= (3.0 + s) / 3.0 if s >= 0 else 3.0 / (3.0 - s)
	if gravity > 0:
		acc *= 5.0 / 3.0
	if _has(u, "compound_eyes"):
		acc *= 1.3
	if _has(u, "hustle") and str(mv["category"]) == "physical":
		acc *= 0.8
	if _has(tg, "sand_veil") and _sky() == "sand":
		acc *= 0.8
	if _has(tg, "tangled_feet") and (tg["v"] as Dictionary).has("conf"):
		acc *= 0.5
	return acc >= 100.0 or rng.randi_range(1, 100) <= int(acc)


func _on_target(i: int, t: int, id: String, mv: Dictionary, count: int) -> bool:
	var tg: Dictionary = mons[t]
	if int(tg["hp"]) <= 0:
		return false
	var v: Dictionary = tg["v"]
	var foe := int(tg["team"]) != int(mons[i]["team"])
	if t != i:
		v["hit_move"] = id
		v["hit_by"] = i
		if v.has("protect") and int(mv["fx"]) != 224 and (foe or str(mv["category"]) != "status"):
			_msg("¡%s se protegió!" % _name(t))
			return false
	if not _accurate(i, t, mv):
		_log.append({"t": "miss", "target": t, "text": "El ataque de %s falla." % _name(i)})
		return false
	if t != i and str(mv["type"]) == "fire" and _has(tg, "flash_fire") and str(tg["status"]) != "frz":
		v["flash"] = true
		_say_ability(t, "¡Absorbe el fuego!")
		return false
	if int(mv["fx"]) == 39 and _has(tg, "sturdy"):
		_say_ability(t, "¡Aguanta el golpe!")
		return false
	if t != i and v.has("sub") and str(mv["category"]) == "status" and int(tg["team"]) != int(mons[i]["team"]):
		_msg("El sustituto de %s lo bloquea." % _name(t))
		return false
	if str(mv["category"]) == "status":
		return _status_move(i, t, id, mv)
	return _damage_move(i, t, id, mv, count)


func _status_move(i: int, t: int, id: String, mv: Dictionary) -> bool:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	var uv: Dictionary = u["v"]
	var v: Dictionary = tg["v"]
	var fx := int(mv["fx"])
	match fx:
		168:
			return _inflict(t, "brn", i, true)
		192:
			var theirs: String = str(tg["ability"])
			tg["ability"] = u["ability"]
			u["ability"] = theirs
			_msg("%s intercambia habilidades con %s." % [_name(i), _name(t)])
		259:
			_boost(t, "eva", -1, i)
			for k in ["reflect", "light", "mist", "safeguard", "spikes", "rocks"]:
				(sides[int(tg["team"])] as Dictionary).erase(k)
		34:
			return _inflict(t, "tox", i, true)
		121:
			if v.has("love"):
				_fail()
				return false
			v["love"] = i
			_msg("¡%s se enamoró!" % _name(t))
		2:
			return _inflict(t, "slp", i, true)
		67:
			return _inflict(t, "psn", i, true)
		68:
			if _eff(mv, tg) == 0.0:
				_msg("No afecta a %s…" % _name(t))
				return false
			return _inflict(t, "par", i, true)
		50:
			_confuse(t, i, true)
		119:
			_boost(t, "atk", 2, i)
			_confuse(t, i, true)
		167:
			_boost(t, "spa", 1, i)
			_confuse(t, i, true)
		85:
			if (tg["types"] as Array).has("grass") or v.has("seed"):
				_fail()
				return false
			v["seed"] = i
			_msg("¡%s quedó infectado de drenadoras!" % _name(t))
		178:      # Truco: intercambiar objetos
			if (str(tg["item"]) == "" and str(mons[i]["item"]) == "") or _has(tg, "sticky_hold"):
				_fail()
				return false
			var mine: String = str(mons[i]["item"])
			mons[i]["item"] = tg["item"]
			tg["item"] = mine
			mons[i]["swapped"] = true
			tg["swapped"] = true
			_msg("¡%s y %s intercambiaron objetos!" % [_name(i), _name(t)])
		87:
			if not v.has("last") or v.has("disable") or str(v["last"]) == "struggle":
				_fail()
				return false
			v["disable"] = [str(v["last"]), 4]
			_msg("¡Se anuló %s de %s!" % [_move_data(str(v["last"]))["name"], _name(t)])
		95:
			uv["lock_on"] = 2
			_msg("%s apunta a %s." % [_name(i), _name(t)])
		107:
			v["trapped"] = true
			_msg("%s ya no puede escapar." % _name(t))
		114:
			v["foresight"] = true
			_msg("%s identificó a %s." % [_name(i), _name(t)])
		217:
			v["miracle"] = true
			_msg("%s identificó a %s." % [_name(i), _name(t)])
		166:
			v["torment"] = true
			_msg("%s no podrá repetir el mismo ataque." % _name(t))
		176:
			v["taunt"] = 3
			_msg("¡%s cayó en la mofa!" % _name(t))
		188:
			if str(tg["status"]) != "" or v.has("yawn") or v.has("no_sleep") or (sides[int(tg["team"])] as Dictionary).has("safeguard"):
				_fail()
				return false
			v["yawn"] = 2
			_msg("%s empieza a tener sueño." % _name(t))
		233:
			v["embargo"] = 5
			_msg("%s no puede usar objetos." % _name(t))
		235:
			var mine := str(u["status"])
			if mine == "" or not _inflict(t, mine, i, false):
				_fail()
				return false
			_cure(i, "%s se libró de su problema.")
		248:
			v["no_sleep"] = true
			_msg("%s ya no puede dormirse." % _name(t))
			if str(tg["status"]) == "slp":
				_cure(t, "¡%s se despertó!")
		144:
			u["stages"] = (tg["stages"] as Dictionary).duplicate()
			_msg("%s copió los cambios de %s." % [_name(i), _name(t)])
		110:
			if (u["types"] as Array).has("ghost") and t != i:
				if v.has("curse"):
					_fail()
					return false
				v["curse"] = true
				_msg("¡%s maldijo a %s!" % [_name(i), _name(t)])
				_hurt(i, int(u["max_hp"]) / 2, "%s sacrifica PS.")
			else:
				_boost(i, "spe", -1, i)
				_boost(i, "atk", 1, i)
				_boost(i, "def", 1, i)
		29:
			if not wild and not v.has("ingrain"):
				if not _drag_out(t):
					_fail()
					return false
				return true
			if not wild or v.has("trapped"):
				_fail()
				return false
			if int(u["team"]) == 1:
				_escape("¡Salieron despavoridos del combate!")
			else:
				_flee(t, "¡%s salió despavorido!")
		154:
			if not wild or uv.has("trapped"):
				_fail()
				return false
			if int(u["team"]) == 0:
				_escape("¡%s usó el teletransporte y escaparon!" % _name(i))
			else:
				_flee(i, "¡%s se teletransportó y huyó!")
		33, 133, 215:
			var part := 0.5
			if fx == 133 and _sky() != "":
				part = 0.25
			if fx == 215:
				uv["roost"] = true
			if not _heal(i, int(int(u["max_hp"]) * part), "%s recuperó PS."):
				_fail()
				return false
		38:
			if int(u["hp"]) >= int(u["max_hp"]) or uv.has("no_sleep") or _sport("uproar"):
				_fail()
				return false
			u["status"] = "slp"
			u["count"] = 3
			_badge(i, "%s se echó a dormir." % _name(i))
			_heal(i, int(u["max_hp"]), "%s recuperó la salud.")
		48:
			uv["focus"] = true
			_msg("%s se concentra al máximo." % _name(i))
		143:
			if int(u["hp"]) <= int(u["max_hp"]) / 2 or int((u["stages"] as Dictionary)["atk"]) >= STAGE_MAX:
				_fail()
				return false
			_hurt(i, int(u["max_hp"]) / 2, "%s sacrifica PS.")
			_boost(i, "atk", STAGE_MAX - int((u["stages"] as Dictionary)["atk"]), i)
		253:
			if gravity > 0 or uv.has("rise"):
				_fail()
				return false
			uv["rise"] = 5
			_msg("%s flota en el aire." % _name(i))
		177:
			if v.has("moved"):
				_fail()
				return false
			v["helped"] = true
			_msg("%s se dispone a ayudar a %s." % [_name(i), _name(t)])
		_:
			if (mv["stat"] as Array).is_empty():
				_fail()
				return false
			_apply_stats(t, mv["stat"], i)
			if id == "defense_curl":
				uv["curl"] = true
	return true


## Aplica un golpe (con las protecciones que tocan). No anuncia el debilitamiento.
func _strike(i: int, t: int, mv: Dictionary, dmg: int, eff: float, crit: bool) -> int:
	var tg: Dictionary = mons[t]
	var v: Dictionary = tg["v"]
	v.erase("subhit")
	if v.has("sub") and i != t:
		var soak := mini(dmg, int(v["sub"]))
		v["sub"] = int(v["sub"]) - soak
		v["subhit"] = true
		_msg("El sustituto de %s recibe el golpe." % _name(t))
		if int(v["sub"]) <= 0:
			v.erase("sub")
			_msg("El sustituto de %s desaparece." % _name(t))
		return soak
	var hp := int(tg["hp"])
	var cap := hp
	var spared := ""
	if dmg >= hp:
		if v.has("endure"):
			cap = hp - 1
			spared = "¡%s aguantó el golpe!"
		elif int(mv["fx"]) == 102:
			cap = hp - 1
		if _protected(t):
			cap = hp - 1
			spared = "¡%s resiste y sigue en pie!"
	var dealt := clampi(dmg, 0, maxi(0, cap))
	tg["hp"] = hp - dealt
	_damage_event(t, dealt, eff, crit, "%s pierde %d PS." % [tg["name"], dealt])
	if spared != "":
		_msg(spared % _name(t))
	v["took"] = int(v.get("took", 0)) + dealt
	v["took_from"] = i
	if v.has("bide"):
		v["bide"] = int(v["bide"]) + dealt
		v["bide_from"] = i
	if v.has("rage") and int(tg["hp"]) > 0 and dealt > 0:
		_boost(t, "atk", 1, t)
	return dealt


func _damage_move(i: int, t: int, id: String, mv: Dictionary, count: int) -> bool:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	var fx := int(mv["fx"])
	var eff := _eff(mv, tg)
	if eff == 0.0:
		_msg("No afecta a %s…" % _name(t))
		return false
	if fx == 9 and str(tg["status"]) != "slp":
		_fail()
		return false
	if fx == 149:      # Premonicion: golpea dos turnos despues
		for f in _future:
			if int((f as Dictionary)["target"]) == t:
				_fail()
				return false
		_future.append({"target": t, "turns": 3, "dmg": _damage(i, t, mv, float(mv["power"]), 1.0, false, 1)})
		_msg("%s prevé un ataque." % _name(i))
		return true
	var fixed := -1
	match fx:
		39:
			if int(tg["level"]) > int(u["level"]):
				_msg("No afecta a %s…" % _name(t))
				return false
			fixed = int(tg["hp"])
		41:
			fixed = maxi(1, int(tg["hp"]) / 2)
		42:
			fixed = 40
		88:
			fixed = int(u["level"])
		131:
			fixed = 20
		190:
			fixed = int(tg["hp"]) - int(u["hp"])
			if fixed <= 0:
				_fail()
				return false
		228:
			fixed = int(int((u["v"] as Dictionary)["took"]) * 1.5)
	if fixed >= 0:
		_strike(i, t, mv, fixed, 1.0, false)
		if int(tg["hp"]) <= 0:
			_faint(t)
		return true
	if fx == 187:
		for k in ["reflect", "light"]:
			(sides[int(tg["team"])] as Dictionary).erase(k)
	if fx == 224:
		(tg["v"] as Dictionary).erase("protect")

	var power := _power(i, t, mv)
	var hits := 1
	var range_hits: Array = mv["hits"]
	if not range_hits.is_empty():
		hits = int(range_hits[0])
		if int(range_hits[1]) != hits:
			hits = [2, 2, 2, 3, 3, 3, 4, 5][rng.randi_range(0, 7)]
	var total := 0
	var done := 0
	for h in hits:
		if int(tg["hp"]) <= 0:
			break
		var stage := int(mv["crit"]) + (2 if (u["v"] as Dictionary).has("focus") else 0)
		var crit := rng.randi_range(1, CRIT_ODDS[clampi(stage, 0, 4)]) == 1
		if (sides[int(tg["team"])] as Dictionary).has("lucky") or _has(tg, "shell_armor"):
			crit = false
		total += _strike(i, t, mv, _damage(i, t, mv, power, eff, crit, count), eff, crit)
		done += 1
		if crit:
			_msg("¡Golpe crítico!")
			if int(tg["hp"]) > 0 and _has(tg, "anger_point") and int(tg["stages"]["atk"]) < STAGE_MAX:
				_say_ability(t, "¡Está furioso!")
				_boost(t, "atk", STAGE_MAX - int(tg["stages"]["atk"]), t)
	if eff > 1.0:
		_msg("¡Es muy eficaz!")
	elif eff < 1.0:
		_msg("No es muy eficaz…")
	if hits > 1:
		_msg("Golpeó %d veces." % done)
	if int(tg["hp"]) <= 0:
		_faint(t)
	_secondary(i, t, id, mv, total)
	_after_hit(i, t, mv, total)
	if fx == 198 and total > 0 and int(tg["hp"]) > 0 and not (tg["v"] as Dictionary).has("subhit") and rng.randi_range(1, 100) <= 30:
		_inflict(t, "par", i, false)
	if fx == 229 and int(u["hp"]) > 0:
		var has_next: bool = not bench_alive(i).is_empty() if _player(i) else not reserve.is_empty()
		if has_next:
			(u["v"] as Dictionary)["pivot"] = "uturn"
	if total > 0 and bool(mv.get("contact", false)) and _has(tg, "poison_point") and int(u["hp"]) > 0 \
			and str(u["status"]) == "" and rng.randi_range(1, 100) <= 30:
		_say_ability(t, "¡Pincha!")
		_inflict(i, "psn", t, false)
	return true


func _after_hit(i: int, t: int, mv: Dictionary, total: int) -> void:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	if total <= 0 or (tg["v"] as Dictionary).has("subhit"):
		return
	if int(tg["hp"]) <= 0:
		if i != t and int(u["hp"]) > 0 and _has(u, "moxie"):
			_say_ability(i, "¡Se crece!")
			_boost(i, "atk", 1, i)
		if i != t and bool(mv.get("contact", false)) and _has(tg, "aftermath") and int(u["hp"]) > 0 \
				and not _on_field("damp") and not _has(u, "magic_guard"):
			_say_ability(t, "¡Estalla!")
			_hurt(i, maxi(1, int(u["max_hp"]) / 4), "%s recibe daño.")
		return
	if str(mv["category"]) == "physical" and _has(tg, "weak_armor"):
		_say_ability(t, "¡Su armadura cede!")
		_boost(t, "def", -1, t)
		_boost(t, "spe", 1, t)
	if ["bug", "ghost", "dark"].has(str(mv["type"])) and _has(tg, "rattled"):
		_say_ability(t, "¡Se asusta!")
		_boost(t, "spe", 1, t)
	if bool(mv.get("contact", false)) and _has(tg, "flame_body") and int(u["hp"]) > 0 and str(u["status"]) == "" \
			and rng.randi_range(1, 100) <= 30:
		_say_ability(t, "¡Quema!")
		_inflict(i, "brn", t, false)


func _chance(percent: int) -> bool:
	return percent <= 0 or percent >= 100 or rng.randi_range(1, 100) <= percent


func _secondary(i: int, t: int, id: String, mv: Dictionary, total: int) -> void:
	var u: Dictionary = mons[i]
	var tg: Dictionary = mons[t]
	var fx := int(mv["fx"])
	var drain := int(mv["drain"])
	if id == "struggle":
		_hurt(i, int(u["max_hp"]) / 4, "¡%s también sufre daño de retroceso!")
	elif drain > 0 and total > 0:
		_heal(i, maxi(1, total * drain / 100), "%s absorbe energía.")
	elif drain < 0 and total > 0 and not _has(u, "rock_head") and not _guarded(i):
		_hurt(i, maxi(1, total * -drain / 100), "¡%s también sufre daño de retroceso!")
	var stats: Array = mv["stat"]
	var forceful := _has(u, "sheer_force") and _has_side_effect(mv)
	if not forceful and int(mv["meta"]) == 7 and not stats.is_empty() and _chance(int(mv["stat_p"])):
		_apply_stats(i, stats, i)
	if fx == 130:      # Giro Rapido
		var v: Dictionary = u["v"]
		if v.has("trap") or v.has("seed"):
			v.erase("trap")
			v.erase("seed")
			_msg("%s se liberó." % _name(i))
		(sides[int(u["team"])] as Dictionary).erase("spikes")
		(sides[int(u["team"])] as Dictionary).erase("rocks")
	if total > 0 and str(tg["item"]) != "" and not _has(tg, "sticky_hold"):
		if fx == 106 and str(u["item"]) == "":      # Ladron / Antojo
			_msg("¡%s robó %s!" % [_name(i), ItemData.item_name(str(tg["item"]))])
			u["item"] = tg["item"]
			u["stole"] = true
			tg["item"] = ""
			tg["knocked"] = true
		elif fx == 189:                             # Desarme
			_msg("¡%s perdió su %s!" % [_name(t), ItemData.item_name(str(tg["item"]))])
			tg["item"] = ""
			tg["knocked"] = true
		elif fx == 225 and ItemData.info(str(tg["item"])).has("berry"):   # Picadura / Picoteo
			var eaten := ItemData.info(str(tg["item"]))
			_msg("¡%s se comió la baya!" % _name(i))
			_consume(tg)
			if eaten.has("heal") or eaten.has("heal_frac"):
				_heal(i, int(eaten["heal"]) if eaten.has("heal") else int(u["max_hp"]) / int(eaten["heal_frac"]), "%s recupera PS.")
			elif eaten.has("cure") and (eaten["cure"] as Array).has(str(u["status"])):
				_cure(i, "¡%s se curó!")
	if int(tg["hp"]) <= 0 or (tg["v"] as Dictionary).has("subhit"):
		return
	if str(mv["type"]) == "fire" and str(tg["status"]) == "frz":
		_cure(t, "¡%s se descongeló!")
	var dust := _has(tg, "shield_dust")
	var ail := str(mv["ail"])
	if (dust or forceful) and str(mv["category"]) != "status":
		return
	if ail != "" and _chance(int(mv["ail_p"])):
		if ail == "conf":
			_confuse(t, i, false)
		elif ail == "trap":
			var tv: Dictionary = tg["v"]
			if not tv.has("trap"):
				var turns: Array = mv["turns"]
				tv["trap"] = rng.randi_range(int(turns[0]), int(turns[1]))
				_msg("¡%s quedó atrapado!" % _name(t))
		else:
			_inflict(t, "tox" if fx == 203 else ail, i, false)
	if int(mv["flinch"]) > 0 and not (tg["v"] as Dictionary).has("moved") and rng.randi_range(1, 100) <= int(mv["flinch"]):
		(tg["v"] as Dictionary)["flinch"] = true
	if total > 0 and _held(u) == "kings_rock" and not (tg["v"] as Dictionary).has("moved") and rng.randi_range(1, 10) == 1:
		(tg["v"] as Dictionary)["flinch"] = true
	if int(mv["meta"]) == 6 and not stats.is_empty() and _chance(int(mv["stat_p"])):
		_apply_stats(t, stats, i)
	if fx == 172 and str(tg["status"]) == "par":
		_cure(t, "%s se libró de la parálisis.")
	if fx == 218 and str(tg["status"]) == "slp":
		_cure(t, "¡%s se despertó!")


## Efectos sobre el usuario una vez resueltos todos los objetivos.
func _after_use(i: int, id: String, mv: Dictionary, connected: bool, target: int) -> void:
	if int(mons[i]["hp"]) <= 0:
		return
	var v: Dictionary = mons[i]["v"]
	match int(mv["fx"]):
		81:
			if connected:
				v["recharge"] = id
		8:
			if _protected(i):
				_hurt(i, int(mons[i]["hp"]), "%s queda exhausto.")
			else:
				_faint(i)
		82:
			v["rage"] = true
		120:
			if connected:
				v["fury"] = mini(2, int(v.get("fury", 0)) + 1)
			else:
				v.erase("fury")
		28, 160:
			var uproar := int(mv["fx"]) == 160
			if not v.has("lock"):
				v["lock"] = {"move": id, "n": 3 if uproar else rng.randi_range(2, 3)}
				v["aim"] = target
				if uproar:
					v["uproar"] = true
					for j in mons.size():
						if int(mons[j]["hp"]) > 0 and str(mons[j]["status"]) == "slp":
							_cure(j, "¡El alboroto despertó a %s!")
			var lock: Dictionary = v["lock"]
			lock["n"] = int(lock["n"]) - 1
			if int(lock["n"]) <= 0:
				v.erase("lock")
				v.erase("uproar")
				if not uproar:
					_confuse(i, i, false)
		118:
			if not connected:
				v.erase("lock")
				v.erase("roll")
				return
			if not v.has("lock"):
				v["lock"] = {"move": id, "n": 5}
				v["aim"] = target
			v["roll"] = int(v.get("roll", 0)) + 1
			var chain: Dictionary = v["lock"]
			chain["n"] = int(chain["n"]) - 1
			if int(chain["n"]) <= 0:
				v.erase("lock")
				v.erase("roll")


# ---------------------------------------------------------------- final del turno

func _end_of_turn() -> void:
	if weather != "":
		weather_turns -= 1
		if weather_turns <= 0:
			_msg({"rain": "Dejó de llover.", "sand": "La tormenta de arena amainó.", "sun": "El sol volvió a la normalidad.", "hail": "Dejó de granizar."}[weather])
			weather = ""
		elif _sky() == "hail":
			for i in mons.size():
				if not (mons[i]["types"] as Array).has("ice") and not _guarded(i) and not _has(mons[i], "overcoat"):
					_hurt(i, int(mons[i]["max_hp"]) / 16, "¡El granizo golpea a %s!")
		elif _sky() == "sand":
			for i in mons.size():
				if _sand_proof(mons[i]):
					continue
				var types: Array = mons[i]["types"]
				if not (types.has("rock") or types.has("ground") or types.has("steel")):
					_hurt(i, int(mons[i]["max_hp"]) / 16, "¡La tormenta de arena zarandea a %s!")
	for f in _future.duplicate():
		f["turns"] = int(f["turns"]) - 1
		if int(f["turns"]) <= 0:
			_future.erase(f)
			_hurt(int(f["target"]), int(f["dmg"]), "¡%s recibió el ataque previsto!")
	for i in mons.size():
		_end_of_turn_mon(i)
	for team in 2:
		var side: Dictionary = sides[team]
		for k in SIDE_NAMES:
			if side.has(k):
				side[k] = int(side[k]) - 1
				if int(side[k]) <= 0:
					side.erase(k)
					_msg("Se acabó el efecto de %s." % SIDE_NAMES[k])
	if trick_room > 0:
		trick_room -= 1
		if trick_room == 0:
			_msg("Las dimensiones volvieron a la normalidad.")
	if gravity > 0:
		gravity -= 1
		if gravity == 0:
			_msg("La gravedad volvió a la normalidad.")


func _end_of_turn_mon(i: int) -> void:
	var m: Dictionary = mons[i]
	if int(m["hp"]) <= 0:
		return
	var full := int(m["max_hp"])
	var v: Dictionary = m["v"]
	if v.has("ingrain"):
		_heal(i, maxi(1, full / 16), "%s absorbe nutrientes.")
	if v.has("seed") and int(mons[int(v["seed"])]["hp"]) > 0 and not _guarded(i):
		var source := int(v["seed"])
		var sap := mini(maxi(1, full / 8), int(m["hp"]))
		_hurt(i, sap, "Las drenadoras restan PS a %s.")
		_heal(source, sap, "%s recupera PS.")
	if str(m["status"]) != "" and _has(m, "shed_skin") and rng.randi_range(1, 100) <= 30:
		_say_ability(i, "Muda la piel.")
		_cure(i, "¡%s se curó!")
	if _has(m, "rain_dish") and _sky() == "rain":
		_heal(i, maxi(1, full / 16), "[Cura Lluvia] %s recupera PS.")
	if _has(m, "solar_power") and _sky() == "sun":
		_hurt(i, full / 8, "[Poder Solar] %s pierde PS.")
	match "" if _guarded(i) else str(m["status"]):
		"psn":
			_hurt(i, full / 8, "El veneno resta PS a %s.")
		"brn":
			_hurt(i, full / 8, "%s sufre por las quemaduras.")
		"tox":
			m["count"] = mini(15, int(m["count"]) + 1)
			_hurt(i, full * int(m["count"]) / 16, "El veneno resta PS a %s.")
	if int(m["hp"]) > 0 and v.has("curse") and not _guarded(i):
		_hurt(i, full / 4, "¡%s sufre por la maldición!")
	if int(m["hp"]) > 0 and v.has("trap"):
		v["trap"] = int(v["trap"]) - 1
		if int(v["trap"]) <= 0:
			v.erase("trap")
			_msg("%s se liberó." % _name(i))
		else:
			if not _guarded(i):
				_hurt(i, full / 16, "%s sigue atrapado y pierde PS.")
	if int(m["hp"]) > 0 and v.has("perish"):
		v["perish"] = int(v["perish"]) - 1
		_msg("Canto Mortal: a %s le quedan %d." % [_name(i), int(v["perish"])])
		if int(v["perish"]) <= 0:
			v.erase("perish")
			_hurt(i, int(m["hp"]), "%s se quedó sin fuerzas.")
	if int(m["hp"]) <= 0:
		return
	if v.has("yawn"):
		v["yawn"] = int(v["yawn"]) - 1
		if int(v["yawn"]) <= 0:
			v.erase("yawn")
			_inflict(i, "slp", -1, false)
	for k in ["taunt", "rise", "embargo", "lock_on"]:
		if v.has(k):
			v[k] = int(v[k]) - 1
			if int(v[k]) <= 0:
				v.erase(k)
	if v.has("disable"):
		var d: Array = v["disable"]
		d[1] = int(d[1]) - 1
		if int(d[1]) <= 0:
			v.erase("disable")
			_msg("%s ya puede usar todos sus ataques." % _name(i))
	if _has(m, "speed_boost") and int(v.get("active", 0)) > 0 and int(m["stages"]["spe"]) < STAGE_MAX:
		_say_ability(i, "¡Acelera!")
		_boost(i, "spe", 1, i)
	if _has(m, "moody"):
		var keys := ["atk", "def", "spa", "spd", "spe", "acc", "eva"]
		var up: Array = keys.filter(func(k): return int(m["stages"][k]) < STAGE_MAX)
		var raised := ""
		if not up.is_empty():
			raised = up[rng.randi_range(0, up.size() - 1)]
			_say_ability(i, "Cambia de humor.")
			_boost(i, raised, 2, i)
		var down: Array = keys.filter(func(k): return k != raised and int(m["stages"][k]) > STAGE_MIN)
		if not down.is_empty():
			_boost(i, down[rng.randi_range(0, down.size() - 1)], -1, i)
	v["active"] = int(v.get("active", 0)) + 1


func _check_end() -> bool:
	if over:
		return true
	if pvp:
		var a: bool = alive_of_team(0).is_empty() and bench_alive(0).is_empty()
		var b: bool = alive_of_team(1).is_empty() and bench_alive(2).is_empty()
		if a or b:
			over = true
			result = "draw" if a and b else ("lose" if a else "win")    # "win": gana el bando 0
		return over
	if alive_of_team(1).is_empty() and reserve.is_empty():
		over = true
		result = "win" if not defeated().is_empty() else "flee"
	elif alive_of_team(0).is_empty() and bench_alive(0).is_empty() and bench_alive(1).is_empty():
		over = true
		result = "lose"
	if over:
		for m in mons + bench[0] + bench[1]:
			_natural_cure(m)
	return over
