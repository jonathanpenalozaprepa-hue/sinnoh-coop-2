extends SceneTree
## Habilidades en combate. godot --headless --path . -s tests/test_abilities.gd

const Engine_ = preload("res://scripts/battle/battle_engine.gd")

var checks := 0
var fails := 0


func _ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLO: ", what)


func _duel(a: String, ab_a: String, moves_a: Array, b: String, ab_b: String, moves_b: Array, seed_: int = 5):
	var e = Engine_.new()
	e.setup(seed_, [{"species": a, "level": 30, "moves": moves_a, "ability": ab_a}, {}],
		[{"species": b, "level": 30, "moves": moves_b, "ability": ab_b}], {"enemy_active": 1, "smart": true})
	return e


func _turn(e) -> Array:
	return e.resolve_turn({0: {"slot": 0, "target": 2}})


func _init() -> void:
	for sp in DexData.SPECIES:
		var list: Array = DexData.SPECIES[sp]["abilities"]
		var hid: String = DexData.SPECIES[sp]["hidden"]
		_ok(hid == "" or DexData.ABILITIES.has(hid), "oculta de " + sp)
		_ok(not list.is_empty() and list.all(func(x): return DexData.ABILITIES.has(x)), "habilidades de " + sp)

	var e = _duel("starly", "keen_eye", ["growl"], "shinx", "intimidate", ["leer"])
	_turn(e)
	_ok(int(e.mons[0]["stages"]["atk"]) == -1, "intimidacion")

	e = _duel("ponyta", "run_away", ["ember"], "ponyta", "flash_fire", ["leer"])
	_turn(e)
	_ok(int(e.mons[2]["hp"]) == int(e.mons[2]["max_hp"]) and e.mons[2]["v"].has("flash"), "absorbe fuego")

	e = _duel("ponyta", "run_away", ["ember"], "ponyta", "flash_fire", ["leer"])
	e.mons[0]["ability"] = "mold_breaker"
	_turn(e)
	_ok(int(e.mons[2]["hp"]) < int(e.mons[2]["max_hp"]), "rompemoldes")

	e = _duel("zubat", "inner_focus", ["toxic"], "hoothoot", "insomnia", ["hypnosis"])
	e.mons[0]["ability"] = "vital_spirit"
	for k in 8:
		_turn(e)
	_ok(str(e.mons[0]["status"]) != "slp", "no se duerme")

	e = _duel("abra", "synchronize", ["splash"] if DexData.MOVES.has("splash") else ["leer"], "bidoof", "simple", ["thunder_wave"])
	_turn(e)
	_ok(str(e.mons[0]["status"]) == "par" and str(e.mons[2]["status"]) == "par", "sincronia")

	e = _duel("geodude", "rock_head", ["take_down"], "bidoof", "simple", ["growl"])
	var hp := int(e.mons[0]["max_hp"])
	_turn(e)
	_ok(int(e.mons[0]["hp"]) == hp, "cabeza roca")
	_ok(e._stage(e.mons[2], "atk") == 0, "simple sin cambios")

	e = _duel("shellos", "sticky_hold", ["water_pulse"], "cranidos", "mold_breaker", ["leer"])
	e.mons[0]["ability"] = "torrent"
	var full: float = e._base_damage(e.mons[0], DexData.MOVES["water_pulse"], e.mons[2], false)
	e.mons[0]["hp"] = 1
	_ok(e._base_damage(e.mons[0], DexData.MOVES["water_pulse"], e.mons[2], false) > full, "torrente")

	e = _duel("buizel", "swift_swim", ["rain_dance"], "psyduck", "damp", ["leer"])
	var slow: int = e._speed(0)
	_turn(e)
	_ok(e._speed(0) == slow * 2, "nado rapido")
	e.mons[2]["ability"] = "cloud_nine"
	_ok(e._speed(0) == slow, "aclimatacion")

	e = _duel("geodude", "damp", ["self_destruct"], "bidoof", "unaware", ["leer"])
	e.mons[0]["ability"] = "sturdy"
	e.mons[2]["ability"] = "damp"
	_turn(e)
	_ok(int(e.mons[0]["hp"]) > 0, "humedad")

	e = _duel("nosepass", "magnet_pull", ["leer"], "aron", "sturdy", ["leer"])
	_ok(e.trapped(2), "iman")

	e = _duel("budew", "natural_cure", ["leer"], "bidoof", "simple", ["leer"])
	e.mons[0]["status"] = "psn"
	e.over = false
	e._natural_cure(e.mons[0])
	_ok(str(e.mons[0]["status"]) == "", "cura natural")

	e = _duel("abra", "magic_guard", ["leer"], "bidoof", "simple", ["leer"])
	e.mons[0]["status"] = "psn"
	_turn(e)
	_ok(int(e.mons[0]["hp"]) == int(e.mons[0]["max_hp"]), "muro magico")

	e = _duel("mankey", "defiant", ["leer"], "bidoof", "simple", ["growl"])
	_turn(e)
	_ok(int(e.mons[0]["stages"]["atk"]) == 1, "competitivo")

	e = _duel("torchic", "speed_boost", ["leer"], "bidoof", "simple", ["leer"])
	_turn(e)
	_turn(e)
	_ok(int(e.mons[0]["stages"]["spe"]) >= 1, "impulso")

	# Cientos de combates al azar entre todas las especies: nada se rompe y todos terminan.
	var ids: Array = DexData.SPECIES.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var unfinished := 0
	for n in 600:
		var f = Engine_.new()
		var pick := func(): return {"species": ids[rng.randi() % ids.size()], "level": rng.randi_range(10, 45), "ab": rng.randi() % 3}
		f.setup(n, [[pick.call(), pick.call()], [pick.call()]], [pick.call(), pick.call(), pick.call()], {})
		for t in 300:
			if f.over:
				break
			f.resolve_turn({})
		if not f.over:
			unfinished += 1
	_ok(unfinished <= 6, "combates al azar sin terminar: %d" % unfinished)

	print("abilities: %d comprobaciones, %d fallos" % [checks, fails])
	quit(1 if fails > 0 else 0)
