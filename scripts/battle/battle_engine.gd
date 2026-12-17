class_name BattleEngine
extends RefCounted
## Motor de combate 2v2. LOGICA PURA: no toca la red ni la interfaz.
## Solo el servidor lo ejecuta. Los clientes reciben el registro de eventos y lo reproducen.
##
## Combatientes: indices 0 y 1 = equipo de jugadores (0 = anfitrion, 1 = invitado),
##               indices 2 y 3 = equipo rival.

const Data = preload("res://scripts/battle/battle_data.gd")

var rng := RandomNumberGenerator.new()
var mons: Array = []
var turn := 1
var over := false
var result := ""            # "win" | "lose" cuando over == true


func setup(seed_value: int, player_specs: Array, enemy_specs: Array) -> void:
	rng.seed = seed_value
	mons = []
	for s in player_specs:
		mons.append(_make_mon(s, 0))
	for s in enemy_specs:
		mons.append(_make_mon(s, 1))
	turn = 1
	over = false
	result = ""


func _make_mon(spec: Dictionary, team: int) -> Dictionary:
	var sp: Dictionary = Data.SPECIES[spec["species"]]
	var lvl: int = int(spec["level"])
	var max_hp: int = int(floor(2.0 * float(sp["hp"]) * lvl / 100.0)) + lvl + 10
	return {
		"species": str(spec["species"]),
		"name": str(sp["name"]),
		"type": str(sp["type"]),
		"level": lvl,
		"team": team,
		"max_hp": max_hp,
		"hp": max_hp,
		"atk": int(floor(2.0 * float(sp["atk"]) * lvl / 100.0)) + 5,
		"def": int(floor(2.0 * float(sp["def"]) * lvl / 100.0)) + 5,
		"spe": int(floor(2.0 * float(sp["spe"]) * lvl / 100.0)) + 5,
		"moves": (sp["moves"] as Array).duplicate(),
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
			"species": m["species"], "name": m["name"], "type": m["type"],
			"level": m["level"], "team": m["team"],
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


# ---------------------------------------------------------------- IA basica

func _estimate(u: Dictionary, mv: Dictionary, t: Dictionary) -> float:
	var eff: float = Data.effectiveness(str(mv["type"]), str(t["type"]))
	var stab: float = 1.5 if str(mv["type"]) == str(u["type"]) else 1.0
	return float(mv["power"]) * float(u["atk"]) / float(maxi(1, int(t["def"]))) * eff * stab * float(mv["acc"]) / 100.0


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
			"prio": int(mv["prio"]), "spe": int(mons[i]["spe"]), "tie": rng.randi(),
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

	var spread: float = 0.75 if targets.size() > 1 else 1.0
	for t in targets:
		var tg: Dictionary = mons[t]
		if int(mv["acc"]) < 100 and rng.randi_range(1, 100) > int(mv["acc"]):
			events.append({"t": "miss", "target": t, "text": "El ataque de %s falla." % u["name"]})
			continue
		var lvl: int = int(u["level"])
		var base: float = (2.0 * lvl / 5.0 + 2.0) * float(mv["power"]) * float(u["atk"]) / float(maxi(1, int(tg["def"]))) / 50.0 + 2.0
		var eff: float = Data.effectiveness(str(mv["type"]), str(tg["type"]))
		var stab: float = 1.5 if str(mv["type"]) == str(u["type"]) else 1.0
		var is_crit := rng.randi_range(1, 16) == 1
		var crit: float = 1.5 if is_crit else 1.0
		var roll: float = rng.randi_range(85, 100) / 100.0
		var dmg: int = int(floor(base * stab * eff * spread * crit * roll))
		if eff > 0.0:
			dmg = maxi(1, dmg)
		dmg = mini(dmg, int(tg["hp"]))
		tg["hp"] = int(tg["hp"]) - dmg
		events.append({"t": "damage", "target": t, "amount": dmg, "hp": int(tg["hp"]),
			"eff": eff, "crit": is_crit,
			"text": "%s pierde %d PS." % [tg["name"], dmg]})
		if eff > 1.0:
			events.append({"t": "msg", "text": "¡Es muy eficaz!"})
		elif eff < 1.0:
			events.append({"t": "msg", "text": "No es muy eficaz…"})
		if is_crit:
			events.append({"t": "msg", "text": "¡Golpe critico!"})
		if int(tg["hp"]) <= 0:
			events.append({"t": "faint", "target": t, "text": "%s se debilita." % tg["name"]})


func _check_end() -> bool:
	if alive_of_team(1).is_empty():
		over = true
		result = "win"
	elif alive_of_team(0).is_empty():
		over = true
		result = "lose"
	return over
