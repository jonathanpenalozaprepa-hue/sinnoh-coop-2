class_name Menu
extends Control
## Menu inicial. Dos pantallas:
##   principal: tu nombre, ir a "Mundos" (ser anfitrión) o unirse por IP (invitado)
##   mundos: lista tipo Minecraft con Jugar / Exportar / Liberar compañero / Borrar, Nuevo e Importar

const SETTINGS_PATH := "user://settings.cfg"

var _root: Control
var _status: Label
var _ip_edit: LineEdit
var _name_edit: LineEdit
var _message := ""
var _confirm_delete := ""          # id del mundo cuyo borrado espera confirmacion
var _export_text := ""             # codigo de exportacion que se esta mostrando
var _export_world := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show_main()


func set_status(text: String) -> void:
	_message = text
	if _status != null:
		_status.text = text


# ---------------------------------------------------------------- pantalla principal

func _clear() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)


func _show_main() -> void:
	_clear()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	box.add_child(_make_label("Sinnoh Coop", 44))
	box.add_child(_make_label("Prototipo H2 · guardado y reconexión", 20))

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Tu nombre (opcional)"
	_name_edit.max_length = WorldSave.MAX_NAME
	_name_edit.custom_minimum_size = Vector2(0, 56)
	_name_edit.add_theme_font_size_override("font_size", 22)
	_name_edit.text = PlayerIdentity.saved_name()
	_name_edit.text_changed.connect(func(t: String): PlayerIdentity.save_name(t))
	box.add_child(_name_edit)

	var host_btn := _make_button("Mundos (ser anfitrión)")
	host_btn.pressed.connect(_show_worlds)
	box.add_child(host_btn)

	var ips := Net.local_ips()
	if not ips.is_empty():
		box.add_child(_make_label("Tu IP en esta red: " + ", ".join(ips), 18))

	var mod_btn := _make_button("Modo moderador")          # MODERADOR
	mod_btn.pressed.connect(Moderator.open_world)          # MODERADOR
	box.add_child(mod_btn)                                 # MODERADOR

	box.add_child(HSeparator.new())
	box.add_child(_make_label("Unirse a una partida", 22))

	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "IP del anfitrión, p. ej. 100.64.0.5"
	_ip_edit.custom_minimum_size = Vector2(0, 64)
	_ip_edit.add_theme_font_size_override("font_size", 24)
	_ip_edit.text = _load_last_ip()
	box.add_child(_ip_edit)

	var join_btn := _make_button("Unirme")
	join_btn.pressed.connect(_on_join_pressed)
	box.add_child(join_btn)

	_status = _make_label(_message, 20)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	box.add_child(_status)


func _on_join_pressed() -> void:
	_save_last_ip(_ip_edit.text)
	set_status("Conectando…")
	Net.join(_ip_edit.text)


# ---------------------------------------------------------------- pantalla de mundos

func _show_worlds(confirm: String = "") -> void:
	_clear()
	_confirm_delete = confirm
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var back := _make_button("Volver", 22)
	back.custom_minimum_size = Vector2(160, 56)
	back.pressed.connect(_show_main)
	top.add_child(back)
	var title := _make_label("Mundos guardados", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var new_name := LineEdit.new()
	new_name.placeholder_text = "Nombre del mundo nuevo"
	new_name.max_length = WorldSave.MAX_NAME
	new_name.custom_minimum_size = Vector2(0, 56)
	new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_name.add_theme_font_size_override("font_size", 22)
	row.add_child(new_name)
	var new_btn := _make_button("Nuevo mundo", 22)
	new_btn.custom_minimum_size = Vector2(220, 56)
	new_btn.pressed.connect(func(): _create_world(new_name.text))
	row.add_child(new_btn)
	var imp_btn := _make_button("Importar", 22)
	imp_btn.custom_minimum_size = Vector2(160, 56)
	imp_btn.pressed.connect(_show_import)
	row.add_child(imp_btn)

	_status = _make_label(_message, 18)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	col.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	var worlds := SaveStore.list_worlds()
	if worlds.is_empty():
		list.add_child(_make_label("Aún no hay mundos. Crea uno nuevo o importa el de tu compañero.", 20))
	for w in worlds:
		list.add_child(_world_card(w))


func _world_card(w: Dictionary) -> Control:
	var wid := str(w["world_id"])
	var st: Dictionary = w["stats"]
	var slots: Array = w["slots"]
	var guest: Dictionary = slots[1]
	var guest_text := "libre" if str(guest["player_id"]).is_empty() else str(guest["name"])

	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 6)
	var name_l := _make_label(str(w["name"]), 28)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.add_child(name_l)
	var info := _make_label("Combates %d · Victorias %d · Derrotas %d  |  Compañero: %s  |  Guardado: %s" % [
		int(st["battles"]), int(st["wins"]), int(st["losses"]), guest_text, _date_text(int(w["saved"]))], 17)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(info)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	card.add_child(btns)
	var play := _make_button("Jugar", 22)
	play.custom_minimum_size = Vector2(150, 54)
	play.pressed.connect(_play_world.bind(wid))
	btns.add_child(play)
	var exp := _make_button("Exportar", 22)
	exp.custom_minimum_size = Vector2(170, 54)
	exp.pressed.connect(_show_export.bind(wid))
	btns.add_child(exp)
	if not str(guest["player_id"]).is_empty():
		var free := _make_button("Liberar compañero", 20)
		free.custom_minimum_size = Vector2(250, 54)
		free.pressed.connect(_release_guest.bind(wid))
		btns.add_child(free)
	var del := _make_button("¿Seguro?" if _confirm_delete == wid else "Borrar", 22)
	del.custom_minimum_size = Vector2(170, 54)
	del.pressed.connect(_delete_world.bind(wid))
	btns.add_child(del)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 12.0))
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(card)
	return panel


func _date_text(unix: int) -> String:
	if unix <= 0:
		return "-"
	var bias := int((Time.get_time_zone_from_system() as Dictionary).get("bias", 0))
	return Time.get_datetime_string_from_unix_time(unix + bias * 60, true).left(16)


func _create_world(raw_name: String) -> void:
	var w := WorldSave.new_world(raw_name)
	if SaveStore.save_world(w):
		_message = "Mundo \"%s\" creado." % str(w["name"])
	else:
		_message = "No se pudo crear el mundo en este dispositivo."
	_show_worlds()


func _play_world(wid: String) -> void:
	var res := SaveStore.load_world(wid)
	if not bool(res["ok"]):
		_message = "No se pudo abrir el mundo: %s" % str(res["error"])
		_show_worlds()
		return
	if bool(res["recovered"]):
		_message = "Se recupero la copia de seguridad del mundo."
	Game.pending_world = res["world"]
	set_status("Abriendo el mundo…")
	Net.host()


func _release_guest(wid: String) -> void:
	var res := SaveStore.load_world(wid)
	if bool(res["ok"]):
		var w: Dictionary = res["world"]
		WorldSave.release_guest_slot(w)
		SaveStore.save_world(w)
		_message = "El lugar del compañero quedó libre: la siguiente persona que se una lo ocupará."
	_show_worlds()


func _delete_world(wid: String) -> void:
	if _confirm_delete != wid:
		_show_worlds(wid)         # repinta la lista con "¿Seguro?" en este mundo
		return
	SaveStore.delete_world(wid)
	_message = "Mundo borrado."
	_show_worlds()


# ---------------------------------------------------------------- exportar / importar

func _show_export(wid: String) -> void:
	var res := SaveStore.load_world(wid)
	if not bool(res["ok"]):
		_message = "No se pudo leer el mundo: %s" % str(res["error"])
		_show_worlds()
		return
	var w: Dictionary = (res["world"] as Dictionary).duplicate(true)
	WorldSave.release_ownership(w)    # la copia no arrastra identidades: el que la importe sera el anfitrion
	_export_text = WorldSave.export_code(w)
	_export_world = str(w["name"])
	_clear()
	var margin := _panel_margin()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	col.add_child(_make_label("Exportar \"%s\"" % _export_world, 32))
	col.add_child(_make_label("Copia este código y mándaselo a quien quiera tener el mismo mundo (WhatsApp, etc.). Tiene tu equipo, posiciones y contadores.", 20))
	var edit := TextEdit.new()
	edit.text = _export_text
	edit.editable = false
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 16)
	col.add_child(edit)
	_status = _make_label("", 20)
	_status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	col.add_child(_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var copy := _make_button("Copiar al portapapeles", 24)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(_export_text)
		_status.text = "Código copiado (%d caracteres)." % _export_text.length())
	row.add_child(copy)
	var back := _make_button("Volver", 24)
	back.pressed.connect(_show_worlds)
	row.add_child(back)


func _show_import() -> void:
	_clear()
	var margin := _panel_margin()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	col.add_child(_make_label("Importar mundo", 32))
	col.add_child(_make_label("Pega aquí el código que te mandaron (empieza por %s). Tú serás el anfitrión de ese mundo." % WorldSave.CODE_PREFIX, 20))
	var edit := TextEdit.new()
	edit.placeholder_text = "Pega el código del mundo…"
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 16)
	col.add_child(edit)
	_status = _make_label("", 20)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	col.add_child(_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var paste := _make_button("Pegar", 24)
	paste.pressed.connect(func(): edit.text = DisplayServer.clipboard_get())
	row.add_child(paste)
	var ok := _make_button("Importar", 24)
	ok.pressed.connect(func(): _do_import(edit.text))
	row.add_child(ok)
	var back := _make_button("Cancelar", 24)
	back.pressed.connect(_show_worlds)
	row.add_child(back)


func _do_import(code: String) -> void:
	var res := WorldSave.import_code(code)
	if not bool(res["ok"]):
		_status.text = str(res["error"])
		return
	var stored := SaveStore.store_imported(res["world"])
	if not bool(stored["ok"]):
		_status.text = str(stored["error"])
		return
	_message = "Mundo \"%s\" importado. Pulsa Jugar para abrirlo." % str((stored["world"] as Dictionary)["name"])
	_show_worlds()


# ---------------------------------------------------------------- utilidades

func _panel_margin() -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	_root.add_child(margin)
	return margin


func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _make_button(text: String, size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", size)
	return b


func _load_last_ip() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		return str(cfg.get_value("net", "last_ip", ""))
	return ""


func _save_last_ip(ip: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("net", "last_ip", ip.strip_edges())
	cfg.save(SETTINGS_PATH)
