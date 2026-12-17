extends SceneTree
## Pruebas del motor de combate (logica pura, sin red ni interfaz).
## Ejecutar:  godot --headless --path . -s tests/test_battle.gd
## Termina con codigo 0 si todo pasa y 1 si algo falla.

const EngineScript = preload("res://scripts/battle/battle_engine.gd")
const Data = preload("res://scripts/battle/battle_data.gd")

var _fails := 0
var _checks := 0


func _init() -> void:
	_test_effectiveness()
	_test_stats()
	_test_determinism()
	_test_priority()
	_test_spread_move()
	_test_ally_damage()
	_test_validation()
	_test_full_battles()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _new_engine(seed_value: int, players: Array, enemies: Array) -> Object:
	var e = EngineScript.new()
	e.setup(seed_value, players, enemies)
	return e


func _spec(species: String, level: int) -> Dictionary:
	return {"species": species, "level": level}


func _test_effectiveness() -> void:
	_check(Data.effectiveness("llama", "brote") == 2.0, "llama > brote")
	_check(Data.effectiveness("llama", "marea") == 0.5, "llama < marea")
	_check(Data.effectiveness("comun", "llama") == 1.0, "comun neutro")


func _test_stats() -> void:
	var e = _new_engine(1, [_spec("brasin", 12), _spec("gotan", 12)], [_spec("folin", 12), _spec("roncho", 12)])
	# PS = floor(2*44*12/100) + 12 + 10 = 10 + 22 = 32
	_check(e.mons[0]["max_hp"] == 32, "PS de Brasin nivel 12 = 32 (real %d)" % e.mons[0]["max_hp"])
	_check(e.mons[0]["hp"] == e.mons[0]["max_hp"], "empieza con PS completos")
	_check(e.public_state().size() == 4, "public_state tiene 4 combatientes")


func _run_turn(seed_value: int, players: Array, enemies: Array, actions: Dictionary) -> Array:
	var e = _new_engine(seed_value, players, enemies)
	return e.resolve_turn(actions)


func _test_determinism() -> void:
	var players := [_spec("brasin", 12), _spec("gotan", 12)]
	var enemies := [_spec("folin", 11), _spec("roncho", 12)]
	var actions := {0: {"slot": 0, "target": 2}, 1: {"slot": 0, "target": 3}}
	var a := _run_turn(777, players, enemies, actions)
	var b := _run_turn(777, players, enemies, actions)
	_check(str(a) == str(b), "misma semilla y mismas acciones = mismos eventos")
	var c := _run_turn(778, players, enemies, actions)
	_check(not a.is_empty() and not c.is_empty(), "el turno produce eventos")


## Devuelve los objetivos danados por el primer movimiento de `user` (con id `move_id`).
func _targets_hit(events: Array, user: int, move_id: String) -> Array:
	var out: Array = []
	var inside := false
	for ev in events:
		if ev["t"] == "move":
			inside = int(ev["user"]) == user and str(ev["move"]) == move_id
			continue
		if inside and ev["t"] == "damage":
			out.append(int(ev["target"]))
	return out


func _test_priority() -> void:
	# Roncho es lento (vel. base 35) pero "Embestida veloz" tiene prioridad +1.
	var players := [_spec("roncho", 12), _spec("gotan", 12)]
	var enemies := [_spec("brasin", 12), _spec("brasin", 12)]
	var actions := {0: {"slot": 3, "target": 2}, 1: {"slot": 3, "target": 2}}  # roncho: rapido ; gotan: gran golpe
	for seed_value in [1, 2, 3, 4, 5]:
		var events := _run_turn(seed_value, players, enemies, actions)
		var ok := true
		var seen_rapido := false
		for ev in events:
			if ev["t"] != "move":
				continue
			if int(ev["user"]) == 0 and str(ev["move"]) == "rapido":
				seen_rapido = true
			elif str(ev["move"]) != "rapido" and not seen_rapido:
				ok = false     # un movimiento sin prioridad actuo antes que la embestida
		_check(ok and seen_rapido, "prioridad +1 actua primero (semilla %d)" % seed_value)


func _test_spread_move() -> void:
	var players := [_spec("brasin", 12), _spec("gotan", 12)]
	var enemies := [_spec("roncho", 12), _spec("roncho", 12)]
	var actions := {0: {"slot": 2, "target": 2}, 1: {"slot": 1, "target": -1}}  # gotan: oleada (todos los rivales)
	var events := _run_turn(5, players, enemies, actions)
	var hit := _targets_hit(events, 1, "oleada")
	_check(hit.has(2) and hit.has(3), "Oleada golpea a los dos rivales (real %s)" % str(hit))
	_check(not hit.has(0) and not hit.has(1), "Oleada no golpea a los aliados")


func _test_ally_damage() -> void:
	var players := [_spec("brasin", 12), _spec("gotan", 12)]
	var enemies := [_spec("roncho", 12), _spec("roncho", 12)]
	var actions := {0: {"slot": 3, "target": -1}, 1: {"slot": 0, "target": 2}}  # brasin: temblor (todos menos el usuario)
	var events := _run_turn(9, players, enemies, actions)
	var hit := _targets_hit(events, 0, "temblor")
	_check(hit.has(1), "Temblor danha al aliado (real %s)" % str(hit))
	_check(hit.has(2) and hit.has(3), "Temblor tambien golpea a los rivales")
	_check(not hit.has(0), "Temblor no danha al usuario")


func _test_validation() -> void:
	var e = _new_engine(3, [_spec("brasin", 12), _spec("gotan", 12)], [_spec("folin", 12), _spec("roncho", 12)])
	_check(e.valid_action(0, 0, 2), "accion valida: ascua sobre rival")
	_check(not e.valid_action(0, 0, 1), "no se puede atacar al aliado con un movimiento de un objetivo")
	_check(not e.valid_action(0, 9, 2), "ranura de movimiento fuera de rango")
	_check(not e.valid_action(0, -1, 2), "ranura negativa")
	_check(not e.valid_action(0, 0, 99), "objetivo inexistente")
	_check(e.valid_action(0, 3, -1), "movimiento de area no necesita objetivo")
	e.mons[2]["hp"] = 0
	_check(not e.valid_action(0, 0, 2), "no se puede atacar a un rival debilitado")
	_check(e.valid_action(0, 0, 3), "se puede atacar al otro rival")
	# una accion invalida enviada al turno no rompe nada: el motor elige por ese jugador
	var events: Array = e.resolve_turn({0: {"slot": 99, "target": 1}, 1: {"slot": 0, "target": 3}})
	_check(not events.is_empty(), "turno con accion invalida se resuelve igualmente")


func _test_full_battles() -> void:
	var finished := 0
	for seed_value in range(1, 41):
		var e = _new_engine(seed_value, [_spec("brasin", 12), _spec("gotan", 12)],
			[_spec("folin", 11), _spec("roncho", 12)])
		var turns := 0
		while not e.over and turns < 80:
			var actions := {}
			for i in [0, 1]:
				if e.hp_of(i) > 0:
					actions[i] = e.ai_action(i)
			e.resolve_turn(actions)
			turns += 1
			for m in e.mons:
				if m["hp"] < 0 or m["hp"] > m["max_hp"]:
					_check(false, "PS fuera de rango en la semilla %d" % seed_value)
		if e.over:
			finished += 1
			_check(e.result == "win" or e.result == "lose", "resultado valido (semilla %d)" % seed_value)
	_check(finished == 40, "los 40 combates simulados terminan (terminaron %d)" % finished)
