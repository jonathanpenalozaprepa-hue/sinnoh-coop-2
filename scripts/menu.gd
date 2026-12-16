class_name Menu
extends Control
## Menu inicial: crear partida (anfitrion) o unirse por IP (invitado).

const SETTINGS_PATH := "user://settings.cfg"

var _status: Label
var _ip_edit: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	box.add_child(_make_label("Sinnoh Coop", 44))
	box.add_child(_make_label("Prototipo H0 · mapa de prueba · 2 jugadores", 20))

	var host_btn := _make_button("Crear partida (anfitrion)")
	host_btn.pressed.connect(func(): Net.host())
	box.add_child(host_btn)

	var ips := Net.local_ips()
	if not ips.is_empty():
		box.add_child(_make_label("Tu IP en esta red: " + ", ".join(ips), 18))

	box.add_child(HSeparator.new())
	box.add_child(_make_label("Unirse a una partida", 22))

	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "IP del anfitrion, p. ej. 192.168.1.20"
	_ip_edit.custom_minimum_size = Vector2(0, 64)
	_ip_edit.add_theme_font_size_override("font_size", 24)
	_ip_edit.text = _load_last_ip()
	box.add_child(_ip_edit)

	var join_btn := _make_button("Unirme")
	join_btn.pressed.connect(_on_join_pressed)
	box.add_child(join_btn)

	_status = _make_label("", 20)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	box.add_child(_status)


func set_status(text: String) -> void:
	if _status != null:
		_status.text = text


func _on_join_pressed() -> void:
	_save_last_ip(_ip_edit.text)
	set_status("Conectando…")
	Net.join(_ip_edit.text)


func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 26)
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
