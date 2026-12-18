class_name CreatureSprite
extends Control
## Criatura de relleno dibujada por codigo (formas originales sencillas, tenidas con el color de su tipo).
## No usa imagenes. Las animaciones se hacen con propiedades que se animan con Tween.

var species := "brasin"
var body_color := Color(0.8, 0.8, 0.8)
var facing := 1                   # 1 = mira a la derecha, -1 = a la izquierda
var offset_anim := Vector2.ZERO
var scale_anim := 1.0
var alpha_anim := 1.0
var flash := 0.0
var shake := 0.0
var fainted := false

var _t := 0.0
var _phase := 0.0
var _sb: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(160, 160)
	size = Vector2(160, 160)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase = randf() * TAU
	_sb = StyleBoxFlat.new()
	_sb.set_corner_radius_all(26)


func _process(delta: float) -> void:
	_t += delta
	var f := 1.0 + flash * 3.0
	modulate = Color(f, f, f, alpha_anim)
	queue_redraw()


# ---------------------------------------------------------------- animaciones

func play_intro(from: Vector2) -> void:
	offset_anim = from
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "offset_anim", Vector2.ZERO, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_attack(lunge: Vector2) -> void:
	if fainted or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "offset_anim", lunge, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "offset_anim", Vector2.ZERO, 0.25)


func play_hit() -> void:
	if fainted or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "flash", 1.0, 0.06)
	tw.tween_property(self, "flash", 0.0, 0.20)
	var tw2 := create_tween()
	tw2.tween_property(self, "shake", 10.0, 0.04)
	tw2.tween_property(self, "shake", -10.0, 0.05)
	tw2.tween_property(self, "shake", 6.0, 0.04)
	tw2.tween_property(self, "shake", 0.0, 0.04)


func play_faint() -> void:
	fainted = true
	if not is_inside_tree():
		alpha_anim = 0.0
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "alpha_anim", 0.0, 0.6)
	tw.tween_property(self, "scale_anim", 0.6, 0.6)
	tw.tween_property(self, "offset_anim", Vector2(0, 30), 0.6)


# ---------------------------------------------------------------- dibujo

func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw() -> void:
	var s := scale_anim
	var ground := size * 0.5 + Vector2(0, 54)
	_ellipse(ground, 74.0 * s, 20.0 * s, Color(0, 0, 0, 0.18))
	_ellipse(ground, 60.0 * s, 15.0 * s, Color(0, 0, 0, 0.28))

	var bob := 0.0 if fainted else sin(_t * 2.2 + _phase) * 4.0
	var o := size * 0.5 + offset_anim + Vector2(shake, bob - 8.0)
	var base := body_color
	var dark := base.darkened(0.30)
	var light := base.lightened(0.35)

	match species:
		"brasin":
			_flame(o, s)
			_round_body(o, s, base, dark, light)
		"gotan":
			draw_colored_polygon(PackedVector2Array([_p(o, s, -30, -30), _p(o, s, 0, -96), _p(o, s, 30, -30)]), base)
			_round_body(o, s, base, dark, light)
		"folin":
			var leaf := Color(0.20, 0.55, 0.28)
			draw_colored_polygon(PackedVector2Array([_p(o, s, -26, -34), _p(o, s, -66, -76), _p(o, s, -14, -58)]), leaf)
			draw_colored_polygon(PackedVector2Array([_p(o, s, 26, -34), _p(o, s, 66, -76), _p(o, s, 14, -58)]), leaf)
			_round_body(o, s, base, dark, light)
		"roncho":
			draw_circle(_p(o, s, -38, -44), 14.0 * s, dark)
			draw_circle(_p(o, s, 38, -44), 14.0 * s, dark)
			_sb.bg_color = base
			_sb.border_color = dark
			_sb.set_border_width_all(4)
			draw_style_box(_sb, Rect2(_p(o, s, -52, -42), Vector2(104, 92) * s))
			draw_circle(_p(o, s, 0, 16), 28.0 * s, light)
		_:
			_round_body(o, s, base, dark, light)
	_eyes(o, s)


func _p(o: Vector2, s: float, x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * s


func _round_body(o: Vector2, s: float, base: Color, dark: Color, light: Color) -> void:
	draw_circle(o, 48.0 * s, base)
	draw_arc(o, 48.0 * s, 0.0, TAU, 40, dark, 4.0)
	draw_circle(_p(o, s, 0, 16), 28.0 * s, light)


func _flame(o: Vector2, s: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		_p(o, s, -22, -38), _p(o, s, -12, -86), _p(o, s, 0, -56), _p(o, s, 12, -94), _p(o, s, 24, -38)]),
		Color(1.0, 0.55, 0.15))
	draw_colored_polygon(PackedVector2Array([
		_p(o, s, -10, -40), _p(o, s, -2, -66), _p(o, s, 12, -40)]),
		Color(1.0, 0.85, 0.30))


func _eyes(o: Vector2, s: float) -> void:
	var ex := float(facing) * 9.0
	for side in [-1, 1]:
		var c := _p(o, s, float(side) * 15.0 + ex, -6)
		draw_circle(c, 10.0 * s, Color.WHITE)
		draw_circle(c + Vector2(float(facing) * 3.0, 1.0) * s, 5.0 * s, Color(0.08, 0.08, 0.14))
