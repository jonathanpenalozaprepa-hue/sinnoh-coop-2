class_name MapView
extends Node2D
## Dibuja el mapa de prueba con rectangulos de color (arte de relleno propio).


func _draw() -> void:
	var ts := MapData.TILE
	for y in MapData.height():
		for x in MapData.width():
			var r := Rect2(x * ts, y * ts, ts, ts)
			var c := MapData.tile_at(Vector2i(x, y))
			match c:
				"#":
					draw_rect(r, Color(0.28, 0.27, 0.30))
					draw_rect(r.grow(-4), Color(0.36, 0.35, 0.38))
				"T":
					draw_rect(r, Color(0.36, 0.62, 0.32))
					draw_circle(r.get_center(), ts * 0.42, Color(0.12, 0.36, 0.17))
				"~":
					draw_rect(r, Color(0.20, 0.42, 0.78))
					draw_line(r.position + Vector2(6, 12), r.position + Vector2(18, 12), Color(0.45, 0.66, 0.95), 2.0)
				",":
					draw_rect(r, Color(0.28, 0.55, 0.26))
					for i in 3:
						var bx := r.position.x + 6 + i * 10
						draw_line(Vector2(bx, r.end.y - 4), Vector2(bx - 2, r.end.y - 16), Color(0.14, 0.38, 0.16), 3.0)
				_:
					draw_rect(r, Color(0.36, 0.62, 0.32))
