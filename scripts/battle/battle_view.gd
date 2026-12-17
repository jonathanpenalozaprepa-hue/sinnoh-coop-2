class_name BattleView
extends Control
## Pantalla de combate 2v2 (cliente). No calcula nada: muestra el estado que envia el servidor,
## envia la eleccion del jugador y reproduce el registro de eventos del turno.

signal finished

const EVENT_SECONDS := 0.9

var _mons: Array = []
var _hp: Array = []
var _my_idx := -1
var _turn := 1
var _start_deadline := 45.0

var _panels: Array = []          # indice de combatiente -> {"root","bar","hp"}
var _queue: Array = []
var _running := false
var _busy := true
var _chosen := false
var _over := false
var _pending_slot := -1
var _time_left := 0.0
var _counting := false

var _log: Label
var _prompt: Label
var _timer_label: Label
var _moves_grid: GridContainer
var _target_box: HBoxContainer
var _continue_btn: Button


func setup(info: Dictionary, my_idx: int) -> void:
	_mons = info["mons"]
	_my_idx = my_idx
	_start_deadline = float(info["deadline"])
	_hp = []
	for m in _mons:
		_hp.append(int(m["hp"]))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.13, 0.19)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	_panels.resize(4)
	col.add_child(_make_row([2, 3]))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	col.add_child(_make_row([0, 1]))

	_log = Label.new()
	_log.custom_minimum_size = Vector2(0, 40)
	_log.add_theme_font_size_override("font_size", 24)
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_log)

	var prompt_row := HBoxContainer.new()
	col.add_child(prompt_row)
	_prompt = Label.new()
	_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	prompt_row.add_child(_prompt)
	_timer_label = Label.new()
	_timer_label.add_theme_font_size_override("font_size", 22)
	prompt_row.add_child(_timer_label)

	_moves_grid = GridContainer.new()
	_moves_grid.columns = 2
	_moves_grid.add_theme_constant_override("h_separation", 12)
	_moves_grid.add_theme_constant_override("v_separation", 12)
	col.add_child(_moves_grid)

	_target_box = HBoxContainer.new()
	_target_box.add_theme_constant_override("separation", 12)
	col.add_child(_target_box)

	_continue_btn = Button.new()
	_continue_btn.text = "Continuar"
	_continue_btn.custom_minimum_size = Vector2(0, 72)
	_continue_btn.add_theme_font_size_override("font_size", 28)
	_continue_btn.visible = false
	_continue_btn.pressed.connect(func(): finished.emit())
	col.add_child(_continue_btn)

	Game.battle_locked.connect(_on_locked)

	var foes: String = "%s y %s" % [_mons[2]["name"], _mons[3]["name"]]
	_log.text = "¡Aparecen %s!" % foes
	_begin_choice(_start_deadline)


func _make_row(indices: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	for i in indices:
		row.add_child(_make_panel(int(i)))
	return row


func _tag(i: int) -> String:
	if i >= 2:
		return "rival"
	if i == _my_idx:
		return "tu"
	return "companero"


func _make_panel(i: int) -> PanelContainer:
	var m: Dictionary = _mons[i]
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	pc.add_child(hb)

	var icon := ColorRect.new()
	icon.custom_minimum_size = Vector2(72, 72)
	icon.color = BattleData.TYPE_COLORS.get(str(m["type"]), Color.GRAY)
	hb.add_child(icon)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)

	var name_label := Label.new()
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.text = "%s  Nv%d  [%s]  (%s)" % [m["name"], m["level"], BattleData.TYPE_NAMES.get(str(m["type"]), "?"), _tag(i)]
	vb.add_child(name_label)

	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = float(m["max_hp"])
	bar.value = float(m["hp"])
	bar.custom_minimum_size = Vector2(0, 20)
	vb.add_child(bar)

	var hp_label := Label.new()
	hp_label.add_theme_font_size_override("font_size", 18)
	hp_label.text = "PS %d/%d" % [m["hp"], m["max_hp"]]
	vb.add_child(hp_label)

	_panels[i] = {"root": pc, "bar": bar, "hp": hp_label}
	return pc


# ---------------------------------------------------------------- recepcion de datos del servidor

func on_update(info: Dictionary) -> void:
	_queue.append(info)
	if not _running:
		_run_queue()


func on_abort(reason: String) -> void:
	_queue.clear()
	_over = true
	_counting = false
	_clear_menu()
	_prompt.text = ""
	_timer_label.text = ""
	_log.text = reason
	_continue_btn.visible = true


func _on_locked(idx: int) -> void:
	if idx != _my_idx and not _chosen and not _over:
		_prompt.text = "Tu companero ya eligio. Elige tu movimiento."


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
	var events: Array = info["events"]
	for ev in events:
		_show_event(ev)
		await get_tree().create_timer(EVENT_SECONDS).timeout
		if not is_inside_tree():
			return
	var hps: Array = info["hps"]
	for i in 4:
		_set_hp(i, int(hps[i]))
	_turn = int(info["turn"])
	_busy = false
	if bool(info["over"]):
		_over = true
		_prompt.text = "¡Victoria!" if str(info["result"]) == "win" else "Derrota…"
		_continue_btn.visible = true
	else:
		_begin_choice(float(info["deadline"]))


func _show_event(ev: Dictionary) -> void:
	var kind := str(ev["t"])
	if kind == "damage":
		_set_hp(int(ev["target"]), int(ev["hp"]))
	if ev.has("text"):
		_log.text = str(ev["text"])


func _set_hp(i: int, hp: int) -> void:
	_hp[i] = hp
	var p: Dictionary = _panels[i]
	(p["bar"] as ProgressBar).value = float(hp)
	(p["hp"] as Label).text = "PS %d/%d" % [hp, _mons[i]["max_hp"]]
	(p["root"] as PanelContainer).modulate = Color(1, 1, 1, 0.4) if hp <= 0 else Color(1, 1, 1, 1)


# ---------------------------------------------------------------- eleccion del jugador

func _begin_choice(deadline: float) -> void:
	_chosen = false
	_pending_slot = -1
	_time_left = deadline
	if int(_hp[_my_idx]) <= 0:
		_prompt.text = "Tu criatura esta debilitada. Observa el combate…"
		_counting = false
		return
	_prompt.text = "Turno %d: elige un movimiento" % _turn
	_counting = true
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
		var b := Button.new()
		b.text = "%s\n%s · pot. %d" % [mv["name"], BattleData.TYPE_NAMES.get(str(mv["type"]), "?"), mv["power"]]
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22)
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
	_prompt.text = "¿A quien atacar?"
	for idx in [2, 3]:
		if int(_hp[idx]) <= 0:
			continue
		var b := Button.new()
		b.text = str(_mons[idx]["name"])
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_submit.bind(_pending_slot, idx))
		_target_box.add_child(b)
	var back := Button.new()
	back.text = "Atras"
	back.custom_minimum_size = Vector2(160, 72)
	back.add_theme_font_size_override("font_size", 22)
	back.pressed.connect(func():
		_prompt.text = "Turno %d: elige un movimiento" % _turn
		_show_moves())
	_target_box.add_child(back)


func _submit(slot: int, target: int) -> void:
	if _chosen or _busy or _over:
		return
	_chosen = true
	_counting = false
	_clear_menu()
	_timer_label.text = ""
	_prompt.text = "Eleccion enviada. Esperando al companero…"
	Game.submit_battle_choice(slot, target)


func _process(delta: float) -> void:
	if _counting and not _busy and not _chosen and not _over:
		_time_left -= delta
		_timer_label.text = "%d s" % maxi(0, ceili(_time_left))
