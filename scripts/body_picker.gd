class_name BodyPicker
extends Control
## Pantalla para elegir el aspecto del protagonista (chico o chica). Se muestra una sola vez por jugador y mundo.

signal chosen(body: int)


func setup(slot: int) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.12, 0.92)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	center.add_child(col)

	var title := Label.new()
	title.text = "¿Cómo es tu personaje?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	title.add_theme_constant_override("outline_size", 6)
	col.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var labels := ["Chico", "Chica"]
	for body in 2:
		row.add_child(_card(slot, body, str(labels[body])))


func _card(slot: int, body: int, label: String) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(260, 340)
	PixelUi.style_button(btn, 30)
	btn.pressed.connect(func(): chosen.emit(body))

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)

	var sheet := load(PlayerView.sheet_path(slot, body)) as Texture2D
	var pic := TextureRect.new()
	if sheet != null:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(0, 0, 16, 24)
		pic.texture = at
	pic.custom_minimum_size = Vector2(160, 240)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)

	var l := Label.new()
	l.text = label
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	return btn
