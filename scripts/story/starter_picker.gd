class_name StarterPicker
extends Control
## Pantalla para elegir el Pokemon inicial (escena del Lago Veraz).
## Los 12 iniciales van en 4 columnas por region (Kanto, Johto, Hoenn, Sinnoh) y 3 filas por tipo
## (Planta, Fuego, Agua). Tocar uno muestra su detalle; "Elegir" lo confirma. El servidor decide si vale
## (no se puede repetir el del companero): esta pantalla solo dibuja, el estado llega con set_picks().

signal picked(species: String)
signal leave_requested

const CARD_SIZE := Vector2(214, 164)
const SPRITE_SCALE := 0.54
const REGION_NAMES := ["Kanto", "Johto", "Hoenn", "Sinnoh"]
const GOLD := Color(1.0, 0.82, 0.40)
const CREAM := Color(0.98, 0.93, 0.78)
const OUTLINE := Color(0.08, 0.10, 0.20)

var _my_slot := 0
var _partner := "tu compañero"
var _picks: Array = ["", ""]
var _selected := ""
var _waiting := false                # ya pulse "Elegir" y espero la respuesta del servidor
var _cards: Dictionary = {}          # id -> Button
var _tags: Dictionary = {}           # id -> Control (marca "Tuyo" / "De <companero>")
var _status: Label
var _toast: Label
var _confirm: Button
var _d_sprite: CreatureSprite
var _d_name: Label
var _d_types: HBoxContainer
var _d_info: Label


## `my_slot`: mi hueco (0 anfitrion, 1 invitado). `picks`: elecciones actuales (["", ""] al empezar).
func setup(my_slot: int, partner_name: String, picks: Array) -> void:
	_my_slot = clampi(my_slot, 0, 1)
	_partner = partner_name if partner_name != "" else "tu compañero"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.12, 0.95)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(head)
	var title := _label("Elige tu Pokémon inicial", 34, CREAM, 6)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var leave := Button.new()
	leave.text = "Salir"
	leave.focus_mode = Control.FOCUS_NONE
	PixelUi.style_button(leave, 20)
	leave.custom_minimum_size = Vector2(110, 44)
	leave.pressed.connect(func(): leave_requested.emit())
	head.add_child(leave)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)
	body.add_child(_build_grid())
	body.add_child(_build_detail())

	_status = _label("", 22, CREAM, 4)
	_status.custom_minimum_size = Vector2(0, 34)
	root.add_child(_status)

	_toast = _label("", 24, Color(1.0, 0.72, 0.60), 5)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = -120
	_toast.modulate.a = 0.0
	add_child(_toast)

	set_picks(picks)
	for s in StoryData.STARTERS:
		var id := str((s as Dictionary)["id"])
		if not _taken_by_partner(id):
			_select(id)
			break


## Elecciones actuales de los dos jugadores: marca las tarjetas y bloquea lo que ya no se puede elegir.
func set_picks(picks: Array) -> void:
	if picks.size() != 2:
		return
	_picks = [str(picks[0]), str(picks[1])]
	var mine := str(_picks[_my_slot])
	var theirs := str(_picks[1 - _my_slot])
	if mine != "":
		_waiting = false
	for id in _cards:
		var btn: Button = _cards[id]
		var tag: Control = _tags[id]
		var is_mine: bool = id == mine
		var is_theirs: bool = id == theirs
		btn.disabled = is_theirs or mine != ""
		btn.modulate = Color(1, 1, 1, 0.5) if is_theirs else Color.WHITE
		if is_mine:
			btn.add_theme_stylebox_override("disabled", BattleUi.flat(Color(0.30, 0.25, 0.10), BattleUi.AMBER, 4, 6))
		else:
			btn.add_theme_stylebox_override("disabled", PixelUi.box(Color(0.55, 0.55, 0.62), 10.0))
		tag.visible = is_mine or is_theirs
		if tag.get_child_count() > 0:
			var l := (tag.get_child(0) as Control).get_child(0) as Label
			if l != null:
				l.text = "Tuyo" if is_mine else "De %s" % _partner.left(9)
	if mine != "":
		_status.text = "Elegiste a %s. Esperando a %s…" % [BattleData.species_name(mine), _partner]
	elif theirs != "":
		_status.text = "%s ya eligió a %s. Elige otro." % [_partner, BattleData.species_name(theirs)]
	else:
		_status.text = "Toca un Pokémon para ver sus datos y pulsa Elegir."
	if _selected != "" and _taken_by_partner(_selected):
		_selected = ""
	if mine != "" and _selected != mine:
		_select(mine)          # tras elegir, el detalle muestra mi Pokemon
	_refresh_confirm()


## El servidor rechazo mi eleccion.
func denied(reason: String) -> void:
	_waiting = false
	match reason:
		"ocupado":
			_toast_text("%s ya eligió ese Pokémon. Elige otro." % _partner)
		"ya_elegiste":
			pass
		_:
			_toast_text("Todavía no se puede elegir. Espera un momento.")
	_refresh_confirm()


func selected() -> String:
	return _selected


# ---------------------------------------------------------------- construccion

func _build_grid() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for region in 4:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_label(str(REGION_NAMES[region]), 24, GOLD, 4))
		for kind in StoryData.KINDS:
			for s in StoryData.STARTERS:
				var d: Dictionary = s
				if int(d["region"]) == region and str(d["kind"]) == str(kind):
					col.add_child(_card(str(d["id"])))
		row.add_child(col)
	return row


func _card(id: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = CARD_SIZE
	btn.focus_mode = Control.FOCUS_NONE
	PixelUi.style_button(btn, 20)
	btn.add_theme_color_override("font_disabled_color", CREAM)
	btn.pressed.connect(_select.bind(id))
	btn.pressed.connect(Sfx.cry.bind(id))
	_cards[id] = btn

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 110)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)
	var sp := _make_sprite(id)
	sp.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	sp.position = Vector2((CARD_SIZE.x - 160.0 * SPRITE_SCALE) * 0.5, 21.0)   # los adornos (hojas, llamas) sobresalen por arriba
	holder.add_child(sp)

	v.add_child(_label(BattleData.species_name(id), 21, CREAM, 4))
	var pills := HBoxContainer.new()
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pills)
	for t in BattleData.species_types(id):
		pills.add_child(BattleUi.pill(BattleUi.type_name(str(t)), BattleUi.type_color(str(t)), 13))

	# Marca "Tuyo" / "De <companero>" en la esquina.
	var tag := Control.new()
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.offset_left = -92
	tag.offset_right = -6
	tag.offset_top = 6
	tag.offset_bottom = 30
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false
	var chip := BattleUi.pill("", BattleUi.AMBER.darkened(0.2), 14)
	chip.size = Vector2(86, 24)
	tag.add_child(chip)
	btn.add_child(tag)
	_tags[id] = tag
	return btn


func _build_detail() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(318, 0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 14.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 200)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)
	_d_sprite = _make_sprite("bulbasaur")
	_d_sprite.position = Vector2((290.0 - 160.0) * 0.5, 40.0)
	holder.add_child(_d_sprite)

	_d_name = _label("", 30, CREAM, 5)
	v.add_child(_d_name)
	_d_types = HBoxContainer.new()
	_d_types.alignment = BoxContainer.ALIGNMENT_CENTER
	_d_types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_d_types)
	_d_info = _label("", 19, BattleUi.TEXT_DIM, 3)
	_d_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_d_info)

	_confirm = Button.new()
	_confirm.text = "Elegir"
	_confirm.focus_mode = Control.FOCUS_NONE
	PixelUi.style_button(_confirm, 30)
	_confirm.custom_minimum_size = Vector2(0, 64)
	_confirm.pressed.connect(_on_confirm)
	v.add_child(_confirm)
	return panel


func _make_sprite(id: String) -> CreatureSprite:
	var sp := CreatureSprite.new()
	sp.species = id
	sp.types = BattleData.species_types(id)
	sp.body_color = BattleUi.type_color(str(sp.types[0]))
	sp.facing = 1
	return sp


func _label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- interaccion

func _taken_by_partner(id: String) -> bool:
	return str(_picks[1 - _my_slot]) == id


func _select(id: String) -> void:
	if not StoryData.is_starter(id) or _taken_by_partner(id):
		return
	_selected = id
	_d_sprite.species = id
	_d_sprite.types = BattleData.species_types(id)
	_d_sprite.body_color = BattleUi.type_color(str(_d_sprite.types[0]))
	_d_name.text = BattleData.species_name(id)
	for c in _d_types.get_children():
		c.queue_free()
	for t in BattleData.species_types(id):
		_d_types.add_child(BattleUi.pill(BattleUi.type_name(str(t)), BattleUi.type_color(str(t)), 15))
	_d_info.text = _info_text(id)
	_refresh_confirm()


## Estadisticas a nivel inicial y ataques que ya sabe.
func _info_text(id: String) -> String:
	var st := BattleData.calc_stats(id, StoryData.STARTER_LEVEL)
	var parts: PackedStringArray = ["Inicial de %s" % str(REGION_NAMES[StoryData.starter_region(id)])]
	parts.append("Nv. %d · PS %d" % [StoryData.STARTER_LEVEL, int(st["hp"])])
	parts.append("ATQ %d · DEF %d · VEL %d" % [int(st["atk"]), int(st["def"]), int(st["spe"])])
	parts.append("A.ESP %d · D.ESP %d" % [int(st["spa"]), int(st["spd"])])
	var names: PackedStringArray = []
	for mid in BattleData.moves_at_level(id, StoryData.STARTER_LEVEL):
		names.append(str((BattleData.MOVES[str(mid)] as Dictionary)["name"]))
	parts.append("Ataques: %s" % ", ".join(names))
	return "\n".join(parts)


func _refresh_confirm() -> void:
	if _confirm == null:
		return
	var mine := str(_picks[_my_slot])
	_confirm.disabled = _selected == "" or mine != "" or _waiting
	if mine != "":
		_confirm.text = "Elegido"
	elif _waiting:
		_confirm.text = "Enviando…"
	elif _selected != "":
		_confirm.text = "Elegir a %s" % BattleData.species_name(_selected)
	else:
		_confirm.text = "Elegir"


func _on_confirm() -> void:
	if _selected == "" or _waiting or str(_picks[_my_slot]) != "":
		return
	_waiting = true
	_refresh_confirm()
	picked.emit(_selected)


func _toast_text(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := _toast.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)
