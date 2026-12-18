class_name BattleBackdrop
extends Control
## Fondo del combate dibujado por codigo: cielo degradado, bandas de luz, suelo en perspectiva.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.50
	var sky_top := Color(0.05, 0.10, 0.20)
	var sky_low := Color(0.16, 0.34, 0.46)
	var floor_far := Color(0.14, 0.30, 0.34)
	var floor_near := Color(0.06, 0.15, 0.20)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([sky_top, sky_top, sky_low, sky_low]))
	draw_polygon(PackedVector2Array([Vector2(0, horizon), Vector2(w, horizon), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([floor_far, floor_far, floor_near, floor_near]))
	for i in 7:
		var x := float(i) * w / 6.0 - 140.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, 0), Vector2(x + 90.0, 0),
			Vector2(x + 90.0 - horizon * 0.5, horizon), Vector2(x - horizon * 0.5, horizon)]),
			Color(1, 1, 1, 0.035))
	draw_line(Vector2(0, horizon), Vector2(w, horizon), Color(1, 1, 1, 0.14), 2.0)
	for i in range(-8, 17):
		var fx := w * 0.5 + float(i - 4) * w * 0.05
		var tx := w * 0.5 + float(i - 4) * w * 0.20
		draw_line(Vector2(fx, horizon), Vector2(tx, h), Color(1, 1, 1, 0.05), 2.0)
	var rows := 5
	for j in range(1, rows + 1):
		var t := float(j) / float(rows)
		var y := horizon + (h - horizon) * t * t
		draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.04), 2.0)
