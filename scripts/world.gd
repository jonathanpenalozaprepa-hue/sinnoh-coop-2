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


func _ready() -> void:
	add_child(MapView.new())

	# Capas (z_index): mapa 0 < jugadores 1 < copas de los arboles 2 < mariposas 3
	_players_root = Node2D.new()
	_players_root.z_index = 1
	_players_root.y_sort_enabled = true
	_players_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_players_root)

	add_child(Butterflies.new())

	_camera = Camera2D.new()
	_camera.zoom = Vector2(2, 2)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = MapData.width() * MapData.TILE
	_camera.limit_bottom = MapData.height() * MapData.TILE
	add_child(_camera)
	_camera.make_current()

	_build_vignette()
	_build_hud()

	Game.roster_changed.connect(_sync_roster)
	Game.snapshot_received.connect(_on_snapshot)
	Game.battle_started.connect(_on_battle_started)
	Game.battle_updated.connect(_on_battle_updated)
	Game.battle_aborted.connect(_on_battle_aborted)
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

	_touch = TouchControls.new()
	root.add_child(_touch)


func _sync_roster() -> void:
	var my_id := multiplayer.get_unique_id()
	for id in Game.roster:
		if not _views.has(id):
			var info: Dictionary = Game.roster[id]
			var v := PlayerView.new()
			v.setup(id, str(info["name"]), PlayerView.color_for(int(info["color"])), id == my_id, int(info["color"]))
			_players_root.add_child(v)
			_views[id] = v
	for id in _views.keys():
		if not Game.roster.has(id):
			_views[id].queue_free()
			_views.erase(id)
	_update_status()


func _on_snapshot(snap: Dictionary) -> void:
	for id in snap:
		if _views.has(id):
			var d: Array = snap[id]
			var v: PlayerView = _views[id]
			v.apply_state(Vector2(d[0], d[1]), Vector2i(int(d[2]), int(d[3])), bool(d[4]))


func _update_status() -> void:
	var role := "Anfitrion" if Net.is_host else "Invitado"
	var partner := "companero conectado" if Game.partner_connected() else "esperando companero…"
	var text := "%s · %s" % [role, partner]
	if Net.is_host:
		var ips := Net.local_ips()
		if not ips.is_empty():
			text += "\nIP: %s  (puerto %d)" % [", ".join(ips), Net.DEFAULT_PORT]
	_status.text = text
	_status_panel.call_deferred("reset_size")


func _on_battle_started(info: Dictionary) -> void:
	if is_instance_valid(_battle_view):
		return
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
	var dir := Vector2i.ZERO if is_instance_valid(_battle_view) else _read_direction()
	if dir != _last_dir:
		_last_dir = dir
		Game.send_input(dir)

	var me := multiplayer.get_unique_id()
	if _views.has(me):
		var v: PlayerView = _views[me]
		# la camara se ajusta a la rejilla de texels (2 px de mundo) para que el pixel art no tiemble
		var focus: Vector2 = v.position + Vector2(MapData.TILE, MapData.TILE) * 0.5
		_camera.position = (focus / 2.0).round() * 2.0


func _read_direction() -> Vector2i:
	if _touch != null and _touch.direction != Vector2i.ZERO:
		return _touch.direction
	var x := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	var y := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	if x != 0:
		return Vector2i(x, 0)
	return Vector2i(0, y)
