extends SceneTree
## Muchos duelos al azar entre especies cualesquiera: deben terminar sin errores.

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var species: Array = BattleData.species_ids()
	var fails := 0
	for n in 1500:
		var teams: Array = [[], []]
		for side in 2:
			for k in rng.randi_range(1, 4):
				teams[side].append({"species": species[rng.randi_range(0, species.size() - 1)], "level": rng.randi_range(5, 60)})
		var e := BattleEngine.new()
		e.setup_pvp(n, teams, n % 2 == 0, ["Ana", "Beto"])
		var turns := 0
		while not e.over and turns < 500:
			e.resolve_turn({})
			turns += 1
		if not e.over:
			fails += 1
			print("FALLO: no termina ", n, " ", teams)
	print("---- 1500 duelos, %d fallos" % fails)
	quit(1 if fails > 0 else 0)
