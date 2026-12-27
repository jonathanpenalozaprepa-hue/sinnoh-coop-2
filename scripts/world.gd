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
var _team_title: Label
var _team_grid: GridContainer
var _dex_btn: Button
var _map: MapDef = null
var _map_idx := -1
var _map_view: MapView = null
var _butterflies: Butterflies = null
var _running := false               # zapatillas para correr
const KEY_USES := {"old_rod": "Usar Caña Vieja", "mapa": "Ver Mapa", "diario": "Leer Diario", "poketch": "Mirar Pokétch",
	"memo": "Pokétch: Bloc de notas", "estuche": "Mirar Estuche de accesorios"}
var _box := 0                      # caja del PC que se esta viendo
var _item_views: Array = []         # [vista, id] de los objetos a la vista del mapa
var _npc_views: Array = []          # PlayerView de los NPC del mapa actual (mismo orden que MapDef.npcs)
var _view_map: Dictionary = {}      # peer_id -> indice del mapa donde esta
var _dialog: DialogBox
var _dialog_npc := -1
var _fade: ColorRect
var _banner: Label
var _picker: BodyPicker = null
var _picked := false                # ya elegi mi aspecto (esperando que el servidor lo confirme)
var _view_body: Dictionary = {}     # peer_id -> aspecto que se esta mostrando
var _scene_seq := -1                # dialogo de escena abierto (se confirma al servidor al cerrarlo); -1 = ninguno
var _acked_seq := -1              # ultimo dialogo de escena ya cerrado
var _starter_picker: StarterPicker = null
var _objective_panel: PanelContainer
var _objective_label: Label
var _objective_shown := ""
var _gate_panel: PanelContainer
var _gate_label: Label
var _pause_layer: Control
var _flash: ColorRect
var _fade_tween: Tween = null
var _fade_until_ms := 0             # hasta cuando dura un fundido de escena (el cambio de mapa no pone otro encima)
var _banner_tween: Tween = null
var _shake_left := 0.0
var _shake_total := 0.0
var _daylight: CanvasModulate
var _menu: PanelContainer           # opciones al pulsar A mirando al companero
var _unfollow_btn: Button
var _sheet: Control                  # tienda, mochila o Pokedex
var _sheet_kind := ""
var _sheet_item := ""
var _trade_layer: Control            # pantalla de intercambio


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

	_daylight = CanvasModulate.new()
	add_child(_daylight)
	_build_vignette()
	_build_hud()

	Game.roster_changed.connect(_sync_roster)
	Game.snapshot_received.connect(_on_snapshot)
	Game.battle_started.connect(_on_battle_started)
	Game.battle_updated.connect(_on_battle_updated)
	Game.battle_aborted.connect(_on_battle_aborted)
	Game.saved.connect(_on_saved)
	Game.dialog_received.connect(_on_dialog)
	Game.story_changed.connect(_on_story_changed)
	Game.scene_say.connect(_on_scene_say)
	Game.scene_fx.connect(_on_scene_fx)
	Game.scene_pick_open.connect(_on_pick_open)
	Game.scene_pick_state.connect(_on_pick_state)
	Game.scene_pick_close.connect(_close_starter_picker)
	Game.scene_pick_denied.connect(_on_pick_denied)
	Game.scene_reset.connect(_on_scene_reset)
	Game.gate_wait_changed.connect(_on_gate_wait)
	Game.player_menu.connect(_open_player_menu)
	Game.trade_updated.connect(_on_trade)
	Game.duel_offer.connect(_on_duel_offer)
	Game.follow_changed.connect(_on_follow_changed)
	Game.notice.connect(_show_toast)
	Game.shop_open.connect(func(): _open_sheet("tienda"))
	Game.pc_open.connect(func(): _open_sheet("pc"))
	Game.roster_changed.connect(_refresh_sheet)
	Game.roster_changed.connect(_build_items)
	Net.reconnecting.connect(_on_reconnecting)
	Net.reconnected.connect(_on_reconnected)
	_sync_roster()
	_on_snapshot(Game.last_snapshot)
	_on_story_changed()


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

	var offset := 356
	for entry in [["Mochila", "mochila"], ["Pokédex", "pokedex"]]:
		var extra := Button.new()
		extra.text = entry[0]
		PixelUi.style_button(extra, 22)
		extra.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		extra.offset_left = -260
		extra.offset_right = -16
		extra.offset_top = offset
		extra.offset_bottom = offset + 56
		extra.pressed.connect(_open_sheet.bind(entry[1]))
		root.add_child(extra)
		if entry[1] == "pokedex":
			_dex_btn = extra
			extra.visible = false       # aparece cuando Serbal la entrega
		offset += 68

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

	_unfollow_btn = Button.new()
	_unfollow_btn.text = "Dejar de seguir"
	PixelUi.style_button(_unfollow_btn, 22)
	_unfollow_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_unfollow_btn.offset_left = -260
	_unfollow_btn.offset_right = -16
	_unfollow_btn.offset_top = 288
	_unfollow_btn.offset_bottom = 344
	_unfollow_btn.visible = false
	_unfollow_btn.pressed.connect(func(): Game.request_follow(false))
	root.add_child(_unfollow_btn)

	_team_panel = PanelContainer.new()
	_team_panel.visible = false
	_team_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_team_panel.offset_left = 12
	_team_panel.offset_top = 12
	_team_panel.offset_right = -276     # deja libres los botones de la derecha
	_team_panel.offset_bottom = -12
	_team_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_team_panel.add_theme_stylebox_override("panel", BattleUi.flat(Color(0.05, 0.07, 0.15, 0.98), Color(0.91, 0.72, 0.34), 3, 10))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	var team_box := VBoxContainer.new()
	team_box.add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	_team_title = _team_text("", 22, Color(0.98, 0.93, 0.78))
	_team_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_team_title)
	var close := Button.new()
	close.text = "Cerrar"
	PixelUi.style_button(close, 20)
	close.pressed.connect(_toggle_team)
	header.add_child(close)
	team_box.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_team_grid = GridContainer.new()
	_team_grid.columns = 2
	_team_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_grid.add_theme_constant_override("h_separation", 10)
	_team_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_team_grid)
	team_box.add_child(scroll)
	margin.add_child(team_box)
	_team_panel.add_child(margin)
	root.add_child(_team_panel)
	_team_panel.visibility_changed.connect(func():
		# con el equipo abierto la cruceta no se ve ni mueve al personaje
		_touch.reset()
		_touch.visible = not _team_panel.visible
		_touch.set_process_input(not _team_panel.visible))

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

	var run_btn := Button.new()
	run_btn.text = "Correr"
	run_btn.toggle_mode = true
	PixelUi.style_button(run_btn, 22)
	run_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	run_btn.offset_left = -352
	run_btn.offset_right = -232
	run_btn.offset_top = -136
	run_btn.offset_bottom = -64
	run_btn.toggled.connect(func(on: bool):
		_running = on
		run_btn.text = "Corriendo" if on else "Correr"
		Sfx.play("run_on" if on else "run_off")
		Game.request_run(on))
	root.add_child(run_btn)

	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	_banner.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	var obj := _note_panel(root, 21, false, -24.0)
	_objective_panel = obj[0]
	_objective_label = obj[1]
	var gate := _note_panel(root, 26, false, -24.0)      # abajo, donde va el objetivo (que se oculta mientras se espera)
	_gate_panel = gate[0]
	_gate_label = gate[1]

	_pause_layer = ColorRect.new()
	(_pause_layer as ColorRect).color = Color(0.03, 0.05, 0.12, 0.62)
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_layer.visible = false
	root.add_child(_pause_layer)
	var pause_label := Label.new()
	pause_label.text = "Tu compañero perdió la conexión.\nLa aventura sigue en cuanto vuelva."
	pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_label.add_theme_font_size_override("font_size", 30)
	pause_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	pause_label.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	pause_label.add_theme_constant_override("outline_size", 6)
	pause_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_layer.add_child(pause_label)

	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.04, 0.08)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	root.add_child(_fade)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	root.add_child(_flash)

	_build_reconnect_layer(root)


## Cuadro de texto centrado (objetivo, aviso de espera). Devuelve [panel, etiqueta].
func _note_panel(root: Control, font_size: int, at_top: bool, offset: float) -> Array:
	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 12.0))
	panel.visible = false
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.20))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(520, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if at_top:
		panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		panel.offset_top = offset
	else:
		panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_top = offset
		panel.offset_bottom = offset
	root.add_child(panel)
	return [panel, label]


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
	Sfx.play("open" if _team_panel.visible else "close")
	if _team_panel.visible:
		_team_panel.move_to_front()
		_refresh_team()


func _refresh_team() -> void:
	for c in _team_grid.get_children():
		c.hide()
		c.queue_free()
	var me := multiplayer.get_unique_id()
	_team_title.text = "Tu equipo"
	if not Game.roster.has(me):
		return
	var info: Dictionary = Game.roster[me]
	var team: Array = info.get("team", [])
	if (info.get("keys", []) as Array).has("pokedex") or int(info.get("balls", 0)) > 0:
		_team_title.text += "   ·   Poké Balls: %d" % int(info.get("balls", 0))
	if bool(info.get("badge", false)):
		_team_title.text += "   ·   Medalla Lignito"
	if team.is_empty():
		_team_title.text = "Aún no tienes Pokémon"
	for i in team.size():
		_team_grid.add_child(_team_card(i, team[i]))


func _team_text(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## Una ficha por Pokemon: nombre y boton, tipos, barra de PS y, mas apagado, el resto.
func _team_card(i: int, md: Dictionary) -> Control:
	var sp := str(md["species"])
	var data: Dictionary = BattleData.SPECIES.get(sp, {})
	var shown := str(md.get("nick", ""))
	if shown == "":
		shown = str(data.get("name", sp))
	var full := WorldSave.max_hp(md)
	var hp := int(md.get("hp", full))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := BattleUi.flat(Color(0.16, 0.21, 0.42) if i == 0 else Color(0.12, 0.15, 0.29),
		Color(0.91, 0.72, 0.34) if i == 0 else Color(0.38, 0.45, 0.70), 3 if i == 0 else 2, 10)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_PASS
	var name_label := _team_text("%s  Nv. %d" % [shown, int(md["level"])], 22, Color(1.0, 0.84, 0.42))
	top.add_child(name_label)
	var types := HBoxContainer.new()
	types.mouse_filter = Control.MOUSE_FILTER_PASS
	types.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	types.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(types)
	if i == 0:
		top.add_child(_team_text("Primero", 17, Color(1.0, 0.84, 0.42)))
	else:
		var b := Button.new()
		b.text = "Al frente"
		PixelUi.style_button(b, 17)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func(): Game.request_set_lead(i))
		top.add_child(b)
	box.add_child(top)

	for t in data.get("types", []):
		types.add_child(BattleUi.pill(BattleUi.type_name(str(t)), BattleUi.type_color(str(t)), 14))
	var status := str(md.get("status", "")).to_upper()
	if hp <= 0:
		status = "DEBILITADO"
	if status != "":
		types.add_child(BattleUi.pill(status, Color(0.72, 0.24, 0.24), 14))

	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_PASS
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = full
	bar.value = hp
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	var fill := Color(0.35, 0.82, 0.42) if hp * 2 > full else (Color(0.95, 0.76, 0.25) if hp * 5 > full else Color(0.92, 0.32, 0.30))
	bar.add_theme_stylebox_override("background", BattleUi.flat(Color(0.03, 0.04, 0.09), Color(0, 0, 0, 0), 0, 6))
	bar.add_theme_stylebox_override("fill", BattleUi.flat(fill, Color(0, 0, 0, 0), 0, 6))
	hp_row.add_child(bar)
	hp_row.add_child(_team_text("PS %d/%d" % [hp, full], 18, Color.WHITE))
	box.add_child(hp_row)

	box.add_child(HSeparator.new())
	var extra := "Amistad: %d" % WorldSave.friendship(md)
	if str(md.get("item", "")) != "":
		extra += "     Lleva: %s" % ItemData.item_name(str(md["item"]))
	box.add_child(_team_text(extra, 16, Color(0.80, 0.85, 0.95)))
	var ab := BattleData.ability_of(sp, int(md.get("ab", 0)))
	if ab != "":
		box.add_child(_team_text(BattleData.ability_name(ab), 16, Color(0.55, 0.85, 0.95)))
		var desc := _team_text(str(DexData.ABILITIES[ab]["desc"]), 14, Color(0.62, 0.67, 0.80))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(100, 0)
		box.add_child(desc)
	return card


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
	if _team_panel.visible:
		_refresh_team()
	_dex_btn.visible = Game.roster.has(my_id) and ((Game.roster[my_id] as Dictionary).get("keys", []) as Array).has("pokedex")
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
	_apply_npc_visibility()
	_build_items()
	_dialog_npc = -1
	if is_instance_valid(_dialog) and _scene_seq < 0:
		_dialog.close()        # un dialogo de escena no se cierra por cambiar de mapa
	Sfx.map_entered(_map, first)
	if not first and Time.get_ticks_msec() >= _fade_until_ms:
		_do_fade(0.0, 0.30)
	if not Game.scene_active:
		_show_banner(MapDef.fill_text(_map.display_name, _slot_names()))


## Objetos del suelo que yo aun no he recogido (los ocultos no se dibujan).
func _build_items() -> void:
	for v in _item_views:
		if is_instance_valid(v):
			_players_root.remove_child(v)
			(v as Node).queue_free()
	_item_views = []
	var me := multiplayer.get_unique_id()
	if _map == null or not Game.roster.has(me):
		return
	var taken: Array = (Game.roster[me] as Dictionary).get("taken", [])
	for y in _map.height():
		for x in _map.width():
			var cell := Vector2i(x, y)
			if not WorldSave.is_rock(_map.id, cell) or taken.has(WorldSave.rock_id(_map.id, cell)):
				continue
			var rock := PlayerView.new()
			rock.setup_npc("", "rock")
			rock.map = _map
			_players_root.add_child(rock)
			rock.apply_state(Vector2(cell * MapData.TILE), Vector2i.DOWN, false)
			_item_views.append(rock)
	for g in WorldItems.GROUND:
		if str(g["map"]) != _map.id or bool(g["hidden"]) or taken.has(str(g["id"])):
			continue
		var view := PlayerView.new()
		view.setup_npc("", "ball")
		view.map = _map
		_players_root.add_child(view)
		view.apply_state(Vector2(Vector2i(int(g["tile"][0]), int(g["tile"][1])) * MapData.TILE), Vector2i.DOWN, false)
		_item_views.append(view)


func _story_ctx() -> Dictionary:
	return {"step": Game.story_step, "flags": Game.story_flags}


## Muestra u oculta a los personajes del mapa segun el paso de la historia y las marcas activas.
func _apply_npc_visibility() -> void:
	if _map == null:
		return
	var ctx := _story_ctx()
	for i in _npc_views.size():
		if is_instance_valid(_npc_views[i]):
			(_npc_views[i] as PlayerView).visible = _map.npc_visible(i, ctx)


func _slot_names() -> Dictionary:
	var names := {"anfitrion": "Anfitrión", "invitado": "Invitado"}
	for id in Game.roster:
		var info: Dictionary = Game.roster[id]
		if int(info.get("slot", -1)) == 0:
			names["anfitrion"] = str(info["name"])
		elif int(info.get("slot", -1)) == 1:
			names["invitado"] = str(info["name"])
	return names


func _show_banner(text: String, hold: float = 1.6) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.7)


## Pantalla negra y luego se aclara. `hold`: segundos que se queda negra.
func _do_fade(hold: float, out: float) -> void:
	_fade.modulate.a = 1.0
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = _fade.create_tween()
	if hold > 0.0:
		_fade_tween.tween_interval(hold)
	_fade_tween.tween_property(_fade, "modulate:a", 0.0, out)


# ---------------------------------------------------------------- tienda, mochila y Pokedex

func _open_sheet(kind: String) -> void:
	if is_instance_valid(_battle_view) or _dialog.is_open() or Game.scene_active:
		return
	var same := is_instance_valid(_sheet) and _sheet_kind == kind
	_close_sheet()
	if same and kind != "tienda" and kind != "pc":
		Sfx.play("close")
		return
	if kind != "tienda" and kind != "pc":
		Sfx.play("open")
	_touch.reset()
	_sheet_kind = kind
	_sheet_item = ""
	_sheet = PanelContainer.new()
	_sheet.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 14.0))
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_root.add_child(_sheet)
	_refresh_sheet()


func _close_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null


func _sheet_button(box: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 48)
	PixelUi.style_button(b, 20)
	b.pressed.connect(action)
	box.add_child(b)


func _refresh_sheet() -> void:
	var me := multiplayer.get_unique_id()
	if not is_instance_valid(_sheet) or not Game.roster.has(me) or _sheet_kind == "memo":
		return
	for c in _sheet.get_children():
		c.hide()
		c.queue_free()
	var info: Dictionary = Game.roster[me]
	var bag: Dictionary = info.get("bag", {})
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(470, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	if _sheet_kind != "aprender":
		_sheet_button(box, "Cerrar", _close_sheet)
	match _sheet_kind:
		"aprender":
			var pending := _pending_learn()
			if pending.is_empty():
				_close_sheet()
				return
			var index := int(pending[0])
			var mon: Dictionary = (info.get("team", []) as Array)[index]
			var new_id := str(pending[1])
			var new_move: Dictionary = BattleData.MOVES[new_id]
			title.text = "%s quiere aprender %s.\n¿Qué ataque olvida?" % [BattleData.species_name(str(mon["species"])), str(new_move["name"])]
			var detail := Label.new()
			detail.text = "Nuevo: " + _move_text(new_id)
			box.add_child(detail)
			var moves: Array = mon.get("moves", [])
			for i in moves.size():
				_sheet_button(box, "Olvidar " + _move_text(str(moves[i])), Game.request_learn.bind(index, new_id, i))
			_sheet_button(box, "No aprender %s" % str(new_move["name"]), Game.request_learn.bind(index, new_id, -1))
		"pc":
			var boxes: Array = info.get("boxes", [])
			var stored: Array = boxes[_box] if _box < boxes.size() else []
			var team: Array = info.get("team", [])
			title.text = "PC · Caja %d de %d (%d/%d)" % [_box + 1, WorldSave.BOXES, stored.size(), WorldSave.BOX_SIZE]
			_sheet_button(box, "Caja anterior", _change_box.bind(-1))
			_sheet_button(box, "Caja siguiente", _change_box.bind(1))
			for i in team.size():
				_sheet_button(box, "Dejar %s  Nv. %d" % [BattleData.species_name(str(team[i]["species"])), int(team[i]["level"])],
					Game.request_pc.bind(true, i, _box))
			for i in stored.size():
				_sheet_button(box, "Sacar %s  Nv. %d" % [BattleData.species_name(str(stored[i]["species"])), int(stored[i]["level"])],
					Game.request_pc.bind(false, _box, i))
		"tienda":
			var badge := bool(info.get("badge", false))
			var here := _map.id if _map != null else ""
			title.text = "Tienda · Dinero %d" % int(info.get("money", 0))
			for id in ItemData.shop_stock(here, badge):
				var owned := int(info.get("balls", 0)) if id == "ball" else int(bag.get(id, 0))
				_sheet_button(box, "%s  %d  (tienes %d)" % [ItemData.item_name(id), int(ItemData.ITEMS[id]["price"]), owned],
					Game.request_buy.bind(id))
			for id in bag:
				var value := int(ItemData.info(str(id)).get("sell", 0))
				if int(bag[id]) > 0 and value > 0:
					_sheet_button(box, "Vender %s por %d  (tienes %d)" % [ItemData.item_name(str(id)), value, int(bag[id])],
						Game.request_item.bind("sell", str(id), 0))
		"mochila":
			title.text = "Mochila · Dinero %d" % int(info.get("money", 0))
			var team: Array = info.get("team", [])
			if _sheet_item == "":
				for id in bag:
					if int(bag[id]) > 0:
						_sheet_button(box, "%s x%d" % [ItemData.item_name(str(id)), int(bag[id])], _select_item.bind(str(id)))
				for k in info.get("keys", []):
					if str(k) == "golpe_roca":
						_sheet_button(box, str(ItemData.item_name("hm06")), _select_item.bind("hm06"))
					if KEY_USES.has(str(k)):
						_sheet_button(box, str(KEY_USES[k]), _use_key.bind(str(k)))
				for i in team.size():
					var held := str((team[i] as Dictionary).get("item", ""))
					if held != "":
						_sheet_button(box, "Quitar %s a %s" % [ItemData.item_name(held), BattleData.species_name(str(team[i]["species"]))],
							Game.request_item.bind("take", "", i))
				var extra := Label.new()
				var keys: PackedStringArray = []
				for k in info.get("keys", []):
					keys.append(str(ItemData.KEY_ITEMS.get(k, k)))
				extra.text = "Poké Balls: %d\nObjetos clave: %s\nMedallas: %s" % [int(info.get("balls", 0)),
					", ".join(keys) if not keys.is_empty() else "ninguno", "Lignito" if info.get("badge", false) else "ninguna"]
				extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				extra.custom_minimum_size = Vector2(440, 0)
				box.add_child(extra)
			else:
				title.text = "%s\n%s" % [ItemData.item_name(_sheet_item), str(ItemData.info(_sheet_item).get("desc", ""))]
				title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				title.custom_minimum_size = Vector2(440, 0)
				_sheet_button(box, "Atrás", _select_item.bind(""))
				var d := ItemData.info(_sheet_item)
				if d.has("repel") or d.has("escape"):
					_sheet_button(box, "Usar", _field.bind(_sheet_item))
				var machine := DexData.MACHINES.has(_sheet_item)
				for i in team.size():
					if machine:
						if WorldSave.can_learn(team[i], _sheet_item):
							var known := WorldSave.known_moves(team[i])
							var who := BattleData.species_name(str(team[i]["species"]))
							if known.size() < 4:
								_sheet_button(box, "Enseñar a %s" % who, _teach.bind(i, -1))
							else:
								for f in known.size():
									_sheet_button(box, "%s: olvidar %s" % [who, str(DexData.MOVES[known[f]]["name"])], _teach.bind(i, f))
						continue
					var name_text := BattleData.species_name(str(team[i]["species"]))
					if d.has("ppup"):
						var moves: Array = WorldSave.known_moves(team[i])
						for f in moves.size():
							_sheet_button(box, "%s: %s  PP %d" % [name_text, str(DexData.MOVES[moves[f]]["name"]),
								WorldSave.max_pp(team[i], str(moves[f]))], _pp_up.bind(i, f))
					var full := WorldSave.max_hp(team[i])
					if ItemData.is_medicine(_sheet_item):
						_sheet_button(box, "Usar en %s  PS %d/%d" % [name_text, int(team[i].get("hp", full)), full], _use_on.bind(i))
					_sheet_button(box, "Dar a %s" % name_text, _give.bind(i))
		"pokedex":
			var seen: Array = info.get("seen", [])
			var caught: Array = info.get("caught", [])
			if not (info.get("keys", []) as Array).has("pokedex"):
				title.text = "Todavía no tienes la Pokédex"
				return
			title.text = "Pokédex · Vistos %d · Atrapados %d" % [seen.size(), caught.size()]
			for sp in BattleData.species_ids():
				if seen.has(sp) or caught.has(sp):
					var row := Label.new()
					var types: PackedStringArray = []
					for t in BattleData.SPECIES[sp]["types"]:
						types.append(BattleUi.type_name(str(t)))
					row.text = "%03d %s · %s%s" % [int(BattleData.SPECIES[sp]["dex"]), BattleData.species_name(sp), "/".join(types),
						" · atrapado" if caught.has(sp) else ""]
					box.add_child(row)


func _select_item(id: String) -> void:
	_sheet_item = id
	_refresh_sheet()


func _use_on(index: int) -> void:
	var id := _sheet_item
	_sheet_item = ""
	Game.request_use_item(id, index)
	_refresh_sheet()


func _pp_up(index: int, move: int) -> void:
	_sheet_item = ""
	Game.request_item("ppup", "pp_up", index + 10 * move)
	_refresh_sheet()


func _teach(index: int, forget: int) -> void:
	var id := _sheet_item
	_sheet_item = ""
	Game.request_item("teach", id, index + 10 * (forget + 1))
	_refresh_sheet()


func _give(index: int) -> void:
	var id := _sheet_item
	_sheet_item = ""
	Game.request_item("give", id, index)
	_refresh_sheet()


func _field(id: String) -> void:
	_sheet_item = ""
	_close_sheet()
	Game.request_item("field", id, 0)


func _use_key(key: String) -> void:
	if key == "old_rod":
		_field(key)
		return
	_close_sheet()
	_touch.reset()
	if key == "memo":
		_open_memo()
		return
	var me := multiplayer.get_unique_id()
	var info: Dictionary = Game.roster.get(me, {})
	var lines: PackedStringArray = []
	match key:
		"mapa":
			lines.append("Pueblo Brisa - Ruta 201 - Pueblo Arena\nPueblo Arena - Ruta 202 - Ciudad Jubileo\nCiudad Jubileo - Ruta 203 - Puerta Pirita - Ciudad Pirita")
			lines.append("Estás en: %s" % MapDef.fill_text(_map.display_name, _slot_names()))
		"diario":
			lines.append("Objetivo: %s" % StoryData.objective_for(Game.story_step))
			lines.append("Pokémon atrapados: %d\nMedallas: %s" % [(info.get("caught", []) as Array).size(), "Lignito" if info.get("badge", false) else "ninguna"])
		"estuche":
			lines.append("Aquí se guardan los accesorios de tus Pokémon.\nTodavía no tienes ninguno.")
		"poketch":
			lines.append("%s\nPasos: %d" % [DayClock.label(Game.clock), int(info.get("steps", 0))])
			for m in info.get("team", []):
				var full := WorldSave.max_hp(m)
				lines.append("%s: PS %d/%d" % [BattleData.species_name(str(m["species"])), int(m.get("hp", full)), full])
	_dialog_npc = -1
	_dialog.open(str(ItemData.KEY_ITEMS[key]), "\n".join(lines))


func _open_memo() -> void:
	var pad := MemoPad.new()
	pad.setup(_close_sheet)
	pad.set_anchors_preset(Control.PRESET_CENTER)
	pad.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pad.grow_vertical = Control.GROW_DIRECTION_BOTH
	_sheet = pad
	_sheet_kind = "memo"
	_hud_root.add_child(pad)


## [posicion en el equipo, ataque] del primer ataque pendiente, o [].
func _pending_learn() -> Array:
	var me := multiplayer.get_unique_id()
	if not Game.roster.has(me):
		return []
	var team: Array = (Game.roster[me] as Dictionary).get("team", [])
	for i in team.size():
		var pending: Array = (team[i] as Dictionary).get("learn", [])
		if not pending.is_empty():
			return [i, str(pending[0])]
	return []


func _move_text(id: String) -> String:
	var mv: Dictionary = BattleData.MOVES[id]
	return "%s (%s, Pot %s, PP %d)" % [str(mv["name"]), BattleUi.type_name(str(mv["type"])),
		"—" if int(mv["power"]) <= 0 else str(int(mv["power"])), int(mv["pp"])]


func _change_box(step: int) -> void:
	_box = posmod(_box + step, WorldSave.BOXES)
	_refresh_sheet()


# ---------------------------------------------------------------- interaccion

func _open_player_menu(partner: String) -> void:
	_close_player_menu()
	if is_instance_valid(_battle_view) or _dialog.is_open() or Game.scene_active:
		return
	_touch.reset()
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 14.0))
	_menu.set_anchors_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_menu.add_child(box)
	_fill_menu(box, partner, ["Seguir", "Intercambiar", "Luchar", "Cancelar"])
	_hud_root.add_child(_menu)


func _fill_menu(box: VBoxContainer, heading: String, options: Array) -> void:
	var title := Label.new()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	for option in options:
		var b := Button.new()
		b.text = option
		b.custom_minimum_size = Vector2(280, 60)
		PixelUi.style_button(b, 24)
		b.pressed.connect(_on_menu_option.bind(option))
		box.add_child(b)


func _new_menu(heading: String, options: Array) -> void:
	_close_player_menu()
	_open_player_menu(heading)
	var box := _menu.get_child(0) as VBoxContainer
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	_fill_menu(box, heading, options)


func _on_duel_offer(partner: String, doubles: bool) -> void:
	if is_instance_valid(_battle_view) or _dialog.is_open() or Game.scene_active:
		Game.answer_duel(false)
		return
	_close_sheet()
	_team_panel.visible = false
	_open_player_menu(partner)
	_new_menu("%s te reta (%s)" % [partner, "dobles" if doubles else "individual"], ["Aceptar", "Rechazar"])


func _on_menu_option(option: String) -> void:
	_close_player_menu()
	if option == "Seguir":
		Game.request_follow(true)
	elif option == "Intercambiar":
		Game.request_trade()
	elif option == "Luchar":
		_open_player_menu("")
		_new_menu("Tipo de combate", ["Individual", "Dobles", "Cancelar"])
	elif option == "Individual" or option == "Dobles":
		Game.request_duel(option == "Dobles")
	elif option == "Aceptar" or option == "Rechazar":
		Game.answer_duel(option == "Aceptar")


func _close_player_menu() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null


func _on_trade(state: Dictionary) -> void:
	if is_instance_valid(_trade_layer):
		_trade_layer.queue_free()
	_trade_layer = null
	var me := multiplayer.get_unique_id()
	if state.is_empty() or not Game.roster.has(me):
		return
	_close_player_menu()
	_close_sheet()
	_team_panel.visible = false
	_touch.reset()
	_trade_layer = ColorRect.new()
	(_trade_layer as ColorRect).color = Color(0, 0, 0, 0.55)     # tapa el resto de botones
	_trade_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.add_child(_trade_layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trade_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 14.0))
	center.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	panel.add_child(columns)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for box in [left, right]:
		box.add_theme_constant_override("separation", 8)
		columns.add_child(box)
	_trade_label(left, "Elige tu Pokémon")
	var team: Array = (Game.roster[me] as Dictionary).get("team", [])
	var mine := int(state["mine"])
	for i in team.size():
		_sheet_button(left, ("> " if i == mine else "") + _trade_text(team[i]), Game.offer_trade.bind(i))
	_trade_label(right, "Intercambio con %s" % str(state["partner"]))
	_trade_label(right, "Das: %s" % (_trade_text(team[mine]) if mine >= 0 and mine < team.size() else "—"))
	var theirs: Dictionary = state["theirs"]
	_trade_label(right, "Recibes: %s" % ("—" if theirs.is_empty() else _trade_text(theirs)))
	if bool(state["ok"]):
		_trade_label(right, "Esperando a tu compañero…")
	else:
		if bool(state["their_ok"]):
			_trade_label(right, "Tu compañero ya aceptó")
		if mine >= 0 and not theirs.is_empty():
			_sheet_button(right, "Aceptar", Game.accept_trade)
	_sheet_button(right, "Cancelar", Game.cancel_trade)


func _trade_label(box: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	box.add_child(l)


func _trade_text(m: Dictionary) -> String:
	var text := "%s Nv. %d" % [BattleData.species_name(str(m["species"])), int(m["level"])]
	if str(m.get("item", "")) != "":
		text += " (%s)" % ItemData.item_name(str(m["item"]))
	return text


func _on_follow_changed() -> void:
	var mine := Game.follower == multiplayer.get_unique_id()
	_unfollow_btn.visible = mine
	if mine:
		_touch.reset()
		_show_toast("Ahora sigues a %s" % _partner_name())

func _on_body_chosen(body: int) -> void:
	_picked = true
	_picker.visible = false
	for c in _picker.get_children():
		c.queue_free()
	Game.choose_body(body)


func _on_a_pressed() -> void:
	if is_instance_valid(_battle_view) or _picker.visible or is_instance_valid(_starter_picker):
		return
	if is_instance_valid(_menu) or is_instance_valid(_sheet):
		return
	if _dialog.is_open():
		_dialog.advance()
	elif not Game.scene_active:
		Game.request_interact()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		_on_a_pressed()
		get_viewport().set_input_as_handled()


func _on_dialog(speaker: String, text: String, face: Vector2i, npc_index: int) -> void:
	_team_panel.visible = false
	if is_instance_valid(_battle_view) or _dialog.is_open() or _picker.visible or is_instance_valid(_starter_picker):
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
	if _scene_seq >= 0:
		var seq := _scene_seq
		_scene_seq = -1
		_acked_seq = seq
		Game.scene_ack(seq)        # el servidor sigue con la escena cuando los dos cierran el dialogo


# ---------------------------------------------------------------- escenas de la historia

## Un dialogo de la escena. Al cerrarlo se confirma al servidor; si el texto no tiene paginas se confirma en el acto.
func _on_scene_say(seq: int, speaker: String, text: String) -> void:
	_team_panel.visible = false
	if is_instance_valid(_battle_view) or (seq == _scene_seq and _dialog.is_open()):
		return                     # el servidor lo repetira si todavia no se pudo mostrar
	if seq == _acked_seq:
		Game.scene_ack(seq)        # la confirmacion anterior no llego
		return
	_touch.reset()
	if _dialog.is_open():
		_scene_seq = -1            # sustituye a un cartel o NPC abierto: ese no se confirma
		_dialog.close()
	_dialog_npc = -1
	_scene_seq = seq
	_dialog.open(speaker, text)
	if not _dialog.is_open():
		_scene_seq = -1
		Game.scene_ack(seq)


func _on_scene_fx(fx_name: String, text: String, sec: float) -> void:
	match fx_name:
		"banner":
			_show_banner(text, maxf(sec - 0.7, 0.6))
		"flash":
			_flash.modulate.a = 0.9
			var tw := _flash.create_tween()
			tw.tween_property(_flash, "modulate:a", 0.0, maxf(sec, 0.2))
		"shake":
			_shake_total = maxf(sec, 0.2)
			_shake_left = _shake_total
		"fade":
			_fade_until_ms = Time.get_ticks_msec() + int(sec * 1000.0)
			_do_fade(sec * 0.45, sec * 0.55)


func _on_story_changed() -> void:
	_apply_npc_visibility()
	_pause_layer.visible = Game.scene_paused
	if Game.scene_active:
		_touch.reset()
	_update_objective()


## El servidor cancela lo que estaba abierto de la escena (alguien se cayo o la escena se reanuda).
func _on_scene_reset() -> void:
	_close_sheet()
	_close_player_menu()
	_scene_seq = -1
	if _dialog.is_open():
		_dialog.close()
	_close_starter_picker()


func _on_gate_wait(waiting: bool) -> void:
	_gate_panel.visible = waiting
	if waiting:
		_gate_label.text = "Esperando a %s…\nLos dos deben estar aquí para continuar." % _partner_name()
		_gate_panel.call_deferred("reset_size")
	_update_objective()


func _partner_name() -> String:
	var names := _slot_names()
	return str(names["invitado"] if Game.my_slot() == 0 else names["anfitrion"])


func _on_pick_open(picks: Array) -> void:
	if is_instance_valid(_starter_picker):
		_starter_picker.set_picks(picks)
		return
	_close_starter_picker()
	if _dialog.is_open():
		_scene_seq = -1
		_dialog.close()
	_touch.reset()
	_starter_picker = StarterPicker.new()
	_hud_root.add_child(_starter_picker)
	_hud_root.move_child(_starter_picker, _fade.get_index())      # por debajo del fundido y de los avisos de conexion
	_starter_picker.setup(maxi(Game.my_slot(), 0), _partner_name(), picks)
	_starter_picker.picked.connect(func(species: String): Game.submit_pick(species))
	_starter_picker.leave_requested.connect(func(): Net.leave(""))
	_update_objective()


func _on_pick_state(picks: Array) -> void:
	if is_instance_valid(_starter_picker):
		_starter_picker.set_picks(picks)


func _on_pick_denied(reason: String) -> void:
	if is_instance_valid(_starter_picker):
		_starter_picker.denied(reason)


func _close_starter_picker() -> void:
	if is_instance_valid(_starter_picker):
		_starter_picker.queue_free()
	_starter_picker = null
	_update_objective()


## Objetivo actual en un cuadro abajo al centro; se oculta durante escenas, dialogos y combates.
func _update_objective() -> void:
	_update_status()
	var free := not Game.scene_active and not Game.gate_waiting and not _dialog.is_open() \
		and not is_instance_valid(_battle_view) and not _picker.visible and not is_instance_valid(_starter_picker)
	var text := StoryData.objective_for(Game.story_step) if free else ""
	if text == _objective_shown:
		return
	_objective_shown = text
	_objective_label.text = "Objetivo: %s" % text if text != "" else ""
	_objective_panel.visible = text != ""
	_objective_panel.call_deferred("reset_size")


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
	text += "\n" + DayClock.label(Game.clock)
	text += "\n%s · paso %d%s" % [Game.VERSION, Game.story_step, (" · escena en pausa" if Game.scene_paused else " · en escena") if Game.scene_active else ""]
	if not Game.scene_active and Game.story_step == StoryData.INTRO and Game.partner_connected():
		for id in Game.roster:
			if int((Game.roster[id] as Dictionary).get("body", -1)) < 0:
				text += "\nFalta que %s elija personaje" % str((Game.roster[id] as Dictionary).get("name", ""))
	if _status.text == text:
		return
	_status.text = text
	_status_panel.call_deferred("reset_size")


func _on_battle_started(info: Dictionary) -> void:
	if is_instance_valid(_battle_view):
		if not bool(info.get("resume", false)):
			return
		# Reconexion: la vista vieja pudo perderse turnos; se reemplaza por una con el estado actual del servidor.
		_battle_view.queue_free()
		_battle_view = null
	_close_player_menu()
	_close_sheet()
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
	Game.notify_battle_closed()        # una escena de la historia sigue cuando los dos cierran el combate


func _process(delta: float) -> void:
	_daylight.color = DayClock.tint(Game.clock) if _map != null and _map.kind == "exterior" else Color.WHITE
	# Tras (re)conectar el servidor aun no conoce mi direccion: se reenvia en cuanto aparezco en el reparto.
	var my_id := multiplayer.get_unique_id()
	if _sent_for_id != my_id and _views.has(my_id):
		_sent_for_id = my_id
		_last_dir = Vector2i(99, 99)
		Game.request_run(_running)
	var blocked := is_instance_valid(_battle_view) or _dialog.is_open() or _picker.visible \
		or is_instance_valid(_starter_picker) or is_instance_valid(_menu) or is_instance_valid(_sheet) or Game.scene_active
	if not blocked and _pending_learn().size() > 0:
		_open_sheet("aprender")
		blocked = true
	var dir := Vector2i.ZERO if blocked else _read_direction()
	if dir != _last_dir:
		_last_dir = dir
		Game.send_input(dir)

	var me := multiplayer.get_unique_id()
	if _views.has(me) and _map != null:
		var v: PlayerView = _views[me]
		var focus: Vector2 = v.position + Vector2(MapData.TILE, MapData.TILE) * 0.5
		_camera.position = _camera_target(focus)
		Sfx.world_tick(delta, _map, v, dir, blocked, DayClock.tint(Game.clock).get_luminance() < 0.7)
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		var k := _shake_left / maxf(_shake_total, 0.01)
		_camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 5.0 * k
	elif _camera.offset != Vector2.ZERO:
		_camera.offset = Vector2.ZERO
	_update_objective()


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
