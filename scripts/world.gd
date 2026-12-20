class_name World
extends Node2D
## Vista del mundo: mapa, jugadores, camara, HUD y lectura de entrada.
## No simula nada. Envia la direccion deseada a Game y pinta lo que el servidor confirma.

var _views: Dictionary = {}     # peer_id -> PlayerView
var _players_root: Node2D
var _camera: Camera2D
var _touch: TouchControls
var _status: Label
var _status_panel: PanelContainer
var _hud_root: Control
var _battle_view: BattleView
var _last_dir := Vector2i.ZERO
var _sent_for_id := -1
var _reconnect_layer: Control
var _reconnect_label: Label
var _toast: Label
var _team_panel: PanelContainer
var _team_label: Label
var _map: MapDef = null
var _map_idx := -1
var _map_view: MapView = null
var _butterflies: Butterflies = null
var _npc_views: Array = []          # PlayerView de los NPC del mapa actual (mismo orden que MapDef.npcs)
var _view_map: Dictionary = {}      # peer_id -> indice del mapa donde esta
var _dialog: DialogBox
var _dialog_npc := -1
var _fade: ColorRect
var _banner: Label
var _picker: BodyPicker = null
var _picked := false                # ya elegi mi aspecto (esperando que el servidor lo confirme)
var _view_body: Dictionary = {}     # peer_id -> aspecto que se esta mostrando


func _ready() -> void:
	# Capas (z_index): mapa 0 < jugadores 1 < copas de los arboles 2 < mariposas 3
	# El mapa se crea en _enter_map en cuanto el servidor dice en que mapa estoy.
	_players_root = Node2D.new()
	_players_root.z_index = 1
	_players_root.y_sort_enabled = true
	_players_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_players_root)

	_camera = Camera2D.new()
	_camera.zoom = Vector2(2, 2)
	add_child(_camera)
	_camera.make_current()

	_build_vignette()
	_build_hud()

	Game.roster_changed.connect(_sync_roster)
	Game.snapshot_received.connect(_on_snapshot)
	Game.battle_started.connect(_on_battle_started)
	Game.battle_updated.connect(_on_battle_updated)
	Game.battle_aborted.connect(_on_battle_aborted)
	Game.saved.connect(_on_saved)
	Game.dialog_received.connect(_on_dialog)
	Net.reconnecting.connect(_on_reconnecting)
	Net.reconnected.connect(_on_reconnected)
	_sync_roster()
	_on_snapshot(Game.last_snapshot)


## Vineta suave en los bordes de la pantalla (solo decoracion).
func _build_vignette() -> void:
	var tex := load("res://assets/vignette.png") as Texture2D
	if tex == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_hud_root = root

	_status_panel = PanelContainer.new()
	_status_panel.position = Vector2(12, 12)
	_status_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 12.0))
	root.add_child(_status_panel)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_status.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	_status.add_theme_constant_override("outline_size", 4)
	_status_panel.add_child(_status)

	var leave_btn := Button.new()
	leave_btn.text = "Salir"
	PixelUi.style_button(leave_btn, 24)
	leave_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	leave_btn.offset_left = -160
	leave_btn.offset_right = -16
	leave_btn.offset_top = 16
	leave_btn.offset_bottom = 72
	leave_btn.pressed.connect(func(): Net.leave(""))
	root.add_child(leave_btn)

	var test_btn := Button.new()
	test_btn.text = "Combate (prueba)"
	PixelUi.style_button(test_btn, 22)
	test_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	test_btn.offset_left = -260
	test_btn.offset_right = -16
	test_btn.offset_top = 84
	test_btn.offset_bottom = 140
	test_btn.pressed.connect(func(): Game.request_test_battle())
	root.add_child(test_btn)

	var team_btn := Button.new()
	team_btn.text = "Equipo"
	PixelUi.style_button(team_btn, 22)
	team_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	team_btn.offset_left = -260
	team_btn.offset_right = -16
	team_btn.offset_top = 152
	team_btn.offset_bottom = 208
	team_btn.pressed.connect(_toggle_team)
	root.add_child(team_btn)

	if Net.is_host:
		var save_btn := Button.new()
		save_btn.text = "Guardar"
		PixelUi.style_button(save_btn, 22)
		save_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		save_btn.offset_left = -260
		save_btn.offset_right = -16
		save_btn.offset_top = 220
		save_btn.offset_bottom = 276
		save_btn.pressed.connect(func(): Game.request_save())
		root.add_child(save_btn)

	_team_panel = PanelContainer.new()
	_team_panel.visible = false
	_team_panel.position = Vector2(12, 120)
	_team_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_team_panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 12.0))
	_team_label = Label.new()
	_team_label.add_theme_font_size_override("font_size", 20)
	_team_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_team_panel.add_child(_team_label)
	root.add_child(_team_panel)

	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_toast.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	_toast.add_theme_constant_override("outline_size", 5)
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toast.offset_left = 16
	_toast.offset_top = -120
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)

	_touch = TouchControls.new()
	root.add_child(_touch)

	var a_btn := Button.new()
	a_btn.text = "A"
	PixelUi.style_button(a_btn, 44)
	a_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	a_btn.offset_left = -216
	a_btn.offset_right = -56
	a_btn.offset_top = -216
	a_btn.offset_bottom = -56
	a_btn.pressed.connect(_on_a_pressed)
	root.add_child(a_btn)

	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	_banner.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 96
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner)

	_dialog = DialogBox.new()
	_dialog.closed.connect(_on_dialog_closed)
	root.add_child(_dialog)

	_picker = BodyPicker.new()
	_picker.visible = false
	_picker.chosen.connect(_on_body_chosen)
	root.add_child(_picker)

	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.04, 0.08)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	root.add_child(_fade)

	_build_reconnect_layer(root)


func _build_reconnect_layer(root: Control) -> void:
	_reconnect_layer = ColorRect.new()
	(_reconnect_layer as ColorRect).color = Color(0.03, 0.05, 0.12, 0.78)
	_reconnect_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reconnect_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_reconnect_layer.visible = false
	root.add_child(_reconnect_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reconnect_layer.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	_reconnect_label = Label.new()
	_reconnect_label.add_theme_font_size_override("font_size", 30)
	_reconnect_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	_reconnect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_reconnect_label)
	var cancel := Button.new()
	cancel.text = "Cancelar y salir"
	PixelUi.style_button(cancel, 26)
	cancel.custom_minimum_size = Vector2(320, 64)
	cancel.pressed.connect(func(): Net.leave(""))
	box.add_child(cancel)


func _on_reconnecting(attempt: int, max_attempts: int) -> void:
	_reconnect_layer.visible = true
	_reconnect_label.text = "Se perdió la conexión.\nReconectando… (intento %d de %d)\nTu personaje te espera." % [attempt, max_attempts]


func _on_reconnected() -> void:
	_reconnect_layer.visible = false
	_show_toast("¡Reconectado!")


func _on_saved(ok: bool) -> void:
	_show_toast("Partida guardada" if ok else "No se pudo guardar la partida")


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := _toast.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _toggle_team() -> void:
	_team_panel.visible = not _team_panel.visible
	_refresh_team()
	_team_panel.call_deferred("reset_size")


func _refresh_team() -> void:
	var lines: PackedStringArray = ["Tu equipo"]
	var me := multiplayer.get_unique_id()
	if Game.roster.has(me):
		for m in ((Game.roster[me] as Dictionary).get("team", []) as Array):
			var md: Dictionary = m
			var sp := str(md["species"])
			var shown := sp
			if BattleData.SPECIES.has(sp):
				shown = str((BattleData.SPECIES[sp] as Dictionary).get("name", sp))
			if str(md.get("nick", "")) != "":
				shown = str(md["nick"])
			lines.append("%s  Nv. %d" % [shown, int(md["level"])])
	_team_label.text = "\n".join(lines)


func _sync_roster() -> void:
	var my_id := multiplayer.get_unique_id()
	for id in Game.roster:
		if not _views.has(id):
			var info: Dictionary = Game.roster[id]
			var v := PlayerView.new()
			var body := int(info.get("body", -1))
			v.setup(id, str(info["name"]), PlayerView.color_for(int(info["color"])), id == my_id, int(info["color"]), body)
			_players_root.add_child(v)
			_views[id] = v
			_view_body[id] = body
	for id in _views.keys():
		if not Game.roster.has(id):
			_views[id].queue_free()
			_views.erase(id)
			_view_body.erase(id)
		else:
			var nb := int((Game.roster[id] as Dictionary).get("body", -1))
			if int(_view_body.get(id, -1)) != nb:
				_view_body[id] = nb
				(_views[id] as PlayerView).set_body(nb)
	# Si aun no elegi mi aspecto, se muestra el selector (una sola vez por mundo).
	if Game.roster.has(my_id) and int((Game.roster[my_id] as Dictionary).get("body", -1)) < 0 and not _picker.visible and not _picked:
		_picker.setup(int((Game.roster[my_id] as Dictionary).get("slot", 0)))
		_touch.reset()
		_picker.visible = true
	_update_status()


func _on_snapshot(snap: Dictionary) -> void:
	var me := multiplayer.get_unique_id()
	if snap.has(me):
		var mine: Array = snap[me]
		if mine.size() > 5 and int(mine[5]) != _map_idx:
			_enter_map(int(mine[5]))
	for id in snap:
		if not _views.has(id):
			continue
		var d: Array = snap[id]
		var v: PlayerView = _views[id]
		var idx := int(d[5]) if d.size() > 5 else 0
		if int(_view_map.get(id, -2)) != idx:
			# cambio de mapa (puerta): se coloca de golpe, sin deslizarse
			_view_map[id] = idx
			v.map = MapData.get_map(MapData.id_at(idx))
			v.teleport(Vector2(d[0], d[1]))
		v.visible = idx == _map_idx
		v.apply_state(Vector2(d[0], d[1]), Vector2i(int(d[2]), int(d[3])), bool(d[4]))


## Cada jugador ve solo su mapa: aqui se cambia el dibujo, los NPC y la decoracion.
func _enter_map(idx: int) -> void:
	var first := _map == null
	_map_idx = idx
	_map = MapData.get_map(MapData.id_at(idx))
	if _map == null:
		return
	if is_instance_valid(_map_view):
		remove_child(_map_view)
		_map_view.queue_free()
	_map_view = MapView.new()
	_map_view.map = _map
	add_child(_map_view)
	move_child(_map_view, 0)
	if is_instance_valid(_butterflies):
		remove_child(_butterflies)
		_butterflies.queue_free()
		_butterflies = null
	if _map.kind == "exterior":
		_butterflies = Butterflies.new()
		_butterflies.map = _map
		add_child(_butterflies)
	for v in _npc_views:
		if is_instance_valid(v):
			_players_root.remove_child(v)
			(v as Node).queue_free()
	_npc_views = []
	for n in _map.npcs:
		var nd: Dictionary = n
		var tile: Vector2i = nd["tile"]
		var nv := PlayerView.new()
		nv.setup_npc(str(nd["name"]), str(nd["sprite"]))
		nv.map = _map
		_players_root.add_child(nv)
		nv.apply_state(Vector2(tile * MapData.TILE), nd["facing"], false)
		_npc_views.append(nv)
	_dialog_npc = -1
	if is_instance_valid(_dialog):
		_dialog.close()
	if not first:
		_fade.modulate.a = 1.0
		var tw := _fade.create_tween()
		tw.tween_property(_fade, "modulate:a", 0.0, 0.30)
	_show_banner(MapDef.fill_text(_map.display_name, _slot_names()))


func _slot_names() -> Dictionary:
	var names := {"anfitrion": "Anfitrión", "invitado": "Invitado"}
	for id in Game.roster:
		var info: Dictionary = Game.roster[id]
		if int(info.get("slot", -1)) == 0:
			names["anfitrion"] = str(info["name"])
		elif int(info.get("slot", -1)) == 1:
			names["invitado"] = str(info["name"])
	return names


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	var tw := _banner.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.7)


# ---------------------------------------------------------------- interaccion

func _on_body_chosen(body: int) -> void:
	_picked = true
	_picker.visible = false
	for c in _picker.get_children():
		c.queue_free()
	Game.choose_body(body)


func _on_a_pressed() -> void:
	if is_instance_valid(_battle_view) or _picker.visible:
		return
	if _dialog.is_open():
		_dialog.advance()
	else:
		Game.request_interact()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		_on_a_pressed()
		get_viewport().set_input_as_handled()


func _on_dialog(speaker: String, text: String, face: Vector2i, npc_index: int) -> void:
	if is_instance_valid(_battle_view) or _dialog.is_open() or _picker.visible:
		return
	_touch.reset()
	if npc_index >= 0 and npc_index < _npc_views.size() and face != Vector2i.ZERO:
		(_npc_views[npc_index] as PlayerView).set_facing(face)
		_dialog_npc = npc_index
	_dialog.open(speaker, text)


func _on_dialog_closed() -> void:
	if _dialog_npc >= 0 and _dialog_npc < _npc_views.size() and _map != null:
		var nd: Dictionary = _map.npcs[_dialog_npc]
		(_npc_views[_dialog_npc] as PlayerView).set_facing(nd["facing"])
	_dialog_npc = -1


func _update_status() -> void:
	var role := "Anfitrión" if Net.is_host else "Invitado"
	var partner := "compañero conectado" if Game.partner_connected() else "esperando compañero…"
	var text := "%s · %s" % [role, partner]
	if not Game.world_name.is_empty():
		var st: Dictionary = Game.world_stats
		text = "Mundo: %s\n%s\nCombates %d · Victorias %d · Derrotas %d" % [
			Game.world_name, text, int(st.get("battles", 0)), int(st.get("wins", 0)), int(st.get("losses", 0))]
	if Net.is_host:
		var ips := Net.local_ips()
		if not ips.is_empty():
			text += "\nIP: %s  (puerto %d)" % [", ".join(ips), Net.DEFAULT_PORT]
	_status.text = text
	_status_panel.call_deferred("reset_size")


func _on_battle_started(info: Dictionary) -> void:
	if is_instance_valid(_battle_view):
		if not bool(info.get("resume", false)):
			return
		# Reconexion: la vista vieja pudo perderse turnos; se reemplaza por una con el estado actual del servidor.
		_battle_view.queue_free()
		_battle_view = null
	_touch.reset()
	_touch.set_process_input(false)
	_battle_view = BattleView.new()
	_battle_view.setup(info, Game.my_combatant)
	_battle_view.finished.connect(_on_battle_finished)
	_hud_root.add_child(_battle_view)


func _on_battle_updated(info: Dictionary) -> void:
	if is_instance_valid(_battle_view):
		_battle_view.on_update(info)


func _on_battle_aborted(reason: String) -> void:
	if is_instance_valid(_battle_view):
		_battle_view.on_abort(reason)


func _on_battle_finished() -> void:
	if is_instance_valid(_battle_view):
		_battle_view.queue_free()
	_battle_view = null
	_touch.set_process_input(true)


func _process(_delta: float) -> void:
	# Tras (re)conectar el servidor aun no conoce mi direccion: se reenvia en cuanto aparezco en el reparto.
	var my_id := multiplayer.get_unique_id()
	if _sent_for_id != my_id and _views.has(my_id):
		_sent_for_id = my_id
		_last_dir = Vector2i(99, 99)
	var blocked := is_instance_valid(_battle_view) or _dialog.is_open() or _picker.visible
	var dir := Vector2i.ZERO if blocked else _read_direction()
	if dir != _last_dir:
		_last_dir = dir
		Game.send_input(dir)

	var me := multiplayer.get_unique_id()
	if _views.has(me) and _map != null:
		var v: PlayerView = _views[me]
		var focus: Vector2 = v.position + Vector2(MapData.TILE, MapData.TILE) * 0.5
		_camera.position = _camera_target(focus)


## La camara sigue al jugador sin salirse del mapa; si el mapa es mas pequeno que la pantalla, lo centra.
## Se ajusta a la rejilla de texels (2 px de mundo) para que el pixel art no tiemble.
func _camera_target(focus: Vector2) -> Vector2:
	var view := get_viewport_rect().size / _camera.zoom
	var half := view * 0.5
	var map_px := Vector2(_map.width(), _map.height()) * float(MapData.TILE)
	var pos := Vector2.ZERO
	pos.x = map_px.x * 0.5 if map_px.x <= view.x else clampf(focus.x, half.x, map_px.x - half.x)
	pos.y = map_px.y * 0.5 if map_px.y <= view.y else clampf(focus.y, half.y, map_px.y - half.y)
	return (pos / 2.0).round() * 2.0


func _read_direction() -> Vector2i:
	if _touch != null and _touch.direction != Vector2i.ZERO:
		return _touch.direction
	var x := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	var y := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	if x != 0:
		return Vector2i(x, 0)
	return Vector2i(0, y)
