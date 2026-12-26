extends SceneTree
func _init() -> void:
	var fails := 0
	var D = load("res://scripts/battle/dex_data.gd")
	var M = load("res://scripts/map_data.gd")
	for id in ["ruta_201", "ruta_202", "ruta_203", "lago_veraz"]:
		var m = M.get_map(id)
		for stage in 3:
			var total := 0
			for e in m.encounters_for(stage):
				total += int(e["weight"])
				if not D.SPECIES.has(e["species"]):
					fails += 1
					print("FALLO especie ", e["species"])
			if total != 100:
				fails += 1
				print("FALLO ", id, " ", stage, " suma ", total)
	print("fallos ", fails)
	quit()
