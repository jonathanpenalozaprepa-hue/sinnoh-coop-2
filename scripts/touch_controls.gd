class_name TouchControls
extends Control
## Cruceta tactil virtual. Usa eventos de pantalla tactil directamente (multitoque seguro).
## En PC, "emulate_touch_from_mouse" permite probarla con el raton.

const RADIUS := 100.0
const GRAB_RADIUS := 160.0
const DEADZONE := 24.0
const MARGIN := 40.0

var direction := Vector2i.ZERO

var _index := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _pad_center() -> Vector2:
	return Vector2(MARGIN + RADIUS, size.y - MARGIN - RADIUS)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _index == -1 and t.position.distance_to(_pad_center()) <= GRAB_RADIUS:
			_index = t.index
			_update_from(t.position)
		elif not t.pressed and t.index == _index:
			_index = -1
			_set_direction(Vector2i.ZERO)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _index:
			_update_from(d.position)


func _update_from(pos: Vector2) -> void:
	var off := pos - _pad_center()
	if off.length() < DEADZONE:
		_set_direction(Vector2i.ZERO)
	elif absf(off.x) > absf(off.y):
		_set_direction(Vector2i(int(signf(off.x)), 0))
	else:
		_set_direction(Vector2i(0, int(signf(off.y))))


## Suelta cualquier toque activo (se usa al abrir la pantalla de combate).
func reset() -> void:
	_index = -1
	_set_direction(Vector2i.ZERO)


func _set_direction(d: Vector2i) -> void:
	if d != direction:
		direction = d
		queue_redraw()


func _draw() -> void:
	# Estilo del mundo: disco azul marino con aro ambar y flechas doradas.
	var c := _pad_center()
	draw_circle(c, RADIUS, Color(0.08, 0.11, 0.25, 0.40))
	draw_arc(c, RADIUS, 0.0, TAU, 64, Color(0.91, 0.72, 0.34, 0.80), 4.0)
	draw_arc(c, RADIUS - 7.0, 0.0, TAU, 64, Color(0.08, 0.11, 0.25, 0.60), 2.0)
	var arrows := {
		Vector2i.UP: Vector2(0, -1),
		Vector2i.DOWN: Vector2(0, 1),
		Vector2i.LEFT: Vector2(-1, 0),
		Vector2i.RIGHT: Vector2(1, 0),
	}
	for dir in arrows:
		var v: Vector2 = arrows[dir]
		var perp := Vector2(-v.y, v.x)
		var tip := c + v * (RADIUS - 16.0)
		var base := c + v * (RADIUS - 54.0)
		var outer := PackedVector2Array([tip + v * 4.0, base + perp * 24.0 - v * 3.0, base - perp * 24.0 - v * 3.0])
		draw_colored_polygon(outer, Color(0.08, 0.11, 0.25, 0.70))
		var pts := PackedVector2Array([tip, base + perp * 20.0, base - perp * 20.0])
		var col := Color(0.99, 0.88, 0.56, 0.95) if dir == direction else Color(0.91, 0.72, 0.34, 0.60)
		draw_colored_polygon(pts, col)
