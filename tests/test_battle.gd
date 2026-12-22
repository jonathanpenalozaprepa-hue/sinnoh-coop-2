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
	_test_moves_at_level()
	_test_determinism()
	_test_priority()
	_test_stat_changes()
	_test_categories()
	_test_story_protection()
	_test_validation()
	_test_full_battles()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _new_engine(seed_value: int, players: Array, enemies: Array, options: Dictionary = {}) -> Object:
	var e = EngineScript.new()
	e.setup(seed_value, players, enemies, options)
	return e


func _spec(species: String, level: int, moves: Array = []) -> Dictionary:
	var s := {"species": species, "level": level}
	if not moves.is_empty():
		s["moves"] = moves
	return s


func _test_effectiveness() -> void:
	_check(Data.effectiveness("fire", ["grass"]) == 2.0, "fuego > planta")
	_check(Data.effectiveness("fire", ["water"]) == 0.5, "fuego < agua")
	_check(Data.effectiveness("water", ["fire"]) == 2.0, "agua > fuego")
	_check(Data.effectiveness("grass", ["water"]) == 2.0, "planta > agua")
	_check(Data.effectiveness("normal", ["fire"]) == 1.0, "normal neutro")
	_check(Data.effectiveness("normal", ["ghost"]) == 0.0, "normal no afecta a fantasma")
	_check(Data.effectiveness("ground", ["normal", "flying"]) == 0.0, "tierra no afecta a un volador (Starly)")
	_check(Data.effectiveness("water", ["fire", "rock"]) == 4.0, "dos tipos se multiplican (agua x4 contra fuego/roca)")
	_check(Data.effectiveness("rock", ["normal", "flying"]) == 2.0, "roca x2 contra normal/volador")
	_check(Data.effectiveness("fairy", ["dragon"]) == 2.0, "hada > dragon")
	_check(Data.effectiveness("dragon", ["fairy"]) == 0.0, "dragon no afecta a hada")
	_check(Data.effectiveness("steel", ["fairy"]) == 2.0, "acero > hada")


func _test_stats() -> void:
	# Chimchar Nv. 5, IV 15, EV 0: PS = floor((2*44+15)*5/100) + 5 + 10 = 5 + 15 = 20; Atq = floor((2*58+15)*5/100) + 5 = 6 + 5 = 11
	var st := Data.calc_stats("chimchar", 5)
	_check(int(st["hp"]) == 20, "PS de Chimchar Nv.5 = 20 (real %d)" % int(st["hp"]))
	_check(int(st["atk"]) == 11, "Ataque de Chimchar Nv.5 = 11 (real %d)" % int(st["atk"]))
	# Starly Nv. 2: PS = floor((2*40+15)*2/100) + 2 + 10 = 1 + 12 = 13
	_check(int(Data.calc_stats("starly", 2)["hp"]) == 13, "PS de Starly Nv.2 = 13")
	var e = _new_engine(1, [_spec("turtwig", 5), _spec("piplup", 5)], [_spec("starly", 2), _spec("starly", 2)])
	_check(e.mons[0]["hp"] == e.mons[0]["max_hp"], "empieza con PS completos")
	_check(e.mons[0]["max_hp"] == int(Data.calc_stats("turtwig", 5)["hp"]), "el motor usa las mismas estadisticas que BattleData")
	_check(e.public_state().size() == 4, "public_state tiene 4 combatientes")
	var ps: Dictionary = e.public_state()[2]
	_check((ps["types"] as Array) == ["normal", "flying"] and str(ps["type"]) == "normal", "public_state lleva los tipos de Starly")
	_check(str(ps["name"]) == "Starly" and int(ps["level"]) == 2, "public_state lleva nombre y nivel")


func _test_moves_at_level() -> void:
	_check(Data.moves_at_level("chimchar", 5) == ["scratch", "leer"], "Chimchar Nv.5: Arañazo y Malicioso (real %s)" % str(Data.moves_at_level("chimchar", 5)))
	_check(Data.moves_at_level("bulbasaur", 5) == ["tackle", "growl"], "Bulbasaur Nv.5: Placaje y Gruñido")
	_check(Data.moves_at_level("squirtle", 5) == ["tackle", "tail_whip"], "Squirtle Nv.5: Placaje y Agitacola")
	_check(Data.moves_at_level("turtwig", 5) == ["tackle", "withdraw"], "Turtwig Nv.5: Placaje y Refugio")
	_check(Data.moves_at_level("piplup", 5) == ["pound", "growl"], "Piplup Nv.5: Destructor y Gruñido")
	_check(Data.moves_at_level("starly", 2) == ["tackle", "growl"], "Starly Nv.2: Placaje y Gruñido")
	_check(Data.moves_at_level("starly", 6) == ["tackle", "growl", "quick_attack"], "Starly Nv.6 aprende Ataque Rápido")
	_check(Data.moves_at_level("nope", 5) == ["tackle"], "especie desconocida: solo Placaje")
	for sid in Data.species_ids():
		for lvl in [1, 5, 10]:
			var mv: Array = Data.moves_at_level(sid, lvl)
			_check(not mv.is_empty() and mv.size() <= 4, "%s Nv.%d tiene de 1 a 4 ataques" % [sid, lvl])
			for m in mv:
				_check(Data.MOVES.has(m) and bool(Data.MOVES[m]["implemented"]), "%s: %s existe y esta soportado" % [sid, m])


func _run_turn(seed_value: int, players: Array, enemies: Array, actions: Dictionary) -> Array:
	var e = _new_engine(seed_value, players, enemies)
	return e.resolve_turn(actions)


func _test_determinism() -> void:
	var players := [_spec("turtwig", 5), _spec("piplup", 5)]
	var enemies := [_spec("starly", 3), _spec("bidoof", 3)]
	var actions := {0: {"slot": 0, "target": 2}, 1: {"slot": 0, "target": 3}}
	var a := _run_turn(777, players, enemies, actions)
	var b := _run_turn(777, players, enemies, actions)
	_check(str(a) == str(b), "misma semilla y mismas acciones = mismos eventos")
	var c := _run_turn(778, players, enemies, actions)
	_check(not a.is_empty() and not c.is_empty(), "el turno produce eventos")


func _test_priority() -> void:
	# Bidoof (vel. base 31) usa Ataque Rápido (+1) contra Starlies mas rapidos (vel. base 60): actua primero.
	var players := [_spec("bidoof", 8, ["quick_attack", "tackle"]), _spec("chimchar", 8)]
	var enemies := [_spec("starly", 8, ["tackle"]), _spec("starly", 8, ["tackle"])]
	var actions := {0: {"slot": 0, "target": 2}, 1: {"slot": 0, "target": 3}}
	for seed_value in [1, 2, 3, 4, 5]:
		var events := _run_turn(seed_value, players, enemies, actions)
		var first_move := {}
		for ev in events:
			if ev["t"] == "move":
				first_move = ev
				break
		_check(int(first_move.get("user", -1)) == 0 and str(first_move.get("move", "")) == "quick_attack",
			"Ataque Rápido (prioridad +1) actua primero (semilla %d)" % seed_value)


func _test_stat_changes() -> void:
	var e = _new_engine(4, [_spec("bulbasaur", 5), _spec("turtwig", 5)], [_spec("starly", 3, ["tackle"]), _spec("bidoof", 3, ["tackle"])])
	# Bulbasaur: Gruñido (ranura 1) baja el Ataque de los dos rivales
	var events: Array = e.resolve_turn({0: {"slot": 1, "target": -1}, 1: {"slot": 1, "target": -1}})
	var hit_atk := []
	for ev in events:
		if ev["t"] == "stat" and str(ev["stat"]) == "atk":
			hit_atk.append(int(ev["target"]))
	_check(hit_atk.has(2) and hit_atk.has(3), "Gruñido baja el Ataque de los dos rivales (real %s)" % str(hit_atk))
	_check(not hit_atk.has(0) and not hit_atk.has(1), "Gruñido no toca a los aliados")
	_check(int(e.mons[2]["stages"]["atk"]) <= -1, "el rival tiene el Ataque a -1 o menos (%d)" % int(e.mons[2]["stages"]["atk"]))
	# Refugio (Turtwig, ranura 1) sube la Defensa propia
	var d0 := int(e.mons[1]["stages"]["def"])
	e.resolve_turn({1: {"slot": 1, "target": -1}})
	_check(int(e.mons[1]["stages"]["def"]) >= d0 + 1, "Refugio sube la Defensa del usuario")
	_check(int(e.mons[0]["stages"]["def"]) == 0, "Refugio no sube la Defensa del aliado")
	# el limite es -6 y avisa
	var f = _new_engine(5, [_spec("bulbasaur", 5), _spec("bulbasaur", 5)], [_spec("starly", 3, ["tackle"]), _spec("starly", 3, ["tackle"])])
	var saw_limit := false
	for i in 8:
		var evs: Array = f.resolve_turn({0: {"slot": 1, "target": -1}, 1: {"slot": 1, "target": -1}})
		for ev in evs:
			if ev["t"] == "msg" and str(ev["text"]).contains("no puede bajar más"):
				saw_limit = true
		if f.over:
			break
	_check(int(f.mons[2]["stages"]["atk"]) >= -6, "el Ataque nunca baja de -6 (%d)" % int(f.mons[2]["stages"]["atk"]))
	_check(saw_limit, "avisa cuando ya no puede bajar mas")
	# multiplicadores de etapa
	_check(EngineScript.stage_mult(0) == 1.0 and EngineScript.stage_mult(2) == 2.0 and EngineScript.stage_mult(6) == 4.0, "etapas positivas")
	_check(absf(EngineScript.stage_mult(-1) - 2.0 / 3.0) < 0.0001 and absf(EngineScript.stage_mult(-6) - 0.25) < 0.0001, "etapas negativas")


func _test_categories() -> void:
	var e = _new_engine(6, [_spec("chimchar", 10), _spec("piplup", 10)], [_spec("bidoof", 10), _spec("bidoof", 10)])
	var u: Dictionary = e.mons[0]
	var t: Dictionary = e.mons[2]
	var tackle: Dictionary = Data.MOVES["tackle"]
	var gun: Dictionary = Data.MOVES["water_gun"]
	var base_phys: float = e._base_damage(u, tackle, t, false)
	var base_spec: float = e._base_damage(u, gun, t, false)
	# el fisico depende de Defensa y el especial de Defensa Esp.
	t["stages"]["def"] = 2
	_check(e._base_damage(u, tackle, t, false) < base_phys, "subir la Defensa reduce el dano fisico")
	_check(e._base_damage(u, gun, t, false) == base_spec, "subir la Defensa no cambia el dano especial")
	t["stages"]["def"] = 0
	t["stages"]["spd"] = 2
	_check(e._base_damage(u, gun, t, false) < base_spec, "subir la Defensa Esp. reduce el dano especial")
	# un critico ignora la defensa subida del rival
	t["stages"]["spd"] = 0
	t["stages"]["def"] = 3
	_check(e._base_damage(u, tackle, t, true) == base_phys, "un critico ignora la Defensa subida")
	# STAB: Piplup (agua) con Pistola Agua pega mas que un ataque sin STAB equivalente
	var wg_user: Dictionary = e.mons[1]
	_check(e._stab(wg_user, gun) == 1.5 and e._stab(wg_user, tackle) == 1.0, "STAB solo con ataques de su tipo")
	# eficacia: Pistola Agua contra un Pokemon de fuego pega el doble
	_check(e._eff(gun, {"types": ["fire"]}) == 2.0 and e._eff(gun, {"types": ["grass"]}) == 0.5, "eficacia segun el tipo del rival")


func _test_story_protection() -> void:
	# Starlies de nivel 60 contra iniciales de nivel 5: sin proteccion los iniciales caen; con ella nunca bajan de 1 PS.
	var players := [_spec("turtwig", 5), _spec("piplup", 5)]
	var enemies := [_spec("starly", 60), _spec("starly", 60)]
	var plain = _new_engine(10, players, enemies)
	var protected = _new_engine(10, players, enemies, {"protect_players": true})
	for i in 12:
		if not plain.over:
			plain.resolve_turn({})
		if not protected.over:
			protected.resolve_turn({})
	_check(plain.over and plain.result == "lose", "sin proteccion se pierde")
	_check(not protected.over, "con proteccion el combate no se pierde")
	_check(protected.hp_of(0) >= 1 and protected.hp_of(1) >= 1, "con proteccion los PS de los jugadores nunca bajan de 1 (%d, %d)" % [protected.hp_of(0), protected.hp_of(1)])
	# la proteccion no afecta a los rivales: pueden debilitarse
	var win = _new_engine(11, [_spec("turtwig", 30), _spec("piplup", 30)], [_spec("starly", 2), _spec("starly", 2)], {"protect_players": true})
	var turns := 0
	while not win.over and turns < 20:
		win.resolve_turn({0: {"slot": 0, "target": 2}, 1: {"slot": 0, "target": 3}})
		turns += 1
	_check(win.over and win.result == "win", "con proteccion los jugadores pueden ganar")


func _test_validation() -> void:
	var e = _new_engine(3, [_spec("chimchar", 5), _spec("piplup", 5)], [_spec("starly", 2), _spec("starly", 2)])
	_check(e.valid_action(0, 0, 2), "accion valida: Arañazo sobre rival")
	_check(not e.valid_action(0, 0, 1), "no se puede atacar al aliado con un movimiento de un objetivo")
	_check(not e.valid_action(0, 9, 2), "ranura de movimiento fuera de rango")
	_check(not e.valid_action(0, -1, 2), "ranura negativa")
	_check(not e.valid_action(0, 0, 99), "objetivo inexistente")
	_check(e.valid_action(0, 1, -1), "movimiento de area (Malicioso) no necesita objetivo")
	e.mons[2]["hp"] = 0
	_check(not e.valid_action(0, 0, 2), "no se puede atacar a un rival debilitado")
	_check(e.valid_action(0, 0, 3), "se puede atacar al otro rival")
	# una accion invalida enviada al turno no rompe nada: el motor elige por ese jugador
	var events: Array = e.resolve_turn({0: {"slot": 99, "target": 1}, 1: {"slot": 0, "target": 3}})
	_check(not events.is_empty(), "turno con accion invalida se resuelve igualmente")


func _test_full_battles() -> void:
	var finished := 0
	var species := ["bulbasaur", "charmander", "squirtle", "chikorita", "cyndaquil", "totodile",
		"treecko", "torchic", "mudkip", "turtwig", "chimchar", "piplup"]
	for seed_value in range(1, 61):
		var a: String = species[seed_value % species.size()]
		var b: String = species[(seed_value * 5 + 3) % species.size()]
		var e = _new_engine(seed_value, [_spec(a, 5), _spec(b, 5)], [_spec("starly", 2), _spec("starly", 3)],
			{"protect_players": seed_value % 2 == 0})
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
			if seed_value % 2 == 0:
				_check(e.result == "win", "con proteccion siempre se gana contra Starlies Nv.2-3 (semilla %d)" % seed_value)
	_check(finished == 60, "los 60 combates simulados terminan (terminaron %d)" % finished)
