class_name BattleEngine
extends RefCounted
## Motor de combate 2v2. LOGICA PURA: no toca la red ni la interfaz.
## Solo el servidor lo ejecuta. Los clientes reciben el registro de eventos y lo reproducen.
##
## Combatientes: indices 0 y 1 = equipo de jugadores (0 = anfitrion, 1 = invitado),
##               indices 2 y 3 = equipo rival.
##
## Soporta: dano fisico y especial con la formula real, STAB, tabla de 18 tipos (1 o 2 tipos),
## criticos, precision, prioridad, ataques de varios objetivos, cambios de estadistica (-6..+6).
## NO soporta todavia (los ataques que lo necesitan no se ofrecen, ver `implemented` en DexData):
## estados alterados, clima, habilidades, objetos, cambios de Pokemon.

const Data = preload("res://scripts/battle/battle_data.gd")

const STAGE_MIN := -6
const STAGE_MAX := 6

var rng := RandomNumberGenerator.new()
var mons: Array = []
var turn := 1
var over := false
var result := ""            # "win" | "lose" cuando over == true
## Combates de historia que no se pueden perder: los Pokemon de los jugadores nunca bajan de 1 PS.
var protect_players := false


func setup(seed_value: int, player_specs: Array, enemy_specs: Array, options: Dictionary = {}) -> void:
	rng.seed = seed_value
	protect_players = bool(options.get("protect_players", false))
	mons = []
	for s in player_specs:
		mons.append(_make_mon(s, 0))
	for s in enemy_specs:
		mons.append(_make_mon(s, 1))
	turn = 1
	over = false
	result = ""


func _make_mon(spec: Dictionary, team: int) -> Dictionary:
	var species := str(spec["species"])
	var sp: Dictionary = Data.SPECIES[species]
	var lvl: int = int(spec["level"])
	var st := Data.calc_stats(species, lvl)
	var moves: Array = spec.get("moves", Data.moves_at_level(species, lvl))
	var types: Array = (sp["types"] as Array).duplicate()
	return {
		"species": species,
		"name": str(sp["name"]),
		"types": types,
		"type": str(types[0]),
		"level": lvl,
		"team": team,
		"max_hp": int(st["hp"]),
		"hp": int(st["hp"]),
		"atk": int(st["atk"]),
		"def": int(st["def"]),
		"spa": int(st["spa"]),
		"spd": int(st["spd"]),
		"spe": int(st["spe"]),
		"stages": {"atk": 0, "def": 0, "spa": 0, "spd": 0, "spe": 0},
		"moves": moves.duplicate(),
	}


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


## Copia de lo que necesitan los clientes para dibujar el combate.
func public_state() -> Array:
	var out: Array = []
	for m in mons:
		out.append({
			"species": m["species"], "name": m["name"], "types": (m["types"] as Array).duplicate(),
			"type": m["type"], "level": m["level"], "team": m["team"],
			"hp": m["hp"], "max_hp": m["max_hp"],
			"moves": (m["moves"] as Array).duplicate(),
		})
	return out


## Valida una accion de un combatiente. El servidor la usa con lo que envia el cliente.
func valid_action(i: int, move_slot: int, target: int) -> bool:
	if over or i < 0 or i >= mons.size():
		return false
	if int(mons[i]["hp"]) <= 0:
		return false
	var moves: Array = mons[i]["moves"]
	if move_slot < 0 or move_slot >= moves.size():
		return false
	var mv: Dictionary = Data.MOVES[moves[move_slot]]
	if str(mv["target"]) == "foe":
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
	return float(m[key]) * stage_mult(int((m["stages"] as Dictionary)[key]))


## Dano base sin modificadores aleatorios (formula de la 4.a generacion).
func _base_damage(u: Dictionary, mv: Dictionary, t: Dictionary, crit: bool) -> float:
	var physical := str(mv["category"]) == "physical"
	var a_key := "atk" if physical else "spa"
	var d_key := "def" if physical else "spd"
	var a_stage: int = int((u["stages"] as Dictionary)[a_key])
	var d_stage: int = int((t["stages"] as Dictionary)[d_key])
	if crit:
		a_stage = maxi(0, a_stage)     # un critico ignora lo que baja el ataque propio...
		d_stage = mini(0, d_stage)     # ...y lo que sube la defensa rival
	var a: float = float(u[a_key]) * stage_mult(a_stage)
	var d: float = maxf(1.0, float(t[d_key]) * stage_mult(d_stage))
	var lvl: int = int(u["level"])
	var core: float = floor(floor(floor(2.0 * float(lvl) / 5.0 + 2.0) * float(mv["power"]) * a / d) / 50.0) + 2.0
	return core


func _stab(u: Dictionary, mv: Dictionary) -> float:
	return 1.5 if (u["types"] as Array).has(str(mv["type"])) else 1.0


func _eff(mv: Dictionary, t: Dictionary) -> float:
	return Data.effectiveness(str(mv["type"]), t["types"])


# ---------------------------------------------------------------- IA basica

func _estimate(u: Dictionary, mv: Dictionary, t: Dictionary) -> float:
	if str(mv["category"]) == "status":
		# Un ataque de estado solo vale algo (poco) si la estadistica todavia puede moverse; asi la IA
		# prefiere atacar, pero de vez en cuando (el 20 % al azar) usa Gruñido, Refugio, etc.
		var changes: Array = mv["stat"]
		if changes.is_empty():
			return 0.0
		var e: Array = changes[0]
		var cur := int((t["stages"] as Dictionary)[str(e[0])])
		if (int(e[1]) < 0 and cur <= STAGE_MIN) or (int(e[1]) > 0 and cur >= STAGE_MAX):
			return 0.0
		return 1.0
	var acc: float = 100.0 if int(mv["acc"]) == 0 else float(mv["acc"])
	return _base_damage(u, mv, t, false) * _eff(mv, t) * _stab(u, mv) * acc / 100.0


## Elige la accion de un combatiente: casi siempre la de mayor dano esperado, a veces al azar.
## Los rivales la usan siempre; para los jugadores es la eleccion automatica al agotarse el tiempo.
func ai_action(i: int) -> Dictionary:
	var u: Dictionary = mons[i]
	var team: int = int(u["team"])
	var foes: Array = alive_of_team(1 - team)
	var moves: Array = u["moves"]
	var first_foe := -1
	if not foes.is_empty():
		first_foe = int(foes[0])

	if rng.randi_range(1, 100) <= 20 and not moves.is_empty():
		var rs := rng.randi_range(0, moves.size() - 1)
		var rmv: Dictionary = Data.MOVES[moves[rs]]
		var rt := -1
		if str(rmv["target"]) == "foe" and not foes.is_empty():
			rt = int(foes[rng.randi_range(0, foes.size() - 1)])
		return {"slot": rs, "target": rt}

	var best_score := -1.0
	var best := {"slot": 0, "target": first_foe}
	for slot in moves.size():
		var mv: Dictionary = Data.MOVES[moves[slot]]
		var kind: String = str(mv["target"])
		if kind == "foe":
			for f in foes:
				var s: float = _estimate(u, mv, mons[f])
				if s > best_score:
					best_score = s
					best = {"slot": slot, "target": int(f)}
		elif kind == "self":
			var own: float = _estimate(u, mv, u)
			if own > best_score:
				best_score = own
				best = {"slot": slot, "target": -1}
		else:
			var total := 0.0
			for f in foes:
				total += _estimate(u, mv, mons[f]) * 0.75
			if kind == "all_others":
				for a in alive_of_team(team):
					if int(a) != i:
						total -= _estimate(u, mv, mons[a]) * 0.75
			if total > best_score:
				best_score = total
				best = {"slot": slot, "target": -1}
	return best


# ---------------------------------------------------------------- resolucion de un turno

## actions: {indice_combatiente: {"slot": int, "target": int}}
## Devuelve el registro de eventos del turno. Cada evento es un Dictionary con clave "t".
func resolve_turn(actions: Dictionary) -> Array:
	var events: Array = []
	if over:
		return events

	var order: Array = []
	for i in mons.size():
		if int(mons[i]["hp"]) <= 0:
			continue
		var act: Dictionary = {}
		if int(mons[i]["team"]) == 0 and actions.has(i):
			var a: Dictionary = actions[i]
			if valid_action(i, int(a["slot"]), int(a["target"])):
				act = a
		if act.is_empty():
			act = ai_action(i)
		var moves: Array = mons[i]["moves"]
		var mv: Dictionary = Data.MOVES[moves[int(act["slot"])]]
		order.append({
			"i": i, "slot": int(act["slot"]), "target": int(act["target"]),
			"prio": int(mv["prio"]), "spe": int(floor(_eff_stat(mons[i], "spe"))), "tie": rng.randi(),
		})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["prio"] != b["prio"]:
			return a["prio"] > b["prio"]
		if a["spe"] != b["spe"]:
			return a["spe"] > b["spe"]
		return a["tie"] > b["tie"])

	for entry in order:
		var i: int = entry["i"]
		if int(mons[i]["hp"]) <= 0:
			continue
		_execute(i, int(entry["slot"]), int(entry["target"]), events)
		if _check_end():
			events.append({"t": "end", "result": result})
			break

	turn += 1
	return events


func _targets_for(i: int, kind: String, target: int) -> Array:
	var team: int = int(mons[i]["team"])
	var out: Array = []
	match kind:
		"foe":
			if target >= 0 and target < mons.size() and int(mons[target]["team"]) != team and int(mons[target]["hp"]) > 0:
				out.append(target)
			else:
				var foes := alive_of_team(1 - team)
				if not foes.is_empty():
					out.append(int(foes[0]))
		"all_foes":
			out = alive_of_team(1 - team)
		"all_others":
			for j in mons.size():
				if j != i and int(mons[j]["hp"]) > 0:
					out.append(j)
		"self":
			out.append(i)
	return out


func _execute(i: int, slot: int, target: int, events: Array) -> void:
	var u: Dictionary = mons[i]
	var moves: Array = u["moves"]
	var move_id: String = str(moves[slot])
	var mv: Dictionary = Data.MOVES[move_id]
	var targets := _targets_for(i, str(mv["target"]), target)
	events.append({"t": "move", "user": i, "move": move_id,
		"text": "%s usa %s." % [u["name"], mv["name"]]})
	if targets.is_empty():
		events.append({"t": "msg", "text": "Pero no hay objetivo."})
		return

	var status_move := str(mv["category"]) == "status"
	var spread: float = 0.75 if (targets.size() > 1 and not status_move) else 1.0
	for t in targets:
		var tg: Dictionary = mons[t]
		var acc := int(mv["acc"])
		if acc > 0 and acc < 100 and t != i and rng.randi_range(1, 100) > acc:
			events.append({"t": "miss", "target": t, "text": "El ataque de %s falla." % u["name"]})
			continue
		if status_move:
			_apply_stat_changes(i, t, mv, events)
			continue
		var is_crit := rng.randi_range(1, 16) == 1
		var base: float = _base_damage(u, mv, tg, is_crit)
		var eff: float = _eff(mv, tg)
		var crit: float = 1.5 if is_crit else 1.0
		var roll: float = float(rng.randi_range(85, 100)) / 100.0
		var dmg: int = int(floor(base * _stab(u, mv) * eff * spread * crit * roll))
		if eff > 0.0:
			dmg = maxi(1, dmg)
		dmg = mini(dmg, int(tg["hp"]))
		var saved := false
		if protect_players and int(tg["team"]) == 0 and dmg >= int(tg["hp"]):
			dmg = maxi(0, int(tg["hp"]) - 1)    # proteccion de historia: nunca baja de 1 PS
			saved = true
		tg["hp"] = int(tg["hp"]) - dmg
		events.append({"t": "damage", "target": t, "amount": dmg, "hp": int(tg["hp"]),
			"eff": eff, "crit": is_crit,
			"text": "%s pierde %d PS." % [tg["name"], dmg]})
		if eff == 0.0:
			events.append({"t": "msg", "text": "No afecta a %s…" % tg["name"]})
		elif eff > 1.0:
			events.append({"t": "msg", "text": "¡Es muy eficaz!"})
		elif eff < 1.0:
			events.append({"t": "msg", "text": "No es muy eficaz…"})
		if is_crit:
			events.append({"t": "msg", "text": "¡Golpe crítico!"})
		if saved:
			events.append({"t": "msg", "text": "¡%s resiste y sigue en pie!" % tg["name"]})
		if int(tg["hp"]) <= 0:
			events.append({"t": "faint", "target": t, "text": "%s se debilita." % tg["name"]})


## Aplica los cambios de estadistica de un ataque de estado al objetivo `t`.
func _apply_stat_changes(user: int, t: int, mv: Dictionary, events: Array) -> void:
	var tg: Dictionary = mons[t]
	for entry in (mv["stat"] as Array):
		var e: Array = entry
		var key := str(e[0])
		var change := int(e[1])
		var stages: Dictionary = tg["stages"]
		var old := int(stages[key])
		var now := clampi(old + change, STAGE_MIN, STAGE_MAX)
		var sname: String = str(Data.STAT_LABELS.get(key, key))
		if now == old:
			var limit := "subir" if change > 0 else "bajar"
			events.append({"t": "msg", "text": "%s de %s no puede %s más." % [sname, tg["name"], limit]})
			continue
		stages[key] = now
		var word := "subió" if change > 0 else "bajó"
		if absi(change) >= 2:
			word += " mucho"
		events.append({"t": "stat", "target": t, "stat": key, "change": change, "stage": now,
			"text": "%s de %s %s." % [sname, tg["name"], word]})


func _check_end() -> bool:
	if alive_of_team(1).is_empty():
		over = true
		result = "win"
	elif alive_of_team(0).is_empty():
		over = true
		result = "lose"
	return over
