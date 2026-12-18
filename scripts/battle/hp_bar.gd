class_name HpBar
extends Control
## Barra en forma de capsula. El color cambia segun el porcentaje (verde, ambar, rojo).
## Se usa para los PS y tambien para el tiempo restante del turno.

var ratio := 1.0:
	set(v):
		ratio = clampf(v, 0.0, 1.0)
		queue_redraw()

var _tween: Tween
var _bg: StyleBoxFlat
var _fill: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(0, 16)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = BattleUi.flat(Color(0.03, 0.05, 0.09, 0.95), Color(1, 1, 1, 0.20), 2, 8)
	_fill = BattleUi.flat(Color.WHITE, Color(0, 0, 0, 0), 0, 8)


func animate_to(target: float, seconds: float = 0.5) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not is_inside_tree():
		ratio = target
		return
	_tween = create_tween()
	_tween.tween_property(self, "ratio", clampf(target, 0.0, 1.0), seconds)


func _bar_color() -> Color:
	if ratio > 0.5:
		return Color(0.35, 0.84, 0.48)
	if ratio > 0.2:
		return Color(0.97, 0.76, 0.25)
	return Color(0.93, 0.32, 0.30)


func _draw() -> void:
	var h := size.y
	var r := int(h * 0.5)
	_bg.set_corner_radius_all(r)
	draw_style_box(_bg, Rect2(Vector2.ZERO, size))
	if ratio <= 0.0:
		return
	var inner_h := maxf(2.0, h - 6.0)
	var w := maxf(inner_h, (size.x - 6.0) * ratio)
	_fill.bg_color = _bar_color()
	_fill.set_corner_radius_all(int(inner_h * 0.5))
	draw_style_box(_fill, Rect2(Vector2(3, 3), Vector2(w, inner_h)))
	if w > inner_h * 1.5:
		draw_rect(Rect2(Vector2(3 + inner_h * 0.5, 5), Vector2(w - inner_h, 2)), Color(1, 1, 1, 0.35))
