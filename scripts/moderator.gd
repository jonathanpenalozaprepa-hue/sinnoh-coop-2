class_name Moderator
extends CanvasLayer
## MODO MODERADOR (temporal). Para quitarlo: borrar este archivo y las lineas marcadas con "MODERADOR"
## en scripts/menu.gd y scripts/main.gd.

const WORLD_ID := "moderador"
const BOT := 2

static var wanted := false

var _panel: PanelContainer
var _body: VBoxContainer
var _info: Label
var _target := 0              # 0 yo, 1 bot, 2 ambos
var _level := 5
var _filter := ""
var _follow := true
var _wait := 0.0


static func open_world() -> void:
	var res := SaveStore.load_world(WORLD_ID)
	var w: Dictionary = res["world"] if bool(res["ok"]) else WorldSave.new_world("Moderador")
	w["world_id"] = WORLD_ID
	wanted = true
	Game.pending_world = w
	Net.host()


func _ready() -> void:
	layer = 50
	Game._net_sink = _sink
	var open := Button.new()
	open.text = "MOD"
	PixelUi.style_button(open, 22)
	open.set_anchors_preset(Control.PRESET_CENTER_TOP)
	open.offset_left = -50
	open.offset_right = 50
	open.offset_top = 8
	open.offset_bottom = 60
	open.pressed.connect(_toggle)
	add_child(open)
	_join.call_deferred()


func _exit_tree() -> void:
	Game._net_sink = Callable()
	wanted = false


func _join() -> void:
	if not Net.active or Game._world.is_empty() or Game._players.has(BOT):
		return
	var guest := WorldSave.slot_data(Game._world, 1)
	guest["name"] = "Bot"
	if int(guest.get("body", -1)) < 0:
		guest["body"] = 1
	Game._server_add_player(BOT, 1)
	_bring()


# ---------------------------------------------------------------- bot

func _sink(peer: int, method: String, args: Array) -> void:
	if peer == BOT:
		_answer.call_deferred(method, args)


func _answer(method: String, args: Array) -> void:
	if not is_inside_tree() or not Game._players.has(BOT):
		return
	match method:
		"_c_scene_say":
			Game._server_scene_ack(BOT, int(args[0]))
		"_c_encounter_intro":
			Game._server_intro_done(BOT)
		"_c_battle_update":
			if bool((args[0] as Dictionary).get("over", false)):
				Game._server_battle_closed(BOT)
		"_c_duel_offer":
			Game._server_duel_answer(BOT, true)
		"_c_trade":
			var state: Dictionary = args[0]
			if state.is_empty():
				return
			if int(state["mine"]) < 0:
				Game._server_trade(BOT, "offer", 0)
			elif bool(state["their_ok"]) and not bool(state["ok"]):
				Game._server_trade(BOT, "accept", -1)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	if not Net.active or not Game._players.has(BOT):
		return
	var d := Game._director
	if d.running and d.wait_kind == "pick" and str(d.picks[0]) != "" and str(d.picks[1]) == "":
		for id in StoryData.starter_ids():
			if id != str(d.picks[0]):
				Game._server_pick(BOT, id)
				break
	if d.running and d.wait_kind == "closed" and not d._closed.has(1) and d._closed.has(0):
		Game._server_battle_closed(BOT)
	if _follow and Game.follower != BOT and not d.is_locked() and not Game._busy(1) and not Game._busy(BOT) and Game._trade.is_empty():
		_bring()
		Game._set_follower(BOT)
	_fight()


func _fight() -> void:
	var session := Game._session_of_peer(BOT)
	if session == null or session.engine.over or session.paused:
		return
	var engine := session.engine
	var mine: Array = [2, 3] if session.pvp else [1]
	if session.pvp:
		for i in [0, 1]:
			if engine.needs_choice(i) and not session.choices.has(i):
				return
	elif engine.needs_choice(0) and not session.choices.has(0):
		return
	for idx in mine:
		if not engine.needs_choice(idx) or session.choices.has(idx):
			continue
		var foes: Array = engine.alive_of_team(0 if session.pvp else 1)
		var foe := int(foes[0]) if not foes.is_empty() else -1
		if session.pvp:
			foe = Game._flip(foe)
		var options: Array = []
		if engine.waiting_replace().is_empty():
			for s in engine.usable_slots(idx):
				options.append([s, foe])
			options.append([BattleEngine.STRUGGLE, foe])
		for k in engine.bench_alive(idx):
			options.append([BattleEngine.SWITCH, k])
		for o in options:
			var before := session.choices.size()
			var turn := engine.turn
			var waiting := engine.waiting_replace().size()
			Game._server_receive_choice(BOT, int(o[0]), int(o[1]))
			if session.choices.size() != before or engine.turn != turn or engine.waiting_replace().size() != waiting:
				return


# ---------------------------------------------------------------- acciones

func _bring() -> void:
	if not Game._players.has(1) or not Game._players.has(BOT) or Game._busy(BOT):
		return
	var me: Dictionary = Game._players[1]
	var map_id := str(me["map"])
	var spot: Vector2i = Game._free_tile_near(map_id, (me["tile"] as Vector2i) - (me["facing"] as Vector2i), BOT)
	Game._place_player(Game._players[BOT], map_id, spot, me["facing"])


func _slots() -> Array:
	return [[0], [1], [0, 1]][_target]


func _commit(text: String) -> void:
	Game._dirty = true
	Game._save_now()
	Game._server_broadcast_roster()
	Game._story_broadcast()
	if is_instance_valid(_info):
		_info.text = text


func _locked() -> bool:
	if Game._director.is_locked() or not Game._sessions.is_empty() or not Game._challenges.is_empty():
		_info.text = "Termina primero el combate o la escena."
		return true
	return false


func _give(species: String) -> void:
	if _locked():
		return
	for slot in _slots():
		if not WorldSave.add_to_team(Game._world, slot, species, _level):
			var data := WorldSave.slot_data(Game._world, slot)
			var team: Array = data["team"]
			var last: Dictionary = team.pop_back()
			WorldSave.add_to_team(Game._world, slot, species, _level)
			var boxes := WorldSave.boxes(Game._world, slot)
			for box in boxes:
				if (box as Array).size() < WorldSave.BOX_SIZE:
					(box as Array).append(last)
					break
		WorldSave.add_to_list(Game._world, slot, "seen", species)
		WorldSave.add_to_list(Game._world, slot, "caught", species)
	_commit("%s nv %d entregado." % [BattleData.species_name(species), _level])


func _remove_team() -> void:
	if _locked():
		return
	for slot in _slots():
		WorldSave.slot_data(Game._world, slot)["team"] = []
	_commit("Equipo vaciado.")


func _supplies() -> void:
	for slot in _slots():
		for id in ItemData.ITEMS:
			if id != "ball":
				WorldSave.add_item(Game._world, slot, id, 20)
		WorldSave.add_item(Game._world, slot, "ball", 50)
		WorldSave.add_money(Game._world, slot, 999999)
		for k in ItemData.KEY_ITEMS:
			WorldSave.add_to_list(Game._world, slot, "keys", str(k))
	_commit("Objetos y dinero entregados.")


func _heal() -> void:
	for slot in _slots():
		WorldSave.heal_team(Game._world, slot)
	_commit("Curados.")


func _teleport(map_id: String, want: Vector2i = Vector2i(-1, -1), exact: bool = false) -> void:
	if _locked():
		return
	var m := MapData.get_map(map_id)
	var from := want
	if from.x < 0:
		from = m.spawns[0] if not m.spawns.is_empty() else Vector2i(m.width() / 2, m.height() / 2)
	var best := from
	var dist := INF
	for y in m.height():
		for x in m.width():
			var t := Vector2i(x, y)
			if m.is_walkable(t, Game._ctx()) and (m.door_at(t).is_empty() or (exact and t == want)) and t.distance_to(from) < dist:
				best = t
				dist = t.distance_to(from)
	Game._set_follower(0)
	Game._place_player(Game._players[1], map_id, best, Vector2i.DOWN)
	_bring()
	_commit("En %s." % m.display_name)
	_panel.visible = false


func _go_step(step: int) -> void:
	if not Game._sessions.is_empty() or not Game._challenges.is_empty():
		_info.text = "Termina primero el combate."
		return
	Game._director.load_state(Game._director.state())
	_grant_until(step)
	var state := Game._director.state()
	state["step"] = step
	if step > StoryData.GO_LAKE and str(state["picks"][0]) == "":
		state["picks"] = ["turtwig", "chimchar"]
		state["twins"] = {"dante": "piplup", "dalia": "bulbasaur"}
		if not WorldSave.has_team(Game._world, 0) and not WorldSave.has_team(Game._world, 1):
			WorldSave.give_starters(Game._world, state["picks"], state["twins"])
	Game._world["story"] = state.duplicate(true)
	Game._director.load_state(state)
	Game._gate_sent = {}
	Game._ignored = {}
	Game._send_all("_c_scene_reset", [])
	_commit("Paso %d listo." % step)
	var scene := str(StoryData.trigger_for(step)["scene"])
	for map_id in MapData.ids():
		for z in MapData.get_map(map_id).zones:
			if int(z["step"]) == step and str(z["event"]) == scene:
				_teleport(map_id, (z["tiles"] as Array)[0], true)
				return


func _grant_until(step: int) -> void:
	for s in step:
		var scene := str(StoryData.trigger_for(s)["scene"])
		if scene == "":
			continue
		for op in StoryScenes.scene(scene):
			if str(op["op"]) == "gift":
				Game._story_gift(op)
	var wins := {StoryData.GYM: "gym_roco", StoryData.CENTRAL: "central_marte", StoryData.GYM2: "gym_gardenia", StoryData.GALAXY2: "gal_jupiter"}
	for at in wins:
		for slot in 2:
			if step > at:
				WorldSave.set_beaten(Game._world, slot, wins[at])
			else:
				(WorldSave.slot_data(Game._world, slot).get("beaten", []) as Array).erase(wins[at])


func _clear_gym() -> void:
	for leader in Game.GYMS:
		for id in Game.GYMS[leader]:
			for slot in 2:
				WorldSave.set_beaten(Game._world, slot, id)
	_commit("Entrenadores de gimnasios vencidos.")


func _wild() -> void:
	if _locked():
		return
	var map_id := str(Game._players[1]["map"])
	_panel.visible = false
	Game._start_battle(map_id)


# ---------------------------------------------------------------- pantalla

func _toggle() -> void:
	if is_instance_valid(_panel):
		_panel.visible = not _panel.visible
		return
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", PixelUi.box(Color.WHITE, 12.0))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 40
	_panel.offset_right = -40
	_panel.offset_top = 68
	_panel.offset_bottom = -12
	add_child(_panel)
	var col := VBoxContainer.new()
	_panel.add_child(col)
	var tabs := HBoxContainer.new()
	col.add_child(tabs)
	_button(tabs, "Pokémon", _page_mons)
	_button(tabs, "Lugares", _page_maps)
	_button(tabs, "Eventos", _page_events)
	_button(tabs, "Extras", _page_extras)
	_button(tabs, "Cerrar", _toggle)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 20)
	col.add_child(_info)
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)
	_page_mons()


func _button(box: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelUi.style_button(b, 20)
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func _list(columns: int) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	return grid


func _target_row() -> void:
	var row := HBoxContainer.new()
	_body.add_child(row)
	var names := ["Para: yo", "Para: bot", "Para: ambos"]
	var b := _button(row, names[_target], func(): pass)
	b.pressed.connect(func():
		_target = (_target + 1) % 3
		b.text = names[_target])


func _page_mons() -> void:
	_clear_body()
	_target_row()
	var row := HBoxContainer.new()
	_body.add_child(row)
	var level := SpinBox.new()
	level.min_value = 1
	level.max_value = 100
	level.value = _level
	level.prefix = "Nivel"
	level.custom_minimum_size = Vector2(200, 56)
	level.value_changed.connect(func(v): _level = int(v))
	row.add_child(level)
	for n in [-10, 10]:
		_button(row, "%+d" % n, func(): level.value += n)
	var search := LineEdit.new()
	search.placeholder_text = "Buscar"
	search.text = _filter
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(search)
	var grid := _list(4)
	search.text_changed.connect(func(t: String):
		_filter = t
		_fill_mons(grid))
	_fill_mons(grid)


func _fill_mons(grid: GridContainer) -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	for id in BattleData.species_ids():
		var label := BattleData.species_name(id)
		if _filter == "" or label.to_lower().contains(_filter.to_lower()):
			_button(grid, label, _give.bind(id))


func _page_maps() -> void:
	_clear_body()
	var grid := _list(3)
	for map_id in MapData.ids():
		_button(grid, MapData.get_map(map_id).display_name, _teleport.bind(map_id))


func _page_events() -> void:
	_clear_body()
	var grid := _list(1)
	for step in StoryData.LAST_STEP + 1:
		var text := StoryData.objective_for(step)
		if text == "":
			text = str(StoryData.trigger_for(step)["scene"])
		var b := _button(grid, "%d. %s" % [step, text], _go_step.bind(step))
		b.clip_text = true


func _page_extras() -> void:
	_clear_body()
	_target_row()
	var grid := _list(2)
	_button(grid, "Curar", _heal)
	_button(grid, "Objetos y dinero", _supplies)
	_button(grid, "Vaciar equipo", _remove_team)
	_button(grid, "Vencer entrenadores de gimnasio", _clear_gym)
	_button(grid, "Combate salvaje aquí", _wild)
	var f := _button(grid, "", func(): pass)
	f.text = "Bot me sigue: %s" % ("sí" if _follow else "no")
	f.pressed.connect(func():
		_follow = not _follow
		if not _follow:
			Game._set_follower(0)
		f.text = "Bot me sigue: %s" % ("sí" if _follow else "no"))
	_button(grid, "Traer al bot", _bring)
	_button(grid, "Retar al bot (6 vs 6)", func():
		_follow = false
		Game._set_follower(0)
		var me: Dictionary = Game._players[1]
		Game._place_player(Game._players[BOT], str(me["map"]), (me["tile"] as Vector2i) + (me["facing"] as Vector2i), -(me["facing"] as Vector2i))
		_panel.visible = false
		Game.request_duel(false))
