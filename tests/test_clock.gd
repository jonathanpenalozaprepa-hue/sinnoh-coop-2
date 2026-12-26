extends SceneTree
var fails := 0
func c(ok: bool, m: String) -> void:
	if not ok:
		fails += 1
		print("FALLO: ", m)
func _init() -> void:
	var D = load("res://scripts/day_clock.gd")
	c(is_equal_approx(D.advance(240.0, 1800.0), 720.0), "30 min reales = 8 horas")
	c(is_equal_approx(D.advance(0.0, 5400.0), 0.0), "90 min = un dia")
	c(D.stage(239.9) == 2 and D.stage(240.0) == 0 and D.stage(720.0) == 1 and D.stage(1200.0) == 2, "etapas")
	c(D.label(1230.0) == "Noche 20:30", "texto")
	var W = load("res://scripts/save/world_save.gd")
	var w: Dictionary = W.new_world("x")
	w["clock"] = 1000.0
	c(W.sanitize(JSON.parse_string(JSON.stringify(w)))["world"]["clock"] == 1000.0, "guardado")
	print("fallos ", fails)
	quit()
