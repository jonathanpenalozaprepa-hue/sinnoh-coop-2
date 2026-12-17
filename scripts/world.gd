class_name World
extends Node2D
## Vista del mundo: mapa, jugadores, camara, HUD y lectura de entrada.
## No simula nada. Envia la direccion deseada a Game y pinta lo que el servidor confirma.

var _views: Dictionary = {}     # peer_id -> PlayerView
var _players_root: Node2D
var _camera: Camera2D
var _touch: TouchControls
var _status: Label
var _hud_root: Control
var _battle_view: BattleView
var _last_dir := Vector2i.ZERO


func _ready() -> void:
	add_child(MapView.new())

	_players_root = Node2D.new()
	add_child(_players_root)

	_camera = Camera2D.new()
	_camera.zoom = Vector2(2, 2)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = MapData.width() * MapData.TILE
	_camera.limit_bottom = MapData.height() * MapData.TILE
	add_child(_camera)
	_camera.make_current()

	_build_hud()

	Game.roster_changed.connect(_sync_roster)
	Game.snapshot_received.connect(_on_snapshot)
	Game.battle_started.connect(_on_battle_started)
	Game.battle_updated.connect(_on_battle_updated)
	Game.battle_aborted.connect(_on_battle_aborted)
	_sync_roster()
	_on_snapshot(Game.last_snapshot)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_hud_root = root

	_status = Label.new()
	_status.position = Vector2(16, 12)
	_status.add_theme_font_size_override("font_size", 22)
	_status.add_theme_constant_override("outline_size", 6)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(_status)

	var leave_btn := Button.new()
	leave_btn.text = "Salir"
	leave_btn.add_theme_font_size_override("font_size", 24)
	leave_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	leave_btn.offset_left = -160
	leave_btn.offset_right = -16
	leave_btn.offset_top = 16
	leave_btn.offset_bottom = 72
	leave_btn.pressed.connect(func(): Net.leave(""))
	root.add_child(leave_btn)

	var test_btn := Button.new()
	test_btn.text = "Combate (prueba)"
	test_btn.add_theme_font_size_override("font_size", 22)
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
			v.setup(id, str(info["name"]), PlayerView.color_for(int(info["color"])), id == my_id)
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
		_camera.position = v.position + Vector2(MapData.TILE, MapData.TILE) * 0.5


func _read_direction() -> Vector2i:
	if _touch != null and _touch.direction != Vector2i.ZERO:
		return _touch.direction
	var x := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	var y := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	if x != 0:
		return Vector2i(x, 0)
	return Vector2i(0, y)
