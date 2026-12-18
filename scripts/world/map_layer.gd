class_name MapLayer
extends Node2D
## Capa del mapa: dibuja regiones de un atlas. Puede ser estatica (se dibuja una vez)
## o animada (cambia de fotograma cada `period_ms`).

var texture: Texture2D = null
var period_ms := 0                 # 0 = estatica

var _dsts: Array = []              # Rect2 de destino (px de mundo)
var _frames: Array = []            # por casilla: Array de Rect2 (fotogramas del atlas)
var _last_frame := -1


func add(dst: Rect2, src_frames: Array) -> void:
	_dsts.append(dst)
	_frames.append(src_frames)


func count() -> int:
	return _dsts.size()


func _ready() -> void:
	set_process(period_ms > 0)


func _process(_delta: float) -> void:
	var f := _frame_now()
	if f != _last_frame:
		_last_frame = f
		queue_redraw()


func _frame_now() -> int:
	if period_ms <= 0:
		return 0
	return int(Time.get_ticks_msec() / period_ms)


func _draw() -> void:
	if texture == null:
		return
	var f := _frame_now()
	for i in _dsts.size():
		var dst: Rect2 = _dsts[i]
		var fr: Array = _frames[i]
		var src: Rect2 = fr[f % fr.size()]
		draw_texture_rect_region(texture, dst, src)
