class_name MemoPad
extends PanelContainer
## App "Bloc de notas" del Pokétch: se dibuja con el dedo. El dibujo dura mientras el juego siga abierto.

const BOARD := Vector2(520, 320)
const PAPER := Color(0.86, 0.93, 0.80)
const INK := Color(0.12, 0.20, 0.14)

static var strokes: Array = []     # [{"erase": bool, "points": PackedVector2Array}]

var _board: Control
var _erase := false
var _drawing := false


func setup(on_close: Callable) -> void:
	add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 14.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_board = Control.new()
	_board.custom_minimum_size = BOARD
	_board.clip_contents = true
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_paint)
	_board.gui_input.connect(_on_input)
	box.add_child(_board)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for entry in [["Lápiz", _set_erase.bind(false)], ["Borrador", _set_erase.bind(true)], ["Borrar todo", _clear], ["Cerrar", on_close]]:
		var b := Button.new()
		b.text = str(entry[0])
		b.custom_minimum_size = Vector2(124, 48)
		PixelUi.style_button(b, 20)
		b.pressed.connect(entry[1])
		row.add_child(b)


func _set_erase(on: bool) -> void:
	_erase = on


func _clear() -> void:
	strokes.clear()
	_board.queue_redraw()


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drawing = event.pressed
		if _drawing:
			strokes.append({"erase": _erase, "points": PackedVector2Array([event.position])})
			_board.queue_redraw()
	elif event is InputEventMouseMotion and _drawing and not strokes.is_empty():
		var points: PackedVector2Array = strokes.back()["points"]
		points.append(event.position)
		strokes.back()["points"] = points
		_board.queue_redraw()


func _paint() -> void:
	_board.draw_rect(Rect2(Vector2.ZERO, BOARD), PAPER)
	for s in strokes:
		var points: PackedVector2Array = s["points"]
		var color: Color = PAPER if s["erase"] else INK
		var width := 24.0 if s["erase"] else 4.0
		if points.size() == 1:
			_board.draw_circle(points[0], width * 0.5, color)
		else:
			_board.draw_polyline(points, color, width)
