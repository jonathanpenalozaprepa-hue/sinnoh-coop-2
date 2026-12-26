class_name BattleUi
extends RefCounted
## Paleta y piezas de interfaz del combate. Estilo propio: ventanas enmarcadas oscuras,
## tarjetas de cristal y acentos ambar/turquesa. Todo se dibuja por codigo (sin texturas externas).

const INK := Color(0.04, 0.08, 0.14)
const NAVY := Color(0.07, 0.14, 0.24)
const SLATE := Color(0.14, 0.21, 0.33)
const CREAM := Color(0.95, 0.92, 0.83)
const AMBER := Color(0.95, 0.72, 0.29)
const TEAL := Color(0.25, 0.71, 0.66)
const RED := Color(0.88, 0.35, 0.31)
const BLUE := Color(0.36, 0.55, 0.92)
const TEXT_DARK := Color(0.10, 0.13, 0.21)
const TEXT_LIGHT := Color(0.96, 0.95, 0.89)
const TEXT_DIM := Color(0.74, 0.80, 0.92)


static func type_color(type_id: String) -> Color:
	var c: Color = BattleData.TYPE_COLORS.get(type_id, Color(0.6, 0.6, 0.6))
	return c


static func type_name(type_id: String) -> String:
	return str(BattleData.TYPE_NAMES.get(type_id, "?"))


static func flat(fill: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


## Ventana enmarcada: marco exterior oscuro con sombra + filo interior de color + relleno.
static func window(content: Control, fill: Color, accent: Color, pad: int = 10) -> PanelContainer:
	var outer := PanelContainer.new()
	var so := flat(INK, Color(0, 0, 0, 0), 0, 14)
	so.shadow_color = Color(0, 0, 0, 0.45)
	so.shadow_size = 8
	so.shadow_offset = Vector2(0, 4)
	so.set_content_margin_all(4)
	outer.add_theme_stylebox_override("panel", so)
	var inner := PanelContainer.new()
	var si := flat(fill, accent, 2, 10)
	si.set_content_margin_all(pad)
	inner.add_theme_stylebox_override("panel", si)
	outer.add_child(inner)
	inner.add_child(content)
	return outer


static func pill(text: String, color: Color, font_size: int = 15) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := flat(color, color.lightened(0.35), 1, 12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", color.darkened(0.5))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	return pc


## Boton tipo tarjeta: franja de color a la izquierda, titulo y subtitulo. Alto minimo 84 px (tactil).
static func labeled_card(accent: Color, title: String, subtitle: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	var fills := {
		"normal": SLATE,
		"hover": SLATE.lightened(0.12),
		"pressed": AMBER.darkened(0.35),
		"disabled": SLATE.darkened(0.4),
		"focus": SLATE,
	}
	for st in fills:
		var sb := flat(fills[st], accent, 0, 10)
		sb.border_width_left = 14
		b.add_theme_stylebox_override(st, sb)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 30
	vb.offset_right = -12
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)

	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", TEXT_LIGHT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)

	var s := Label.new()
	s.text = subtitle
	s.add_theme_font_size_override("font_size", 16)
	s.add_theme_color_override("font_color", TEXT_DIM)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(s)
	return b


static func target_text(kind: String) -> String:
	match kind:
		"foe":
			return "1 rival"
		"all_foes":
			return "Todos los rivales"
		"all_others":
			return "Todos (¡también tu aliado!)"
		"self":
			return "Tú mismo"
		"me_first":
			return "1 rival"
		"random_foe":
			return "Un rival al azar"
		"self_allies", "my_side":
			return "Tu equipo"
		"ally":
			return "Tu aliado"
		"foe_side":
			return "Equipo rival"
		"field", "all":
			return "Todo el campo"
	return ""


static func move_card(mv: Dictionary, pp: Array = []) -> Button:
	var cat := str(BattleData.CATEGORY_NAMES.get(str(mv["category"]), ""))
	var pot := "—" if int(mv["power"]) <= 0 else str(int(mv["power"]))
	var acc := "—" if int(mv["acc"]) <= 0 else "%d%%" % int(mv["acc"])
	var sub := "%s · %s · Pot %s · Prec %s · %s" % [type_name(str(mv["type"])), cat, pot, acc, target_text(str(mv["target"]))]
	var title := str(mv["name"])
	if pp.size() == 2:
		title += "   PP %d/%d" % [int(pp[0]), int(pp[1])]
	return labeled_card(type_color(str(mv["type"])), title, sub)
