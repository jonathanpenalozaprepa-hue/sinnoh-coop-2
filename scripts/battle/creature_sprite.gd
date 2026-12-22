class_name CreatureSprite
extends Control
## Pokemon en pantalla. Si el usuario puso su PNG en assets/pokemon/ (ver PokemonArt) se dibuja ese;
## si no, se dibuja una forma PROVISIONAL GENERICA hecha por codigo: la misma para todas las especies, del color de su
## tipo y con un emblema geometrico que cambia segun el tipo. No representa el diseno de ningun Pokemon concreto.
## Las animaciones se hacen con propiedades que se animan con Tween.

var species := "chimchar"
var types: Array = []              # tipos de la especie (el primero colorea el cuerpo)
var body_color := Color(0.8, 0.8, 0.8)
var facing := 1                   # 1 = mira a la derecha, -1 = a la izquierda
var back := false                 # true = se muestra de espalda (Pokemon propio)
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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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


func _p(o: Vector2, s: float, x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * s


func _draw() -> void:
	var s := scale_anim
	var ground := size * 0.5 + Vector2(0, 54)
	_ellipse(ground, 74.0 * s, 20.0 * s, Color(0, 0, 0, 0.18))
	_ellipse(ground, 60.0 * s, 15.0 * s, Color(0, 0, 0, 0.28))

	var bob := 0.0 if fainted else sin(_t * 2.2 + _phase) * 4.0
	var tex: Texture2D = PokemonArt.texture(species, back)
	if tex != null:
		# PNG del usuario: escala entera (2x para 80 px) apoyado en el suelo.
		var w := float(size.x) * s
		var bottom := ground + Vector2(shake, bob * 0.5 + 6.0) + offset_anim
		draw_texture_rect(tex, Rect2(bottom.x - w * 0.5, bottom.y - w, w, w), false)
		return

	var o := size * 0.5 + offset_anim + Vector2(shake, bob - 8.0)
	var base := body_color
	var dark := base.darkened(0.30)
	var light := base.lightened(0.35)
	if types.size() > 1:
		light = BattleUi.type_color(str(types[1])).lightened(0.30)
	_blob(o, s, float(facing), base, dark, light)


## Forma generica: cuerpo redondeado con barriga, dos ojos (o la espalda si se ve de espaldas) y un emblema de tipo.
func _blob(o: Vector2, s: float, f: float, base: Color, dark: Color, light: Color) -> void:
	_ellipse(_p(o, s, -22, 52), 17.0 * s, 9.0 * s, dark)
	_ellipse(_p(o, s, 22, 52), 17.0 * s, 9.0 * s, dark)
	_ellipse(_p(o, s, 0, 10), 54.0 * s, 48.0 * s, dark)
	_ellipse(_p(o, s, 0, 10), 50.0 * s, 44.0 * s, base)
	if back:
		_ellipse(_p(o, s, 0, 8), 30.0 * s, 26.0 * s, base.darkened(0.12))
		_badge(_p(o, s, 0, -12), s)
	else:
		_ellipse(_p(o, s, 0, 28), 32.0 * s, 20.0 * s, light)
		_eyes(o, s, f, Vector2(0, -8))
		_badge(_p(o, s, 0, -27), s)


## Emblema: un poligono regular cuyo numero de lados (3 a 8) depende del primer tipo. Es solo un indicador de tipo.
func _badge(c: Vector2, s: float) -> void:
	var t0 := str(types[0]) if not types.is_empty() else ""
	var h := 0
	for i in t0.length():
		h += t0.unicode_at(i)
	var sides := 3 + h % 6
	var pts := PackedVector2Array()
	for i in sides:
		var a := TAU * float(i) / float(sides) - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * 8.5 * s)
	draw_colored_polygon(pts, Color(1, 1, 1, 0.88))


func _eyes(o: Vector2, s: float, f: float, at: Vector2) -> void:
	var ex := f * 9.0
	for side in [-1, 1]:
		var c := _p(o, s, at.x + float(side) * 13.0 + ex - f * 6.0, at.y)
		draw_circle(c, 9.0 * s, Color.WHITE)
		draw_circle(c + Vector2(f * 3.0, 1.0) * s, 4.5 * s, Color(0.08, 0.08, 0.14))
