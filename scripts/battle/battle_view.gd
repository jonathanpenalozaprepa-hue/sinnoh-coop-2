class_name BattleView
extends Control
## Pantalla de combate 2v2 (cliente). No calcula nada: muestra el estado que envia el servidor,
## envia la eleccion del jugador y reproduce el registro de eventos del turno.

signal finished

const EVENT_SECONDS := 0.9       # debe coincidir con Game.EVENT_SECONDS

var _mons: Array = []
var _hp: Array = []
var _my_idx := -1
var _turn := 1
var _deadline_total := 45.0

var _cards: Array = []           # StatusCard por indice de combatiente
var _sprites: Array = []         # CreatureSprite por indice de combatiente
var _queue: Array = []
var _running := false
var _busy := false               # true SOLO mientras se reproducen eventos
var _chosen := false
var _over := false
var _pending_slot := -1
var _time_left := 0.0
var _counting := false
var _resume := false             # true si el jugador vuelve a un combate ya empezado (reconexion)
var _locked: Array = []          # combatientes que ya habian elegido cuando se reanudo
var _paused := false
var _pause_left := 0.0
var _pause_layer: Control
var _pause_label: Label
var _pause_text := ""

var _arena: Control
var _msg: Label
var _prompt: Label
var _turn_label: Label
var _timer_bar: HpBar
var _timer_label: Label
var _moves_grid: GridContainer
var _target_box: HBoxContainer
var _continue_btn: Button


func setup(info: Dictionary, my_idx: int) -> void:
	_mons = info["mons"]
	_my_idx = my_idx
	_deadline_total = float(info["deadline"])
	_turn = int(info.get("turn", 1))
	_resume = bool(info.get("resume", false))
	_locked = info.get("locked", [])
	_hp = []
	for m in _mons:
		_hp.append(int(m["hp"]))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sprites.resize(4)
	_cards.resize(4)

	var backdrop := BattleBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	_arena = Control.new()
	_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena.custom_minimum_size = Vector2(0, 200)
	col.add_child(_arena)
	_build_arena()
	_arena.resized.connect(_layout_arena)

	_msg = Label.new()
	_msg.custom_minimum_size = Vector2(0, 44)
	_msg.add_theme_font_size_override("font_size", 26)
	_msg.add_theme_color_override("font_color", BattleUi.TEXT_DARK)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(BattleUi.window(_msg, BattleUi.CREAM, BattleUi.AMBER, 10))

	var cmd := HBoxContainer.new()
	cmd.add_theme_constant_override("separation", 12)
	col.add_child(cmd)
	cmd.add_child(_build_info_panel())

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 10)
	cmd.add_child(stack)

	_moves_grid = GridContainer.new()
	_moves_grid.columns = 2
	_moves_grid.add_theme_constant_override("h_separation", 10)
	_moves_grid.add_theme_constant_override("v_separation", 10)
	stack.add_child(_moves_grid)

	_target_box = HBoxContainer.new()
	_target_box.add_theme_constant_override("separation", 10)
	stack.add_child(_target_box)

	_continue_btn = BattleUi.labeled_card(BattleUi.AMBER, "Continuar", "Volver al mapa")
	_continue_btn.visible = false
	_continue_btn.pressed.connect(func(): finished.emit())
	stack.add_child(_continue_btn)

	Game.battle_locked.connect(_on_locked)
	Game.battle_paused.connect(on_pause)
	Game.battle_resumed.connect(on_resume)
	_build_pause_layer()

	call_deferred("_layout_arena")
	if _resume:
		# Reconexion: sin presentacion; se muestra el estado actual y se sigue por donde iba.
		for i in 4:
			if int(_hp[i]) <= 0:
				_set_hp(i, 0, false)
		_say("¡Volviste al combate!")
		_begin_choice(_deadline_total)
		if _locked.has(_my_idx) and int(_hp[_my_idx]) > 0:
			_chosen = true
			_counting = false
			_clear_menu()
			_timer_bar.visible = false
			_timer_label.text = ""
			_prompt.text = "Tu elección ya estaba enviada.\nEsperando al compañero…"
	else:
		_say("¡Aparecen %s y %s!" % [_mons[2]["name"], _mons[3]["name"]])
		_begin_choice(_deadline_total)
		_play_intro()


func _build_pause_layer() -> void:
	_pause_layer = ColorRect.new()
	(_pause_layer as ColorRect).color = Color(0.03, 0.05, 0.12, 0.72)
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.visible = false
	add_child(_pause_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)
	_pause_label = Label.new()
	_pause_label.add_theme_font_size_override("font_size", 30)
	_pause_label.add_theme_color_override("font_color", BattleUi.TEXT_LIGHT)
	_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(BattleUi.window(_pause_label, BattleUi.NAVY, BattleUi.AMBER, 22))


## El companero perdio la conexion: el combate se congela hasta que vuelva (o hasta que se agote la espera).
func on_pause(message: String, seconds: float) -> void:
	if _over:
		return
	_paused = true
	_pause_left = seconds
	_counting = false
	_pause_text = message
	_pause_layer.visible = true
	_refresh_pause_label()


## El companero volvio: se reinicia el tiempo del turno.
func on_resume(info: Dictionary) -> void:
	_paused = false
	_pause_layer.visible = false
	if _over or _busy or _chosen or int(_hp[_my_idx]) <= 0:
		return
	_deadline_total = float(info.get("deadline", _deadline_total))
	_time_left = _deadline_total
	_counting = true
	_timer_bar.visible = true


func _refresh_pause_label() -> void:
	_pause_label.text = "%s\n(%d s)" % [_pause_text, maxi(0, ceili(_pause_left))]


func _tag_text(i: int) -> String:
	if i >= 2:
		return "RIVAL"
	if i == _my_idx:
		return "TÚ"
	return "COMPAÑERO"


func _build_arena() -> void:
	for i in 4:
		var m: Dictionary = _mons[i]
		var s := CreatureSprite.new()
		s.species = str(m["species"])
		s.types = m.get("types", [m.get("type", "normal")])
		s.body_color = BattleUi.type_color(str(m["type"]))
		s.facing = 1 if i < 2 else -1
		s.back = i < 2
		_arena.add_child(s)
		_sprites[i] = s
	for i in 4:
		var c := StatusCard.new()
		c.setup(_mons[i], _tag_text(i), i == _my_idx, i < 2)
		_arena.add_child(c)
		_cards[i] = c


func _layout_arena() -> void:
	if _arena == null or _cards.size() < 4:
		return
	var w := _arena.size.x
	var h := _arena.size.y
	var cw := minf(380.0, w * 0.42)
	var first: StatusCard = _cards[0]
	first.custom_minimum_size = Vector2(cw, 0)
	var ch := first.get_combined_minimum_size().y
	for k in 2:
		var foe: StatusCard = _cards[2 + k]
		foe.custom_minimum_size = Vector2(cw, 0)
		foe.size = Vector2(cw, ch)
		foe.position = Vector2(0, float(k) * (ch + 8.0))
		var ally: StatusCard = _cards[k]
		ally.custom_minimum_size = Vector2(cw, 0)
		ally.size = Vector2(cw, ch)
		ally.position = Vector2(w - cw, h - 2.0 * ch - 8.0 + float(k) * (ch + 8.0))
	# Tus Pokemon (abajo a la izquierda) quedan a la derecha de las tarjetas de los rivales,
	# para que ninguna tarjeta los tape.
	var half: float = (_sprites[0] as CreatureSprite).size.x * 0.5
	var ax: float = maxf(w * 0.25, cw + half + 12.0)
	var centers := [
		Vector2(ax, h * 0.66), Vector2(ax + w * 0.17, h * 0.78),
		Vector2(w * 0.62, h * 0.30), Vector2(w * 0.82, h * 0.20),
	]
	for i in 4:
		var s: CreatureSprite = _sprites[i]
		s.position = (centers[i] as Vector2) - s.size * 0.5


func _play_intro() -> void:
	for i in 4:
		var s: CreatureSprite = _sprites[i]
		s.play_intro(Vector2(-380, 0) if i < 2 else Vector2(380, 0))


func _build_info_panel() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)

	_turn_label = Label.new()
	_turn_label.add_theme_font_size_override("font_size", 28)
	_turn_label.add_theme_color_override("font_color", BattleUi.AMBER)
	vb.add_child(_turn_label)

	_timer_bar = HpBar.new()
	_timer_bar.custom_minimum_size = Vector2(0, 14)
	vb.add_child(_timer_bar)

	_timer_label = Label.new()
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.add_theme_color_override("font_color", BattleUi.TEXT_LIGHT)
	vb.add_child(_timer_label)

	_prompt = Label.new()
	_prompt.custom_minimum_size = Vector2(250, 56)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", BattleUi.TEXT_DIM)
	vb.add_child(_prompt)

	var win := BattleUi.window(vb, BattleUi.NAVY, BattleUi.TEAL, 12)
	win.custom_minimum_size = Vector2(290, 0)
	return win


# ---------------------------------------------------------------- recepcion de datos del servidor

func on_update(info: Dictionary) -> void:
	_queue.append(info)
	if not _running:
		_run_queue()


func on_abort(reason: String) -> void:
	_paused = false
	if _pause_layer != null:
		_pause_layer.visible = false
	_queue.clear()
	_over = true
	_counting = false
	_busy = false
	_clear_menu()
	_prompt.text = ""
	_timer_label.text = ""
	_timer_bar.visible = false
	_say(reason)
	_continue_btn.visible = true


func _on_locked(idx: int) -> void:
	if idx != _my_idx and not _chosen and not _over:
		_prompt.text = "Tu compañero ya eligió.\nElige tu movimiento."


func _run_queue() -> void:
	_running = true
	while not _queue.is_empty():
		var info: Dictionary = _queue.pop_front()
		await _play(info)
		if not is_inside_tree():
			return
	_running = false


func _play(info: Dictionary) -> void:
	_busy = true
	_counting = false
	_clear_menu()
	_timer_label.text = ""
	_timer_bar.visible = false
	_prompt.text = "Resolviendo el turno…"
	var events: Array = info["events"]
	for ev in events:
		_show_event(ev)
		await get_tree().create_timer(EVENT_SECONDS).timeout
		if not is_inside_tree():
			return
	var hps: Array = info["hps"]
	for i in 4:
		_set_hp(i, int(hps[i]), false)
	_turn = int(info["turn"])
	_busy = false
	if bool(info["over"]):
		_over = true
		_show_result(str(info["result"]) == "win")
	else:
		_begin_choice(float(info["deadline"]))


func _show_event(ev: Dictionary) -> void:
	var kind := str(ev["t"])
	match kind:
		"move":
			var u := int(ev["user"])
			var dir := Vector2(1, -0.35) if u < 2 else Vector2(-1, 0.35)
			(_sprites[u] as CreatureSprite).play_attack(dir * 46.0)
		"damage":
			var t := int(ev["target"])
			(_sprites[t] as CreatureSprite).play_hit()
			_set_hp(t, int(ev["hp"]), true)
			_float_text(t, "-%d" % int(ev["amount"]), Color(1.0, 0.45, 0.38), 0.0)
			if bool(ev.get("crit", false)):
				_float_text(t, "¡CRÍTICO!", BattleUi.AMBER, -34.0)
		"miss":
			_float_text(int(ev["target"]), "Falla", Color.WHITE, 0.0)
		"stat":
			var st := int(ev["target"])
			var up := int(ev["change"]) > 0
			var label := "%s %s" % [str(BattleData.STAT_SHORT.get(str(ev["stat"]), "")), "↑" if up else "↓"]
			_float_text(st, label, BattleUi.TEAL if up else BattleUi.RED, 0.0)
		"faint":
			var f := int(ev["target"])
			(_sprites[f] as CreatureSprite).play_faint()
			(_cards[f] as StatusCard).dim()
	if ev.has("text"):
		_say(str(ev["text"]))


func _say(text: String) -> void:
	_msg.text = text
	_msg.visible_ratio = 0.0
	var tw := _msg.create_tween()
	tw.tween_property(_msg, "visible_ratio", 1.0, 0.35)


func _float_text(i: int, text: String, color: Color, dy: float) -> void:
	var l := Label.new()
	l.text = text
	l.z_index = 20
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	var s: CreatureSprite = _sprites[i]
	l.position = s.position + Vector2(s.size.x * 0.28, 10.0 + dy)
	_arena.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 60.0, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)


func _set_hp(i: int, hp: int, animate: bool) -> void:
	_hp[i] = hp
	var c: StatusCard = _cards[i]
	c.set_hp(hp, animate)
	if hp <= 0:
		c.dim()
		(_sprites[i] as CreatureSprite).alpha_anim = 0.0 if not animate else (_sprites[i] as CreatureSprite).alpha_anim


func _show_result(win: bool) -> void:
	_timer_bar.visible = false
	_timer_label.text = ""
	_prompt.text = ""
	_clear_menu()
	var l := Label.new()
	l.text = "¡VICTORIA!" if win else "DERROTA"
	l.add_theme_font_size_override("font_size", 72)
	l.add_theme_color_override("font_color", BattleUi.AMBER if win else BattleUi.RED)
	l.add_theme_color_override("font_outline_color", BattleUi.INK)
	l.add_theme_constant_override("outline_size", 10)
	var banner := BattleUi.window(l, BattleUi.NAVY, BattleUi.AMBER if win else BattleUi.RED, 28)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.modulate = Color(1, 1, 1, 0)
	_arena.add_child(banner)
	banner.create_tween().tween_property(banner, "modulate:a", 1.0, 0.5)
	_say("¡Ganaron el combate!" if win else "Sus Pokémon se debilitaron…")
	_continue_btn.visible = true


# ---------------------------------------------------------------- eleccion del jugador

func _begin_choice(deadline: float) -> void:
	_busy = false
	_chosen = false
	_pending_slot = -1
	_deadline_total = deadline
	_time_left = deadline
	_turn_label.text = "TURNO %d" % _turn
	if int(_hp[_my_idx]) <= 0:
		_prompt.text = "Tu Pokémon está debilitado.\nObserva el combate…"
		_counting = false
		_timer_bar.visible = false
		_timer_label.text = ""
		return
	_prompt.text = "Elige un movimiento"
	_counting = true
	_timer_bar.visible = true
	_timer_bar.ratio = 1.0
	_timer_label.text = "%d s" % int(deadline)
	_show_moves()


func _clear_menu() -> void:
	for c in _moves_grid.get_children():
		c.hide()
		c.queue_free()
	for c in _target_box.get_children():
		c.hide()
		c.queue_free()


func _show_moves() -> void:
	_clear_menu()
	var moves: Array = _mons[_my_idx]["moves"]
	for slot in moves.size():
		var mv: Dictionary = BattleData.MOVES[moves[slot]]
		var b := BattleUi.move_card(mv)
		b.pressed.connect(_on_move_pressed.bind(slot))
		_moves_grid.add_child(b)


func _on_move_pressed(slot: int) -> void:
	if _chosen or _busy or _over:
		return
	var moves: Array = _mons[_my_idx]["moves"]
	var mv: Dictionary = BattleData.MOVES[moves[slot]]
	if str(mv["target"]) == "foe":
		_pending_slot = slot
		_show_targets()
	else:
		_submit(slot, -1)


func _show_targets() -> void:
	_clear_menu()
	_prompt.text = "¿A quién atacar?"
	for idx in [2, 3]:
		if int(_hp[idx]) <= 0:
			continue
		var m: Dictionary = _mons[idx]
		var sub := "PS %d / %d" % [int(_hp[idx]), int(m["max_hp"])]
		var b := BattleUi.labeled_card(BattleUi.RED, str(m["name"]), sub)
		b.pressed.connect(_submit.bind(_pending_slot, idx))
		_target_box.add_child(b)
	var back := BattleUi.labeled_card(BattleUi.TEXT_DIM, "Atrás", "Otro movimiento")
	back.custom_minimum_size = Vector2(190, 84)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(func():
		_prompt.text = "Elige un movimiento"
		_show_moves())
	_target_box.add_child(back)


func _submit(slot: int, target: int) -> void:
	if _chosen or _busy or _over:
		return
	_chosen = true
	_counting = false
	_clear_menu()
	_timer_bar.visible = false
	_timer_label.text = ""
	_prompt.text = "Elección enviada.\nEsperando al compañero…"
	Game.submit_battle_choice(slot, target)


func _process(delta: float) -> void:
	if _paused and not _over:
		_pause_left -= delta
		_refresh_pause_label()
	if _counting and not _busy and not _chosen and not _over and not _paused:
		_time_left -= delta
		_timer_bar.ratio = clampf(_time_left / maxf(1.0, _deadline_total), 0.0, 1.0)
		_timer_label.text = "%d s" % maxi(0, ceili(_time_left))
