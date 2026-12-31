class_name Life
extends RefCounted
## Sistemas de vida en el SERVIDOR: bayas, miel, fosiles, intercambio, apodos, hierbas, eventos y subsuelo.
## Todo funciona con menus: el servidor manda {title, text, options:[[texto, accion, color?]], cols, input}
## y el cliente responde con la accion elegida (Game.request_menu).

static var time_offset := 0.0        # solo para pruebas
static var weekday_override := -1


static func now() -> float:
	return Time.get_unix_time_from_system() + time_offset


static func weekday() -> int:
	return weekday_override if weekday_override >= 0 else int(Time.get_datetime_dict_from_system()["weekday"])


static func today() -> String:
	return Time.get_date_string_from_system()


static func state(g: Node) -> Dictionary:
	if not g._world.has("life"):
		g._world["life"] = LifeData.fresh()
	return g._world["life"]


static func _slot(g: Node, peer: int) -> int:
	return int(g._slot_of_peer.get(peer, 0))


static func _count(g: Node, peer: int, id: String) -> int:
	return WorldSave.item_count(g._world, _slot(g, peer), id)


static func _keys(g: Node, peer: int) -> Array:
	return WorldSave.slot_data(g._world, _slot(g, peer)).get("keys", [])


static func _menu(g: Node, peer: int, title: String, text: String, options: Array = [], cols: int = 1, input: String = "") -> void:
	g._send(peer, "_c_menu", [{"title": title, "text": text, "options": options, "cols": cols, "input": input}])


static func _close(g: Node, peer: int) -> void:
	g._send(peer, "_c_menu", [{}])


static func _say(g: Node, peer: int, who: String, text: String) -> void:
	_menu(g, peer, who, text)


static func _changed(g: Node, save: bool = true) -> void:
	g._dirty = true
	if save:
		g._save_now()
	g._server_broadcast_roster()


## Mensaje nuevo de estado visible (parcelas, arboles, destellos...) para todos.
static func public_state(g: Node) -> Dictionary:
	var s := state(g)
	var plots := {}
	for k in s["plots"]:
		plots[k] = stage_of(s["plots"][k])
	var honey := {}
	for k in s["honey"]:
		var age := float(s["honey"][k]["h"]) / 3600.0
		if age < LifeData.HONEY_DRY_HOURS:
			honey[k] = 2 if age >= LifeData.HONEY_HOURS else 1
	return {"plots": plots, "honey": honey, "spots": g._ug_spots.duplicate(), "bases": (s["bases"] as Array).duplicate(true),
		"carry": (s["carry"] as Array).duplicate(), "drifloon": _drifloon_here(g), "day": weekday()}


static func sync(g: Node) -> void:
	if g._world.is_empty():
		return
	_fill_spots(g)
	var pub := public_state(g)
	g._life_hash = pub.hash()
	g._c_life.rpc(pub)


static func tick(g: Node, delta: float) -> void:
	if not g._world.is_empty() and g._players.size() >= 2:
		_honey_tick(g, delta)
	g._life_wait -= delta
	if g._life_wait > 0.0 or g._world.is_empty():
		return
	g._life_wait = 5.0
	_fill_spots(g)
	if public_state(g).hash() != g._life_hash:
		sync(g)


static func _honey_tick(g: Node, delta: float) -> void:
	var honey: Dictionary = state(g)["honey"]
	for k in honey.keys():
		honey[k]["h"] = float(honey[k]["h"]) + delta
		if float(honey[k]["h"]) >= LifeData.HONEY_DRY_HOURS * 3600.0:
			honey.erase(k)
		g._dirty = true


## Casillas que estos sistemas vuelven solidas.
static func solid(g: Node, map_id: String, tile: Vector2i) -> bool:
	if LifeData.plot_at(map_id, tile) >= 0:
		return true
	if map_id == LifeData.DRIFLOON_MAP and tile == LifeData.DRIFLOON_TILE and _drifloon_here(g):
		return true
	if map_id == LifeData.UG_MAP:
		if g._ug_spots.has([tile.x, tile.y]):
			return true
		for b in state(g)["bases"]:
			if b["at"] == [tile.x, tile.y]:
				return true
	var bi := LifeData.BASE_MAPS.find(map_id)
	if bi >= 0:
		if tile == LifeData.FLAG_TILE:
			return true
		return LifeData.DECO_TILES.find(tile) >= 0 and LifeData.DECO_TILES.find(tile) < (state(g)["bases"][bi]["decos"] as Array).size()
	return false


# ---------------------------------------------------------------- interaccion (boton A)

## true si el boton A ya quedo atendido.
static func interact(g: Node, peer: int, map_id: String, tile: Vector2i, npc: String) -> bool:
	if npc != "":
		return _talk(g, peer, map_id, npc)
	var plot := LifeData.plot_at(map_id, tile)
	if plot >= 0:
		_plot_menu(g, peer, plot)
		return true
	var tree := LifeData.tree_at(map_id, tile)
	if tree >= 0:
		_tree_menu(g, peer, tree)
		return true
	if map_id == LifeData.DRIFLOON_MAP and tile == LifeData.DRIFLOON_TILE and _drifloon_here(g):
		if _wild(g, peer, "drifloon", 22):
			state(g)["drifloon_done"] = today()
			sync(g)
		return true
	if map_id == LifeData.UG_MAP:
		if g._ug_spots.has([tile.x, tile.y]):
			_dig_open(g, peer, tile)
			return true
		for i in 2:
			if state(g)["bases"][i]["at"] == [tile.x, tile.y]:
				_enter_base(g, peer, i)
				return true
	var bi := LifeData.BASE_MAPS.find(map_id)
	if bi >= 0 and tile == LifeData.FLAG_TILE:
		_flag(g, peer, bi)
		return true
	return false


static func _talk(g: Node, peer: int, map_id: String, npc: String) -> bool:
	match npc:
		"Florista Azalea":
			var opts: Array = []
			if not _keys(g, peer).has("sprayduck"):
				for s in g._share_slots(peer):
					if not (WorldSave.slot_data(g._world, s).get("keys", []) as Array).has("sprayduck"):
						WorldSave.add_to_list(g._world, s, "keys", "sprayduck")
				_changed(g)
				_say(g, peer, npc, "Esta Psyducadera es para ti. Con ella puedes regar las bayas que plantes en la tierra blanda.")
				return true
			for id in LifeData.MULCH:
				opts.append(["%s   $%d" % [ItemData.item_name(id), LifeData.MULCH_PRICE], "mulch_buy:" + id])
			_menu(g, peer, npc, "¿Necesitas abono? Se echa en la tierra antes de plantar.", opts)
			return true
		"Niña Dalila":
			var key := "daily_" + today()
			var slots: Array = g._share_slots(peer).filter(func(s): return not WorldSave.taken(g._world, s, key))
			if slots.is_empty():
				_say(g, peer, npc, "Hoy ya te di una baya. ¡Vuelve mañana!")
				return true
			var got: Array = []
			for i in (2 if weekday() == 6 else 1):
				var b: String = LifeData.DAILY_BERRIES.pick_random()
				for s in slots:
					WorldSave.add_item(g._world, s, b, 1)
				got.append(ItemData.item_name(b))
			for s in slots:
				WorldSave.add_to_list(g._world, s, "taken", key)
			_changed(g)
			_say(g, peer, npc, "¡Tu baya del día!\nRecibiste %s." % " y ".join(got))
			return true
		"Intercambista Charo":
			_chatot_menu(g, peer)
			return true
		"Juez de Nombres":
			var opts: Array = []
			var team: Array = WorldSave.slot_data(g._world, _slot(g, peer))["team"]
			for i in team.size():
				opts.append([mon_label(team[i]), "name_pick:%d" % i])
			_menu(g, peer, npc, "¿A cuál de tus Pokémon le juzgo el nombre?", opts)
			return true
		"Herbolaria Salvia":
			var opts: Array = []
			for h in LifeData.HERBS:
				opts.append(["%s   $%d" % [ItemData.item_name(h[0]), _herb_price(h)], "herb_buy:" + str(h[0])])
			_menu(g, peer, npc, "Curan muchísimo, pero son amargas: tu Pokémon te querrá un poco menos.", opts)
			return true
		"Dra. Fósil":
			var opts: Array = []
			for f in LifeData.FOSSILS:
				if _count(g, peer, f) > 0:
					opts.append(["Revivir %s" % ItemData.item_name(f), "fossil:" + str(f)])
			_menu(g, peer, npc, "Este museo puede devolver la vida a un fósil. Se desentierran en el Subsuelo." if opts.is_empty() else "¿Cuál revivimos?", opts)
			return true
		"Tratante de Esferas":
			_sphere_shop(g, peer)
			return true
	return false


static func mon_label(m: Dictionary) -> String:
	var name := str(m.get("nick", ""))
	if name == "":
		name = BattleData.species_name(str(m["species"]))
	return "%s  Nv.%d" % [name, int(m["level"])]


# ---------------------------------------------------------------- menus (respuestas)

static func act(g: Node, peer: int, action: String, text: String) -> void:
	if g._world.is_empty() or not g._players.has(peer) or g._busy(peer) or g._director.is_locked() or not g._trade.is_empty():
		return
	var cmd := action.get_slice(":", 0)
	var arg := action.get_slice(":", 1) if action.contains(":") else ""
	var extra := action.get_slice(":", 2) if action.get_slice_count(":") > 2 else ""
	var slot := _slot(g, peer)
	var p: Dictionary = g._players[peer]
	var team: Array = WorldSave.slot_data(g._world, slot)["team"]
	# Las acciones de un personaje o de una casilla exigen seguir a su lado.
	var front: Vector2i = p["tile"] + p["facing"]
	var m := MapData.get_map(str(p["map"]))
	var ni := m.npc_index_at(front, g._ctx())
	if ni < 0 and m.tile_at(front) == "C":
		ni = m.npc_index_at(front + p["facing"], g._ctx())
	var who := str(m.npcs[ni]["name"]) if ni >= 0 else ""
	match cmd:
		"acc":
			var i := int(arg)
			var data := WorldSave.slot_data(g._world, slot)
			if not _keys(g, peer).has("estuche") or i < 0 or i >= team.size():
				return
			if extra == "":
				team[i].erase("acc")
			elif Accessories.unlocked(extra, (data.get("caught", []) as Array).size(), int(data.get("steps", 0)),
					WorldSave.has_beaten(g._world, slot, "gym_roco"), WorldSave.has_beaten(g._world, slot, "gym_gardenia")):
				team[i]["acc"] = extra
			else:
				return
			_changed(g)
		"mulch_buy":
			if who == "Florista Azalea" and LifeData.MULCH.has(arg):
				_buy(g, peer, arg, LifeData.MULCH_PRICE, who)
		"herb_buy":
			for h in LifeData.HERBS:
				if who == "Herbolaria Salvia" and h[0] == arg:
					_buy(g, peer, arg, _herb_price(h), who)
		"plant", "water", "harvest", "mulch":
			var i := LifeData.plot_at(m.id, front)
			if i >= 0:
				_plot_act(g, peer, i, cmd, arg)
		"honey":
			var t := LifeData.tree_at(m.id, front)
			if t >= 0 and _count(g, peer, "honey") > 0 and not public_state(g)["honey"].has(str(t)):
				WorldSave.add_item(g._world, slot, "honey", -1)
				state(g)["honey"][str(t)] = {"h": 0.0}
				_changed(g)
				_say(g, peer, "Árbol de miel", "Untaste miel en el tronco. Vuelve en 2 horas.")
		"chatot":
			var i := int(arg)
			if who == "Intercambista Charo" and i >= 0 and i < team.size() and team[i]["species"] == "buizel" \
					and not WorldSave.taken(g._world, slot, "trade_chatot"):
				var lv := int(team[i]["level"])
				var item := str(team[i].get("item", ""))
				team[i] = {"species": "chatot", "level": lv, "nick": "Charo"}
				if item != "":
					team[i]["item"] = item
				WorldSave.add_to_list(g._world, slot, "taken", "trade_chatot")
				WorldSave.add_to_list(g._world, slot, "seen", "chatot")
				WorldSave.add_to_list(g._world, slot, "caught", "chatot")
				_changed(g)
				_say(g, peer, who, "¡Trato hecho! Cuida bien de mi Chatot; ahora tu Buizel está en buenas manos.")
		"name_pick":
			var i := int(arg)
			if who == "Juez de Nombres" and i >= 0 and i < team.size():
				_menu(g, peer, who, "Mmm... %s. Escribe su nuevo apodo (vacío = su nombre de especie)." % mon_label(team[i]), [], 1, "name_set:%d" % i)
		"name_set":
			var i := int(arg)
			if who == "Juez de Nombres" and i >= 0 and i < team.size():
				team[i]["nick"] = WorldSave.clean_name(text, "").left(12)
				_changed(g)
				_say(g, peer, who, "Desde ahora se llama %s. Un gran nombre." % mon_label(team[i]))
		"fossil":
			if who == "Dra. Fósil" and LifeData.FOSSILS.has(arg) and _count(g, peer, arg) > 0:
				if not WorldSave.has_room(g._world, slot):
					_say(g, peer, who, "No tienes sitio ni en el equipo ni en el PC.")
					return
				var sp: String = LifeData.FOSSILS[arg]
				WorldSave.add_item(g._world, slot, arg, -1)
				WorldSave.add_caught(g._world, slot, sp, LifeData.FOSSIL_LEVEL, {"met": str((g._players[peer] as Dictionary)["map"]), "ml": LifeData.FOSSIL_LEVEL})
				WorldSave.add_to_list(g._world, slot, "seen", sp)
				WorldSave.add_to_list(g._world, slot, "caught", sp)
				_changed(g)
				_say(g, peer, who, "¡Ha revivido %s!" % BattleData.species_name(sp))
		"ug":
			_ug_act(g, peer, arg, extra)
		"dig":
			_dig_hit(g, peer, arg, int(extra))
		"shop":
			if who == "Tratante de Esferas":
				_sphere_buy(g, peer, arg, extra)


static func _herb_price(h: Array) -> int:
	return int(h[1]) / (2 if weekday() == 0 else 1)


static func _buy(g: Node, peer: int, item: String, price: int, who: String) -> void:
	var slot := _slot(g, peer)
	if WorldSave.money(g._world, slot) < price or _count(g, peer, item) >= 99:
		_say(g, peer, who, "No te alcanza.")
		return
	WorldSave.add_money(g._world, slot, -price)
	WorldSave.add_item(g._world, slot, item, 1)
	_changed(g)
	_say(g, peer, who, "Aquí tienes: %s." % ItemData.item_name(item))


static func _chatot_menu(g: Node, peer: int) -> void:
	var who := "Intercambista Charo"
	if WorldSave.taken(g._world, _slot(g, peer), "trade_chatot"):
		_say(g, peer, who, "¿Cómo está mi Chatot? Seguro que no para de hablar.")
		return
	var opts: Array = []
	var team: Array = WorldSave.slot_data(g._world, _slot(g, peer))["team"]
	for i in team.size():
		if team[i]["species"] == "buizel":
			opts.append(["Dar %s" % mon_label(team[i]), "chatot:%d" % i])
	_menu(g, peer, who, "Busco un Buizel. A cambio te doy mi Chatot." , opts)


# ---------------------------------------------------------------- bayas

static func grow_seconds(e: Dictionary) -> float:
	var f: float = LifeData.MULCH[e["mulch"]][0] if e.get("mulch", "") != "" else 1.0
	return float(LifeData.BERRY_HOURS[e["berry"]]) * 3600.0 * f


static func stage_of(e: Dictionary) -> int:
	return clampi(int((now() - float(e["t0"])) / grow_seconds(e) * 4.0), 0, 4)


static func _thirsty(e: Dictionary) -> bool:
	return stage_of(e) < 4 and int(e["water"]) < 4 and now() - float(e["watered"]) >= grow_seconds(e) / 4.0


static func yield_of(e: Dictionary) -> int:
	var n := 2 + int(e["water"])
	if e.get("mulch", "") != "":
		n += int(LifeData.MULCH[e["mulch"]][1])
	if weekday() == 1 or weekday() == 4:
		n += 1
	return n


static func _plot_menu(g: Node, peer: int, i: int) -> void:
	var s := state(g)
	var opts: Array = []
	if not s["plots"].has(str(i)):
		var mulch: String = g._plot_mulch.get(i, "")
		for b in LifeData.BERRY_HOURS:
			if _count(g, peer, b) > 0:
				opts.append(["Plantar %s (%d h)" % [ItemData.item_name(b), LifeData.BERRY_HOURS[b]], "plant:" + str(b)])
		if mulch == "":
			for m in LifeData.MULCH:
				if _count(g, peer, m) > 0:
					opts.append(["Echar %s" % ItemData.item_name(m), "mulch:" + str(m)])
		var text := "Tierra blanda." + ("" if mulch == "" else " Tiene %s." % ItemData.item_name(mulch))
		if opts.is_empty():
			text += " Necesitas una baya para plantar."
		_menu(g, peer, "Parcela", text, opts)
		return
	var e: Dictionary = s["plots"][str(i)]
	var st := stage_of(e)
	var text := "%s\n%s." % [ItemData.item_name(e["berry"]), LifeData.BERRY_STAGES[st]]
	if st == 4:
		opts.append(["Cosechar (%d)" % yield_of(e), "harvest"])
	else:
		var left := int(ceil((grow_seconds(e) - (now() - float(e["t0"]))) / 3600.0))
		text += " Faltan unas %d h." % left
		text += " La tierra está seca." if _thirsty(e) else " La tierra está húmeda."
		if _thirsty(e) and _keys(g, peer).has("sprayduck"):
			opts.append(["Regar con la Psyducadera", "water"])
	_menu(g, peer, "Parcela", text, opts)


static func _plot_act(g: Node, peer: int, i: int, cmd: String, arg: String) -> void:
	var s := state(g)
	var key := str(i)
	var slot := _slot(g, peer)
	match cmd:
		"mulch":
			if not s["plots"].has(key) and LifeData.MULCH.has(arg) and _count(g, peer, arg) > 0 and not g._plot_mulch.has(i):
				WorldSave.add_item(g._world, slot, arg, -1)
				g._plot_mulch[i] = arg
				_changed(g)
				_plot_menu(g, peer, i)
		"plant":
			if not s["plots"].has(key) and LifeData.BERRY_HOURS.has(arg) and _count(g, peer, arg) > 0:
				WorldSave.add_item(g._world, slot, arg, -1)
				s["plots"][key] = {"berry": arg, "t0": now(), "water": 0, "watered": 0.0, "mulch": str(g._plot_mulch.get(i, ""))}
				g._plot_mulch.erase(i)
				_changed(g)
				sync(g)
				_plot_menu(g, peer, i)
		"water":
			if s["plots"].has(key) and _thirsty(s["plots"][key]) and _keys(g, peer).has("sprayduck"):
				s["plots"][key]["water"] = int(s["plots"][key]["water"]) + 1
				s["plots"][key]["watered"] = now()
				_changed(g)
				_say(g, peer, "Parcela", "¡Regaste la planta! Dará más bayas.")
		"harvest":
			if s["plots"].has(key) and stage_of(s["plots"][key]) == 4:
				var e: Dictionary = s["plots"][key]
				var n := yield_of(e)
				WorldSave.add_item(g._world, slot, e["berry"], n)
				s["plots"].erase(key)
				_changed(g)
				sync(g)
				_say(g, peer, "Parcela", "Cosechaste %d de %s." % [n, ItemData.item_name(e["berry"])])


# ---------------------------------------------------------------- miel y salvajes especiales

static func _tree_menu(g: Node, peer: int, t: int) -> void:
	var pub: Dictionary = public_state(g)["honey"]
	if not pub.has(str(t)):
		var opts: Array = [["Untar Miel", "honey"]] if _count(g, peer, "honey") > 0 else []
		_menu(g, peer, "Árbol de miel", "La corteza huele dulce." + ("" if not opts.is_empty() else " Con Miel atraería algo."), opts)
		return
	if int(pub[str(t)]) == 1:
		var left := LifeData.HONEY_HOURS - float(state(g)["honey"][str(t)]["h"]) / 3600.0
		_say(g, peer, "Árbol de miel", "La miel sigue ahí. Faltan unas %d h." % int(ceil(left)))
		return
	var sp := roll_honey(randf())
	if sp == "":
		state(g)["honey"].erase(str(t))
		g._dirty = true
		sync(g)
		_say(g, peer, "Árbol de miel", "No apareció ningún Pokémon.")
		return
	if _wild(g, peer, sp, randi_range(8, 16)):
		state(g)["honey"].erase(str(t))
		g._dirty = true
		sync(g)


static func roll_honey(roll: float) -> String:
	var acc := 0.0
	for e in LifeData.HONEY_TABLE:
		acc += float(e[1])
		if roll * 100.0 < acc:
			return str(e[0])
	return ""


static func _wild(g: Node, peer: int, species: String, level: int) -> bool:
	var solo: int = 0 if g.follower != 0 else peer
	if g._players.size() < 2 or not WorldSave.has_team(g._world, _slot(g, peer)):
		g._send(peer, "_c_notice", ["Algo se mueve... Vuelve con tu compañero conectado y un Pokémon."])
		return false
	var peers: Dictionary = g._peers_for(solo)
	if peers.is_empty():
		return false
	_close(g, peer)
	var enemies: Array = [{"species": species, "level": level}]
	g._begin_battle(peers, enemies, true, false)
	return true


static func _drifloon_here(g: Node) -> bool:
	return weekday() == LifeData.DRIFLOON_DAY and g._director.step >= StoryData.BOSQUE \
		and str(state(g).get("drifloon_done", "")) != today()


# ---------------------------------------------------------------- subsuelo

static func _fill_spots(g: Node) -> void:
	var m := MapData.get_map(LifeData.UG_MAP)
	if m == null:
		return
	var guard := 0
	while g._ug_spots.size() < LifeData.UG_SPOTS and guard < 500:
		guard += 1
		var t := Vector2i(randi_range(3, m.width() - 4), randi_range(3, m.height() - 4))
		var open := true
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				open = open and m.tile_at(t + Vector2i(dx, dy)) == "_"
		if open and not g._ug_spots.has([t.x, t.y]) and not _occupied(g, m.id, t):
			g._ug_spots.append([t.x, t.y])


static func _occupied(g: Node, map_id: String, t: Vector2i) -> bool:
	for id in g._players:
		if str(g._players[id]["map"]) == map_id and Vector2i(g._players[id]["tile"]).distance_to(t) < 2.0:
			return true
	return m_npc(map_id, t)


static func m_npc(map_id: String, t: Vector2i) -> bool:
	return MapData.get_map(map_id).npc_index_at(t) >= 0


static func _teleport(g: Node, peer: int, map_id: String, tile: Vector2i, facing: Vector2i = Vector2i.DOWN) -> bool:
	var dest: Vector2i = g._free_tile_near(map_id, tile, peer)
	if dest.x < 0:
		return false
	g._set_follower(0)
	g._place_player(g._players[peer], map_id, dest, facing)
	g._dirty = true
	return true


static func use_kit(g: Node, peer: int) -> void:
	var p: Dictionary = g._players[peer]
	var map_id := str(p["map"])
	var s := state(g)
	if not _keys(g, peer).has("explorer_kit"):
		return
	if map_id == LifeData.UG_MAP or LifeData.BASE_MAPS.has(map_id):
		var opts: Array = [["Subir a la superficie", "ug:exit"]]
		var slot := _slot(g, peer)
		if map_id == LifeData.UG_MAP:
			opts.append(["Hacer aquí mi base secreta", "ug:base"])
		for t in LifeData.TRAPS:
			if _count(g, peer, "trap_" + t) > 0:
				opts.append(["Poner %s aquí (%d)" % [LifeData.TRAPS[t][0], _count(g, peer, "trap_" + t)], "ug:trap:" + t])
		_menu(g, peer, "Equipo Explorador", "Esferas: %d    Banderas capturadas: %d a %d" % [s["spheres"][slot], s["score"][slot], s["score"][1 - slot]], opts)
		return
	if MapData.get_map(map_id).kind != "exterior" or p["moving"]:
		g._send(peer, "_c_notice", ["Solo se puede bajar al aire libre."])
		return
	var from: Vector2i = p["tile"]
	var m := MapData.get_map(LifeData.UG_MAP)
	if _teleport(g, peer, LifeData.UG_MAP, m.spawn_for(_slot(g, peer))):
		s["return"][_slot(g, peer)] = [map_id, from.x, from.y]
		_fill_spots(g)
		sync(g)


static func _ug_act(g: Node, peer: int, what: String, arg: String) -> void:
	var p: Dictionary = g._players[peer]
	var map_id := str(p["map"])
	var slot := _slot(g, peer)
	var s := state(g)
	if what == "enter":
		use_kit(g, peer)
		return
	if what == "leave" or what == "deco":
		leave_or_deco(g, peer, what, arg)
		return
	if map_id != LifeData.UG_MAP and not LifeData.BASE_MAPS.has(map_id):
		return
	var here: Vector2i = p["tile"]
	match what:
		"exit":
			var r: Array = s["return"][slot]
			var dest_map := str(r[0]) if not r.is_empty() else "ciudad_vetusta"
			var dest := Vector2i(int(r[1]), int(r[2])) if not r.is_empty() else Vector2i(3, 24)
			if _teleport(g, peer, dest_map, dest):
				_drop_flag(g, slot)
				_close(g, peer)
				sync(g)
		"base":
			if map_id != LifeData.UG_MAP or p["moving"]:
				return
			var at: Vector2i = here + p["facing"]
			var m := MapData.get_map(map_id)
			if m.tile_at(at) != "_" or solid(g, map_id, at) or m.npc_index_at(at) >= 0:
				_say(g, peer, "Base secreta", "Mira hacia un sitio despejado.")
				return
			s["bases"][slot]["at"] = [at.x, at.y]
			_changed(g)
			sync(g)
			_say(g, peer, "Base secreta", "¡Base excavada! Pulsa A en la entrada para pasar. Dentro está tu bandera.")
		"trap":
			if LifeData.TRAPS.has(arg) and _count(g, peer, "trap_" + arg) > 0 and (s["traps"] as Array).size() < 20:
				WorldSave.add_item(g._world, slot, "trap_" + arg, -1)
				s["traps"].append({"map": map_id, "x": here.x, "y": here.y, "type": arg, "owner": slot})
				_changed(g)
				_say(g, peer, "Trampa", "Escondiste la trampa bajo tus pies. Tu compañero no la verá.")


## Al terminar un paso: trampas del otro jugador.
static func stepped(g: Node, peer: int) -> void:
	if g._world.is_empty() or not g._world.has("life"):
		return
	var p: Dictionary = g._players[peer]
	var slot := _slot(g, peer)
	var traps: Array = state(g)["traps"]
	for i in traps.size():
		var t: Dictionary = traps[i]
		if t["owner"] == slot or t["map"] != str(p["map"]) or Vector2i(int(t["x"]), int(t["y"])) != Vector2i(p["tile"]):
			continue
		traps.remove_at(i)
		if t["type"] == "stun":
			p["stun_until"] = Time.get_ticks_msec() + int(LifeData.STUN_SEC * 1000)
			g._send(peer, "_c_notice", ["¡Una red! No puedes moverte unos segundos."])
		else:
			var m := MapData.get_map(str(p["map"]))
			_teleport(g, peer, m.id, m.spawn_for(slot))
			g._send(peer, "_c_notice", ["¡Un torbellino te lanzó lejos!"])
		var other: int = g._partner_of(peer)
		if other != 0:
			g._send(other, "_c_notice", ["¡Tu compañero cayó en tu trampa!"])
		g._dirty = true
		return


static func _enter_base(g: Node, peer: int, i: int) -> void:
	var m := MapData.get_map(LifeData.BASE_MAPS[i])
	_teleport(g, peer, m.id, m.spawn_for(_slot(g, peer)), Vector2i.UP)


static func _drop_flag(g: Node, slot: int) -> void:
	state(g)["carry"][slot] = false


static func _flag(g: Node, peer: int, base: int) -> void:
	var s := state(g)
	var slot := _slot(g, peer)
	if base != slot:
		if s["carry"][slot]:
			_say(g, peer, "Bandera", "Ya la llevas. ¡Corre a tu base!")
		else:
			s["carry"][slot] = true
			sync(g)
			_say(g, peer, "Bandera", "¡Tomaste la bandera de tu compañero! Llévala hasta la tuya sin subir a la superficie.")
			var other: int = g._partner_of(peer)
			if other != 0:
				g._send(other, "_c_notice", ["¡Te robaron la bandera!"])
		return
	if s["carry"][slot]:
		s["carry"][slot] = false
		s["score"][slot] = int(s["score"][slot]) + 1
		s["spheres"][slot] = int(s["spheres"][slot]) + 15
		_changed(g)
		sync(g)
		_say(g, peer, "Bandera", "¡Capturaste la bandera! Ganas 15 esferas.")
		return
	var opts: Array = []
	for d in LifeData.DECOS.size():
		if not (s["bases"][slot]["decos"] as Array).has(d):
			opts.append(["Poner %s (%d esferas)" % [LifeData.DECOS[d][0], LifeData.DECOS[d][1]], "ug:deco:%d" % d])
	opts.append(["Salir de la base", "ug:leave"])
	_menu(g, peer, "Tu bandera", "Esferas: %d    Capturas: %d" % [s["spheres"][slot], s["score"][slot]], opts)


static func leave_or_deco(g: Node, peer: int, what: String, arg: String) -> void:
	var slot := _slot(g, peer)
	var p: Dictionary = g._players[peer]
	var base := LifeData.BASE_MAPS.find(str(p["map"]))
	if base < 0:
		return
	var s := state(g)
	if what == "leave":
		var at: Array = s["bases"][base]["at"]
		var m := MapData.get_map(LifeData.UG_MAP)
		var dest := Vector2i(int(at[0]), int(at[1])) + Vector2i.DOWN if not at.is_empty() else m.spawn_for(slot)
		if _teleport(g, peer, m.id, dest):
			_close(g, peer)
	elif what == "deco" and base == slot:
		var d := int(arg)
		var decos: Array = s["bases"][slot]["decos"]
		if d >= 0 and d < LifeData.DECOS.size() and not decos.has(d) and decos.size() < LifeData.DECO_TILES.size() \
				and int(s["spheres"][slot]) >= LifeData.DECOS[d][1]:
			s["spheres"][slot] = int(s["spheres"][slot]) - LifeData.DECOS[d][1]
			decos.append(d)
			_changed(g)
			sync(g)
			_say(g, peer, "Base secreta", "Colocaste: %s." % LifeData.DECOS[d][0])
		else:
			_say(g, peer, "Base secreta", "No te alcanzan las esferas.")


static func _sphere_shop(g: Node, peer: int) -> void:
	var opts: Array = []
	for t in LifeData.TRAPS:
		opts.append(["%s (%d esferas)" % [LifeData.TRAPS[t][0], LifeData.TRAPS[t][1]], "shop:trap:" + str(t)])
	for f in [["super_potion", 8], ["revive", 14], ["ultra_ball", 20]]:
		opts.append(["%s (%d esferas)" % [ItemData.item_name(f[0]), f[1]], "shop:item:" + str(f[0])])
	_menu(g, peer, "Tratante de Esferas", "Cambio cosas por esferas. Tienes %d." % state(g)["spheres"][_slot(g, peer)], opts)


static func _sphere_buy(g: Node, peer: int, kind: String, id: String) -> void:
	var prices := {"super_potion": 8, "revive": 14, "ultra_ball": 20}
	var price := 0
	var item := ""
	if kind == "trap" and LifeData.TRAPS.has(id):
		price = LifeData.TRAPS[id][1]
		item = "trap_" + id
	elif kind == "item" and prices.has(id):
		price = prices[id]
		item = id
	var slot := _slot(g, peer)
	var s := state(g)
	if item == "" or int(s["spheres"][slot]) < price or _count(g, peer, item) >= 99:
		_say(g, peer, "Tratante de Esferas", "No te alcanzan las esferas.")
		return
	s["spheres"][slot] = int(s["spheres"][slot]) - price
	WorldSave.add_item(g._world, slot, item, 1)
	_changed(g)
	_sphere_shop(g, peer)


# ---------------------------------------------------------------- minado (cooperativo: comparten la pared)

static func new_wall() -> Dictionary:
	var depth: Array = []
	for i in LifeData.WALL_W * LifeData.WALL_H:
		depth.append([1, 2, 2, 3].pick_random())
	var items: Array = []
	var used := {}
	var total := 0
	for t in LifeData.TREASURES:
		total += _weight(t)
	var guard := 0
	var want := randi_range(2, 4)
	while items.size() < want and guard < 100:
		guard += 1
		var roll := randi() % total
		var pick: Array = []
		for t in LifeData.TREASURES:
			roll -= _weight(t)
			if roll < 0:
				pick = t
				break
		var x := randi() % (LifeData.WALL_W - int(pick[1]) + 1)
		var y := randi() % (LifeData.WALL_H - int(pick[2]) + 1)
		var cells: Array = []
		for dx in int(pick[1]):
			for dy in int(pick[2]):
				cells.append((y + dy) * LifeData.WALL_W + x + dx)
		if cells.any(func(c): return used.has(c)):
			continue
		for c in cells:
			used[c] = items.size()
		items.append({"id": pick[0], "cells": cells, "got": false})
	return {"depth": depth, "items": items, "used": used, "life": LifeData.WALL_LIFE, "peers": [], "log": "Algo brilla dentro."}


static func _weight(t: Array) -> int:
	var w := int(t[3])
	if weekday() == 2 and str(t[0]).ends_with("fossil"):
		w *= 3
	if weekday() == 3 and str(t[0]).begins_with("sphere"):
		w *= 2
	return w


static func _dig_open(g: Node, peer: int, tile: Vector2i) -> void:
	var key := "%d,%d" % [tile.x, tile.y]
	if not g._ug_walls.has(key):
		g._ug_walls[key] = new_wall()
	var w: Dictionary = g._ug_walls[key]
	if not w["peers"].has(peer):
		w["peers"].append(peer)
	_dig_show(g, key, peer, "pick")


static func treasure_name(id: String) -> String:
	if LifeData.SPHERES.has(id):
		return "%d esferas" % LifeData.SPHERES[id]
	return ItemData.item_name(id)


static func _dig_show(g: Node, key: String, peer: int, tool: String) -> void:
	var w: Dictionary = g._ug_walls[key]
	var opts: Array = []
	for i in LifeData.WALL_W * LifeData.WALL_H:
		var d := int(w["depth"][i])
		var label := ""
		var color: String = ["6d5138", "8a6a48", "a9875c", "c4a272"][d]
		if d == 0:
			color = "3a2c22"
			if w["used"].has(i):
				var id := str(w["items"][w["used"][i]]["id"])
				color = "d8e6ff" if LifeData.SPHERES.has(id) else ("e8c15a" if LifeData.FOSSILS.has(id) else "e8789a")
				label = "●" if LifeData.SPHERES.has(id) else "◆"
		opts.append([label, "dig:%s:%d" % [key + "/" + tool, i], color])
	var other := "Martillo" if tool == "pick" else "Pico"
	opts.append(["Cambiar a %s" % other, "dig:%s/%s:-1" % [key, "hammer" if tool == "pick" else "pick"], "4e72b8"])
	_menu(g, peer, "Pared: aguante %d" % int(w["life"]), "%s   Herramienta: %s." % [w["log"], "Pico" if tool == "pick" else "Martillo"], opts, LifeData.WALL_W)
	g._ug_tool[peer] = tool


static func _dig_hit(g: Node, peer: int, spec: String, cell: int) -> void:
	var key := spec.get_slice("/", 0)
	var tool := "hammer" if spec.get_slice("/", 1) == "hammer" else "pick"
	if not g._ug_walls.has(key) or not g._ug_walls[key]["peers"].has(peer) or str(g._players[peer]["map"]) != LifeData.UG_MAP:
		_close(g, peer)
		return
	var w: Dictionary = g._ug_walls[key]
	if cell < 0 or cell >= LifeData.WALL_W * LifeData.WALL_H:
		_dig_show(g, key, peer, tool)
		return
	var cx := cell % LifeData.WALL_W
	var cy := cell / LifeData.WALL_W
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var dist: int = absi(dx) + absi(dy)
			var x: int = cx + dx
			var y: int = cy + dy
			if x < 0 or y < 0 or x >= LifeData.WALL_W or y >= LifeData.WALL_H :
				continue
			var power := 2 if tool == "hammer" and dist == 0 else 1
			if tool == "pick" and dist != 0:
				continue
			var i: int = y * LifeData.WALL_W + x
			w["depth"][i] = maxi(0, int(w["depth"][i]) - power)
	w["life"] = int(w["life"]) - (3 if tool == "hammer" else 1)
	for it in w["items"]:
		if not it["got"] and (it["cells"] as Array).all(func(c): return int(w["depth"][c]) == 0):
			it["got"] = true
			for q in w["peers"]:
				if g._players.has(q):
					var slot := _slot(g, q)
					if LifeData.SPHERES.has(it["id"]):
						state(g)["spheres"][slot] = int(state(g)["spheres"][slot]) + LifeData.SPHERES[it["id"]]
					else:
						WorldSave.add_item(g._world, slot, it["id"], 1)
			w["log"] = "¡Sacaron %s!" % treasure_name(it["id"])
			_changed(g, false)
	var done: bool = (w["items"] as Array).all(func(it): return it["got"])
	if done or int(w["life"]) <= 0:
		var found: Array = (w["items"] as Array).filter(func(it): return it["got"]).map(func(it): return treasure_name(it["id"]))
		var text := ("¡Todo desenterrado!" if done else "¡La pared se derrumbó!") + "\n" + ("Obtuvieron: %s." % ", ".join(found) if not found.is_empty() else "No sacaron nada.")
		for q in w["peers"]:
			if g._players.has(q):
				_say(g, q, "Minado", text)
		g._ug_walls.erase(key)
		g._ug_spots.erase([int(key.get_slice(",", 0)), int(key.get_slice(",", 1))])
		_changed(g)
		_fill_spots(g)
		sync(g)
		return
	for q in w["peers"]:
		if g._players.has(q) and str(g._players[q]["map"]) == LifeData.UG_MAP:
			_dig_show(g, key, q, tool if q == peer else str(g._ug_tool.get(q, "pick")))
