class_name Butterflies
extends Node2D
## Unas pocas mariposas que vuelan por el mapa. Es solo decoracion local: no se
## sincroniza ni afecta a la partida.

const COUNT := 5
const SPEED := 24.0
const FLAP_MS := 130

var _rng := RandomNumberGenerator.new()
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _timer := PackedFloat32Array()
## Mapa sobre el que vuelan (si no se asigna, el del pueblo).
var map: MapDef = null

var _min := Vector2.ZERO
var _max := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 3
	_rng.randomize()
	if map == null:
		map = MapData.get_map(MapData.DEFAULT_MAP)
	var ts := float(MapData.TILE)
	_min = Vector2(2.0, 2.0) * ts
	_max = Vector2(float(map.width() - 2), float(map.height() - 2)) * ts
	for i in COUNT:
		_pos.append(Vector2(_rng.randf_range(_min.x, _max.x), _rng.randf_range(_min.y, _max.y)))
		_vel.append(Vector2.ZERO)
		_timer.append(0.0)


func _process(delta: float) -> void:
	for i in COUNT:
		_timer[i] -= delta
		if _timer[i] <= 0.0:
			_timer[i] = _rng.randf_range(0.7, 2.0)
			_vel[i] = Vector2.from_angle(_rng.randf() * TAU) * SPEED * _rng.randf_range(0.5, 1.3)
		var v := _vel[i]
		var p := _pos[i] + v * delta
		if p.x < _min.x or p.x > _max.x:
			v.x = -v.x
		if p.y < _min.y or p.y > _max.y:
			v.y = -v.y
		_vel[i] = v
		_pos[i] = p.clamp(_min, _max)
	queue_redraw()


func _draw() -> void:
	var tex := TileArt.texture()
	if tex == null:
		return
	var frame := int(Time.get_ticks_msec() / FLAP_MS)
	for i in COUNT:
		var src := TileArt.region("butterfly_%d" % ((frame + i) % 2))
		if src.size.x <= 0.0:
			continue
		var sprite_size := src.size * 2.0
		draw_texture_rect_region(tex, Rect2(_pos[i] - sprite_size * 0.5, sprite_size), src)
