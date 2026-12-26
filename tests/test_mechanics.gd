extends SceneTree
# Cambios, relevos, huida, combates individuales y 2 contra 1.
const E = preload("res://scripts/battle/battle_engine.gd")
var checks := 0
var fails := 0


func c(ok: bool, m: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FALLO: ", m)


func p(species: String, level: int = 20, moves: Array = []) -> Dictionary:
	var d := {"species": species, "level": level}
	if not moves.is_empty():
		d["moves"] = moves
	return d


func make(a: Variant, b: Variant, foes: Array, opts: Dictionary = {}, s: int = 1) -> RefCounted:
	var e = E.new()
	e.setup(s, [a, b], foes, opts)
	return e


func use(slot: int, target: int = -1) -> Dictionary:
	return {"slot": slot, "target": target}


func _init() -> void:
	# individual
	var e = make({}, [p("turtwig", 20, ["tackle"])], [p("starly", 3)], {"enemy_active": 1, "wild": true})
	c(e.is_absent(0) and e.is_absent(3) and not e.is_absent(1) and not e.is_absent(2), "individual: un puesto por lado")
	c(not e.needs_choice(0) and e.needs_choice(1), "solo elige quien combate")
	for t in 20:
		if e.over:
			break
		e.resolve_turn({1: use(0, 2)})
	c(e.over, "el combate individual termina")

	# cambio voluntario
	e = make([p("turtwig", 30), p("piplup", 30)], {}, [p("starly", 3, ["growl"])], {"enemy_active": 1})
	c(e.valid_action(0, E.SWITCH, 0) and not e.valid_action(0, E.SWITCH, 1), "solo se cambia a alguien de la banca")
	var ev: Array = e.resolve_turn({0: use(E.SWITCH, 0)})
	c(e.mons[0]["species"] == "piplup" and e.bench[0][0]["species"] == "turtwig", "cambia de Pokemon")
	c(ev.any(func(x): return x["t"] == "switch"), "evento de cambio")
	c(e.participants(0) == [0, 1], "los dos participan en la experiencia")

	# relevo tras debilitarse
	e = make([p("sentret", 2, ["harden"]), p("piplup", 30)], {}, [p("starly", 40, ["wing_attack"])], {"enemy_active": 1})
	e.resolve_turn({0: use(0)})
	c(e.waiting_replace() == [0] and not e.over, "pide relevo")
	c(not e.valid_action(0, 0, 2) and e.valid_action(0, E.SWITCH, 0), "solo se puede relevar")
	var turn: int = e.turn
	e.resolve_turn({0: use(E.SWITCH, 0)})
	c(e.mons[0]["species"] == "piplup" and e.turn == turn and e.waiting_replace().is_empty(), "entra el relevo sin gastar turno")

	# 2 contra 1
	e = make([p("sentret", 2, ["harden"])], [p("piplup", 50)], [p("starly", 40, ["wing_attack"]), p("starly", 40, ["wing_attack"])])
	for t in 40:
		if int(e.mons[0]["hp"]) <= 0 or e.over:
			break
		e.resolve_turn({0: use(0), 1: use(0, 2)})
	c(int(e.mons[0]["hp"]) <= 0 and not e.needs_choice(0), "sin Pokemon ya no elige")

	# entrenador con reserva
	e = make([p("piplup", 60, ["water_gun"])], {}, [p("starly", 3), p("bidoof", 3), p("geodude", 3)], {"enemy_active": 1})
	for t in 10:
		if e.over:
			break
		e.resolve_turn({0: use(0, 2)})
	c(e.over and e.result == "win" and e.defeated().size() == 3, "el entrenador saca toda su reserva")

	# huida
	e = make([p("starly", 50)], {}, [p("bidoof", 3)], {"enemy_active": 1, "wild": true})
	c(e.valid_action(0, E.RUN, -1), "se puede huir de un salvaje")
	e.resolve_turn({0: use(E.RUN)})
	c(e.over and e.result == "flee", "huye")
	e = make([p("starly", 50)], {}, [p("bidoof", 3)], {"enemy_active": 1})
	c(not e.valid_action(0, E.RUN, -1), "no se huye de un entrenador")
	e = make([p("starly"), p("piplup")], {}, [p("bidoof", 3)], {"enemy_active": 1, "wild": true})
	e.mons[0]["v"]["trapped"] = true
	c(not e.valid_action(0, E.RUN, -1) and not e.valid_action(0, E.SWITCH, 0), "atrapado no sale")

	# Remolino contra entrenador y Puas Toxicas
	e = make([p("starly", 50, ["whirlwind"]), p("piplup")], {}, [p("bidoof", 5, ["growl"]), p("starly", 5, ["growl"])], {"enemy_active": 1})
	e.resolve_turn({0: use(0, 2)})
	c(e.mons[2]["species"] == "starly" and e.reserve.size() == 1, "Remolino saca a otro")
	e = make([p("starly", 50, ["harden"]), p("piplup")], {}, [p("bidoof", 5, ["growl"])], {"enemy_active": 1})
	e.sides[0]["spikes"] = 1
	e.resolve_turn({0: use(E.SWITCH, 0)})
	c(e.mons[0]["status"] == "psn", "Puas Toxicas al entrar")

	# Persecucion y Relevo
	e = make([p("starly", 40, ["harden"]), p("piplup")], {}, [p("poochyena", 20, ["pursuit"])], {"enemy_active": 1})
	var before: int = e.hp_of(0)
	e.resolve_turn({0: use(E.SWITCH, 0)})
	c(int(e.bench[0][0]["hp"]) < before and e.hp_of(0) == int(e.mons[0]["max_hp"]), "Persecucion golpea al que se va")
	e = make([p("starly", 30, ["baton_pass"]), p("piplup")], {}, [p("bidoof", 5, ["growl"])], {"enemy_active": 1})
	e.mons[0]["stages"]["spa"] = 2
	e.resolve_turn({0: use(0)})
	c(e.waiting_replace() == [0], "Relevo pide a quien pasar")
	e.resolve_turn({0: use(E.SWITCH, 0)})
	c(e.mons[0]["species"] == "piplup" and e.mons[0]["stages"]["spa"] == 2, "Relevo pasa las mejoras")

	# muchas partidas al azar no se atascan
	var stuck := 0
	var species := ["turtwig", "starly", "abra", "geodude", "zubat", "psyduck"]
	for s in 150:
		var r := RandomNumberGenerator.new()
		r.seed = s
		var team := func(): return [p(species[r.randi() % 6]), p(species[r.randi() % 6]), p(species[r.randi() % 6])]
		e = make(team.call(), team.call(), team.call() + team.call(), {}, s)
		for t in 300:
			if e.over:
				break
			var acts := {}
			for i in 2:
				if e.needs_choice(i):
					acts[i] = e.ai_action(i)
			e.resolve_turn(acts)
		if not e.over:
			stuck += 1
	c(stuck == 0, "combates al azar que no terminan: %d" % stuck)
	print("---- %d comprobaciones, %d fallos" % [checks, fails])
	quit(1 if fails > 0 else 0)
