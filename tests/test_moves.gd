extends SceneTree
## Cada ataque se usa en combates reales y se comprueban los efectos principales.
## Ejecutar:  godot --headless --path . -s tests/test_moves.gd

const EngineScript = preload("res://scripts/battle/battle_engine.gd")
const Data = preload("res://scripts/battle/battle_data.gd")

var _fails := 0
var _checks := 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _new(a: String, moves: Array, foe_moves: Array = ["tackle"], seed_value: int = 1, options: Dictionary = {},
		foe: String = "bidoof") -> Object:
	var e = EngineScript.new()
	e.setup(seed_value, [{"species": a, "level": 30, "moves": moves}, {"species": "bidoof", "level": 30, "moves": ["harden"] if Data.MOVES.has("harden") else ["tackle"]}],
		[{"species": foe, "level": 30, "moves": foe_moves}, {"species": foe, "level": 30, "moves": foe_moves}], options)
	return e


## El jugador 0 usa su primer ataque contra el rival 2.
func _go(e: Object) -> Array:
	return e.resolve_turn({0: {"slot": 0, "target": 2}})


func _has(events: Array, type: String, part: String = "") -> bool:
	for ev in events:
		if ev["t"] == type and (part == "" or str(ev.get("text", "")).contains(part)):
			return true
	return false


## Repite con varias semillas hasta que se cumpla la condicion.
func _some(fn: Callable) -> bool:
	for s in range(1, 60):
		if fn.call(s):
			return true
	return false


func _init() -> void:
	_test_every_move()
	_test_effects()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _test_every_move() -> void:
	var species := ["bulbasaur", "gastly" if Data.has_species("gastly") else "zubat", "geodude", "piplup", "starly"]
	for id in Data.MOVES:
		var used := false
		for s in 12:
			var mine: String = species[s % species.size()]
			var e = _new(mine, [id, "tackle"], [id, "growl"], s + 1, {"wild": s % 2 == 0, "protect_players": s % 5 == 0}, species[(s + 2) % species.size()])
			for n in 8:
				if e.over:
					break
				var slot := 0 if e.hp_of(0) <= 0 or e.can_use(0, 0) else 1
				for ev in e.resolve_turn({0: {"slot": slot, "target": 2 if e.hp_of(2) > 0 else 3}}):
					if ev["t"] == "move" and str(ev["move"]) == id:
						used = true
				e.public_state()
				for m in e.mons:
					if m["hp"] < 0 or m["hp"] > m["max_hp"]:
						_check(false, "%s: PS fuera de rango" % id)
		_check(used, "%s se llega a usar" % id)


func _test_effects() -> void:
	var e = _new("bidoof", ["thunder_wave"])
	_go(e)
	_check(e.mons[2]["status"] == "par", "Onda Trueno paraliza")
	_check(_some(func(s): var f = _new("bidoof", ["hypnosis"], ["tackle"], s); _go(f); return f.mons[2]["status"] == "slp"), "Hipnosis duerme")
	var ev: Array = []
	_check(_some(func(s): var f = _new("bidoof", ["poison_powder"], ["harden"], s); return _has(_go(f), "damage", "veneno") and f.mons[2]["status"] == "psn"), "Polvo Veneno envenena y resta PS")
	_check(_some(func(s): var f = _new("bidoof", ["ember"], ["tackle"], s); _go(f); return f.mons[2]["status"] == "brn"), "Ascuas puede quemar")
	e = _new("bidoof", ["growl"])
	var t: Dictionary = e.mons[2]
	var normal := 0
	var burnt := 0
	for n in 20:
		normal += e._damage(2, 0, Data.MOVES["tackle"], 40.0, 1.0, false, 1)
		t["status"] = "brn"
		burnt += e._damage(2, 0, Data.MOVES["tackle"], 40.0, 1.0, false, 1)
		t["status"] = ""
	_check(burnt < normal * 0.7, "la quemadura reduce el dano fisico")
	_check(_some(func(s): var f = _new("bidoof", ["leech_seed"], ["harden"], s); f.mons[0]["hp"] = 10; _go(f); return f.hp_of(0) > 10), "Drenadoras cura al que las puso")
	e = _new("bidoof", ["protect"])
	ev = _go(e)
	_check(_has(ev, "msg", "se protege"), "Proteccion")
	e = _new("bidoof", ["rain_dance"])
	_go(e)
	_check(e.weather == "rain", "Danza Lluvia")
	e = _new("bidoof", ["reflect"])
	_go(e)
	_check(e.sides[0].has("reflect"), "Reflejo")
	_check(_some(func(s): var f = _new("bidoof", ["fury_attack"], ["tackle"], s); return _has(_go(f), "msg", "veces")), "multigolpe")
	e = _new("bidoof", ["absorb"], ["harden"])
	e.mons[0]["hp"] = 20
	_check(_has(_go(e), "heal"), "Absorber cura")
	e = _new("bidoof", ["take_down"])
	_check(_some(func(s): var f = _new("bidoof", ["take_down"], ["tackle"], s); return _has(_go(f), "damage", "retroceso")), "retroceso")
	e = _new("bidoof", ["dragon_rage"])
	var before: int = e.hp_of(2)
	_go(e)
	_check(before - e.hp_of(2) == 40, "Furia Dragon quita 40")
	e = _new("abra", ["teleport"], ["harden"], 1, {"wild": true})
	_go(e)
	_check(e.over and e.result == "flee", "Teletransporte escapa de un salvaje")
	e = _new("bidoof", ["tackle"], ["teleport"], 1, {"wild": true}, "abra")
	_go(e)
	_check(e.over and e.result == "flee", "los Abra salvajes huyen")
	e = _new("abra", ["teleport"], ["harden"])
	_check(_has(_go(e), "msg", "falló") and not e.over, "Teletransporte falla contra entrenadores")
	e = _new("bidoof", ["solar_beam"])
	before = e.hp_of(2)
	_go(e)
	_check(e.forced_move(0) == "solar_beam" and e.hp_of(2) == before, "Rayo Solar carga")
	e.resolve_turn({})
	_check(e.forced_move(0) == "" and e.hp_of(2) < before, "Rayo Solar golpea al turno siguiente")
	e = _new("bidoof", ["taunt"], ["growl", "tackle"])
	_go(e)
	_check(e.state_of(2)["off"] == [0], "Mofa bloquea los ataques de estado")
	e = _new("bidoof", ["bide"])
	for n in 3:
		ev = _go(e)
	_check(_has(ev, "msg", "liberó"), "Venganza devuelve el dano")
	var abra = EngineScript.new()
	abra.setup(1, [{"species": "abra", "level": 8}, {"species": "bidoof", "level": 8}],
		[{"species": "abra", "level": 8}, {"species": "bidoof", "level": 8}])
	_check(abra.mons[0]["moves"] == ["teleport", "tackle"] and abra.mons[2]["moves"] == ["teleport"], "Abra propio conserva Placaje")
	var roco = Data.moves_at_level("cranidos", 14)
	_check(roco.any(Data.is_damaging), "Cranidos de Roco ataca (%s)" % str(roco))
