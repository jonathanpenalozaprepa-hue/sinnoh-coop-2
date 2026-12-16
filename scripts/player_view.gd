class_name PlayerView
extends Node2D
## Representacion visual de un jugador (cuadrado de color de relleno).
## No decide nada: interpola hacia la posicion que envia el servidor.

var peer_id := 0
var label_text := ""
var body_color := Color.WHITE
var is_local := false

var _target := Vector2.ZERO
var _facing := Vector2i.DOWN
var _moving := false
var _has_state := false


static func color_for(index: int) -> Color:
	if index == 0:
		return Color(0.90, 0.30, 0.25)
	return Color(0.25, 0.55, 0.95)


func setup(id: int, label: String, color: Color, local: bool) -> void:
	peer_id = id
	label_text = label
	body_color = color
	is_local = local
	queue_redraw()


func apply_state(pos: Vector2, facing: Vector2i, moving: bool) -> void:
	_target = pos
	if not _has_state:
		position = pos
		_has_state = true
	if facing != _facing or moving != _moving:
		_facing = facing
		_moving = moving
		queue_redraw()


func _process(delta: float) -> void:
	if position.distance_to(_target) > MapData.TILE * 3:
		position = _target
	else:
		position = position.lerp(_target, minf(1.0, delta * 20.0))


func _draw() -> void:
	draw_rect(Rect2(6, 26, 20, 4), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(6, 6, 20, 20), body_color)
	draw_rect(Rect2(6, 6, 20, 20), Color.BLACK, false, 2.0)
	var nose := Vector2(16, 16) + Vector2(_facing) * 8.0
	draw_circle(nose, 3.0, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(-24, -4), label_text, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color.WHITE)
	if is_local:
		draw_circle(Vector2(16, -14), 3.0, Color(1.0, 0.9, 0.2))
