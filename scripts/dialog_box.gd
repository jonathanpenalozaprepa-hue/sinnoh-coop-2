class_name DialogBox
extends Control
## Cuadro de dialogo (carteles y personajes). El texto llega ya listo del servidor: una pagina por linea.
## Se avanza tocando la pantalla, con el boton A o con Enter/Espacio. Al terminar emite `closed`.

signal closed

const CHARS_PER_SEC := 48.0
const MIN_TAP_MS := 120

var _pages: PackedStringArray = PackedStringArray()
var _page := 0
var _shown := 0.0
var _speaker_label: Label
var _text_label: Label
var _arrow: Label
var _opened_ms := 0
var _last_tap_ms := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP     # mientras esta abierto, toda la pantalla avanza el dialogo
	visible = false

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 16.0))
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 120
	panel.offset_right = -120
	panel.offset_top = -210
	panel.offset_bottom = -20
	add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 24)
	_speaker_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.40))
	_speaker_label.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	_speaker_label.add_theme_constant_override("outline_size", 4)
	col.add_child(_speaker_label)

	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 28)
	_text_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_text_label.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	_text_label.add_theme_constant_override("outline_size", 4)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_text_label)

	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_font_size_override("font_size", 22)
	_arrow.add_theme_color_override("font_color", Color(1.0, 0.82, 0.40))
	_arrow.size_flags_horizontal = Control.SIZE_SHRINK_END
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_END
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_arrow)


func is_open() -> bool:
	return visible


## `text`: una pagina por linea. `speaker` vacio = cartel.
func open(speaker: String, text: String) -> void:
	_pages = PackedStringArray()
	for line in text.split("\n"):
		var t := line.strip_edges()
		if not t.is_empty():
			_pages.append(t)
	if _pages.is_empty():
		return
	_speaker_label.text = speaker
	_speaker_label.visible = not speaker.is_empty()
	_page = 0
	_show_page()
	_opened_ms = Time.get_ticks_msec()
	visible = true
	Sfx.dialog_opened(speaker, text)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _show_page() -> void:
	_text_label.text = _pages[_page]
	_text_label.visible_characters = 0
	_shown = 0.0
	_arrow.modulate.a = 0.0


## Avanza: completa el texto que se esta escribiendo o pasa a la pagina siguiente.
func advance() -> void:
	if not visible:
		return
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms < MIN_TAP_MS or now - _opened_ms < MIN_TAP_MS:
		return
	_last_tap_ms = now
	if _text_label.visible_characters < _text_label.text.length():
		_text_label.visible_characters = _text_label.text.length()
		_shown = float(_text_label.text.length())
		return
	if _page + 1 < _pages.size():
		_page += 1
		Sfx.play("page")
		_show_page()
	else:
		Sfx.play("close", 1.2, -8.0)
		close()


func _process(delta: float) -> void:
	if not visible:
		return
	var total := _text_label.text.length()
	if _text_label.visible_characters < total:
		_shown += delta * CHARS_PER_SEC
		var before := _text_label.visible_characters
		_text_label.visible_characters = mini(int(_shown), total)
		if _text_label.visible_characters / 3 != before / 3:
			Sfx.blip(_speaker_label.text)
	_arrow.modulate.a = 1.0 if _text_label.visible_characters >= total and int(Time.get_ticks_msec() / 350) % 2 == 0 else 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance()
			accept_event()
	elif event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			advance()
			accept_event()
