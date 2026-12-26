class_name StatusCard
extends PanelContainer
## Tarjeta de estado de una criatura: nombre, nivel, tipo, etiqueta (TU / COMPAÑERO / RIVAL) y PS.

var _hp_bar: HpBar
var _hp_label: Label
var _max_hp := 1
var _status_row: HBoxContainer

const STATUS := {"par": ["PAR", Color(0.72, 0.56, 0.08)], "slp": ["DOR", Color(0.45, 0.45, 0.55)],
	"frz": ["CON", Color(0.25, 0.60, 0.75)], "brn": ["QUE", Color(0.85, 0.36, 0.14)],
	"psn": ["ENV", Color(0.58, 0.30, 0.68)], "tox": ["ENV", Color(0.42, 0.16, 0.52)]}


func setup(mon: Dictionary, tag: String, mine: bool, ally_side: bool) -> void:
	_max_hp = maxi(1, int(mon["max_hp"]))
	var accent: Color = BattleUi.AMBER if ally_side else BattleUi.RED
	var sb := BattleUi.flat(Color(0.06, 0.10, 0.18, 0.94), accent, 3 if mine else 2, 12)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var name_label := Label.new()
	name_label.text = str(mon["name"])
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", BattleUi.TEXT_LIGHT)
	top.add_child(name_label)
	var lv := Label.new()
	lv.text = "Nv %d" % int(mon["level"])
	lv.add_theme_font_size_override("font_size", 20)
	lv.add_theme_color_override("font_color", BattleUi.AMBER)
	top.add_child(lv)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 8)
	vb.add_child(mid)
	if str(mon.get("ability", "")) != "":
		var ab := Label.new()
		ab.text = str(mon["ability"])
		ab.add_theme_font_size_override("font_size", 16)
		ab.add_theme_color_override("font_color", BattleUi.TEXT_DIM)
		vb.add_child(ab)
		vb.move_child(ab, 1)
	var type_ids: Array = mon.get("types", [mon.get("type", "normal")])
	for type_id in type_ids:
		mid.add_child(BattleUi.pill(BattleUi.type_name(str(type_id)), BattleUi.type_color(str(type_id))))
	var tag_color: Color = BattleUi.TEAL if mine else (BattleUi.BLUE if ally_side else BattleUi.RED)
	mid.add_child(BattleUi.pill(tag, tag_color))
	_status_row = HBoxContainer.new()
	mid.add_child(_status_row)
	set_status(str(mon.get("status", "")), bool(mon.get("conf", false)))

	_hp_bar = HpBar.new()
	_hp_bar.ratio = float(mon["hp"]) / float(_max_hp)
	vb.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.add_theme_font_size_override("font_size", 16)
	_hp_label.add_theme_color_override("font_color", BattleUi.TEXT_DIM)
	_hp_label.text = "PS %d / %d" % [int(mon["hp"]), _max_hp]
	vb.add_child(_hp_label)


func set_hp(hp: int, animate: bool) -> void:
	var r := float(hp) / float(_max_hp)
	if animate:
		_hp_bar.animate_to(r, 0.5)
	else:
		_hp_bar.ratio = r
	_hp_label.text = "PS %d / %d" % [hp, _max_hp]


func set_status(status: String, confused: bool) -> void:
	for child in _status_row.get_children():
		child.hide()
		child.queue_free()
	if STATUS.has(status):
		_status_row.add_child(BattleUi.pill(str(STATUS[status][0]), STATUS[status][1]))
	if confused:
		_status_row.add_child(BattleUi.pill("CNF", Color(0.72, 0.30, 0.50)))


func dim() -> void:
	modulate = Color(1, 1, 1, 0.45)
