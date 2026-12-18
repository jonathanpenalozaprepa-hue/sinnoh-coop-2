class_name PixelUi
extends RefCounted
## Estilo de ventanas pixel art (marco ambar sobre azul marino) para el HUD del mundo.
## Si el PNG no se puede cargar, usa un estilo plano parecido.

const WINDOW_PATH := "res://assets/ui_window.png"
const MARGIN := 8                  # texels de esquina de la ventana de 9 porciones

static var _win: Texture2D = null


static func window_texture() -> Texture2D:
	if _win == null:
		_win = load(WINDOW_PATH) as Texture2D
	return _win


## Caja de ventana. `tint` oscurece o aclara el marco (estados del boton).
static func box(tint: Color = Color.WHITE, content_margin: float = 12.0) -> StyleBox:
	var tex := window_texture()
	if tex == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.17, 0.22, 0.47, 0.95) * tint
		flat.border_color = Color(0.91, 0.72, 0.34)
		flat.set_border_width_all(3)
		flat.set_corner_radius_all(6)
		flat.set_content_margin_all(content_margin)
		return flat
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = MARGIN
	sb.texture_margin_top = MARGIN
	sb.texture_margin_right = MARGIN
	sb.texture_margin_bottom = MARGIN
	sb.set_content_margin_all(content_margin)
	sb.modulate_color = tint
	return sb


## Da a un boton el aspecto de ventana pixel art (normal, encima, pulsado).
static func style_button(b: Button, font_size: int = 22) -> void:
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	b.add_theme_constant_override("outline_size", 4)
	b.add_theme_stylebox_override("normal", box(Color(1, 1, 1), 10.0))
	b.add_theme_stylebox_override("hover", box(Color(1.2, 1.2, 1.3), 10.0))
	b.add_theme_stylebox_override("pressed", box(Color(0.7, 0.7, 0.8), 10.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
