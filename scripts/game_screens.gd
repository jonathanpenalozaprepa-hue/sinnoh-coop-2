class_name GameScreens
extends RefCounted
## Pantallas de mochila, PC y Pokedex con el reparto clasico de la saga. `w` es la escena del mundo.

const GOLD := Color(1.0, 0.84, 0.42)
const SOFT := Color(0.80, 0.85, 0.95)
const POCKETS := ["Objetos", "Medicinas", "Poké Balls", "MT y MO", "Bayas", "Clave"]
const POCKET_COLORS := [Color(0.30, 0.55, 0.80), Color(0.85, 0.40, 0.55), Color(0.80, 0.30, 0.28),
	Color(0.55, 0.45, 0.80), Color(0.30, 0.65, 0.40), Color(0.80, 0.62, 0.25)]


class Icon extends Control:
	var species := ""
	var shiny := false
	var accessory := ""

	func _init(sp: String, side: float) -> void:
		species = sp
		custom_minimum_size = Vector2(side, side)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		_draw_species()
		if accessory != "":
			var s := minf(size.x, size.y)
			draw_set_transform((size - Vector2(s, s)) * 0.5)
			Accessories.draw(self, accessory, s)

	func _draw_species() -> void:
		if species == "":
			return
		var side := minf(size.x, size.y)
		var at := (size - Vector2(side, side)) * 0.5
		var tex: Texture2D = PokemonArt.texture(species, false, shiny)
		if tex != null:
			draw_texture_rect(tex, Rect2(at, Vector2(side, side)), false)
			return
		var types: Array = (BattleData.SPECIES.get(species, {}) as Dictionary).get("types", ["normal"])
		var color := BattleUi.type_color(str(types[0]))
		var c := size * 0.5 + Vector2(0, side * 0.06)
		draw_circle(c, side * 0.38, color.darkened(0.35))
		draw_circle(c, side * 0.34, color)
		draw_circle(c + Vector2(0, side * 0.10), side * 0.18, color.lightened(0.35))
		for dx in [-0.13, 0.13]:
			draw_circle(c + Vector2(side * dx, -side * 0.10), side * 0.06, Color.WHITE)
			draw_circle(c + Vector2(side * dx, -side * 0.09), side * 0.03, Color.BLACK)


# ---------------------------------------------------------------- piezas comunes

static func _label(text: String, font_size: int, color := Color.WHITE, width := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _button(text: String, action: Callable, min_size: Vector2, font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.clip_text = true
	PixelUi.style_button(b, font_size)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	return b


static func _cell(bg: Color, border: Color, action: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := BattleUi.flat(bg, border, 3, 8)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(action)
	return b


static func _panel(color: Color, min_size: Vector2) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	var style := BattleUi.flat(color, color.lightened(0.35), 3, 10)
	style.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


static func _scroll(parent: Control, min_size: Vector2) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = min_size
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	s.add_child(v)
	return v


static func _header(root: VBoxContainer, title: String, w: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := _label(title, 26, GOLD)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(_button("Cerrar", w._close_sheet, Vector2(140, 52)))
	root.add_child(row)
	return row


static func _columns(root: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	root.add_child(h)
	return h


static func _name_of(md: Dictionary) -> String:
	return ("★ " if int(md.get("sh", 0)) == 1 else "") + _plain_name(md)


static func _plain_name(md: Dictionary) -> String:
	var nick := str(md.get("nick", ""))
	return nick if nick != "" else BattleData.species_name(str(md["species"]))


static func _types_row(sp: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for t in (BattleData.SPECIES.get(sp, {}) as Dictionary).get("types", []):
		row.add_child(BattleUi.pill(BattleUi.type_name(str(t)), BattleUi.type_color(str(t)), 16))
	return row


static func medals(info: Dictionary) -> String:
	var got: PackedStringArray = []
	if info.get("badge", false):
		got.append("Lignito")
	if info.get("badge2", false):
		got.append("Bosque")
	return "Medallas: " + (", ".join(got) if not got.is_empty() else "ninguna")


# ---------------------------------------------------------------- tienda

static func shop(w: Node, info: Dictionary, root: VBoxContainer) -> void:
	var money := int(info.get("money", 0))
	var header := _header(root, "Tienda      Dinero %d" % money, w)
	for sell in [false, true]:
		var tab := _cell(Color(0.20, 0.42, 0.62) if w._shop_sell == sell else Color(0.14, 0.18, 0.30),
			GOLD if w._shop_sell == sell else Color(1, 1, 1, 0.20), w._shop_tab.bind(sell), Vector2(150, 52))
		tab.text = "Vender" if sell else "Comprar"
		tab.add_theme_font_size_override("font_size", 22)
		header.add_child(tab)
		header.move_child(tab, header.get_child_count() - 2)

	var bag: Dictionary = info.get("bag", {})
	var owned := func(id: String) -> int:
		return int(info.get("balls", 0)) if id == "ball" else int(bag.get(id, 0))
	var ids: Array = []
	if w._shop_sell:
		for id in bag:
			if int(bag[id]) > 0 and int(ItemData.info(str(id)).get("sell", 0)) > 0:
				ids.append(str(id))
	else:
		ids = ItemData.shop_stock(w._map.id if w._map != null else "", bool(info.get("badge", false)))
		# juntos por bolsillo: Poke Balls primero, luego medicinas y lo demas
		var rank := [2, 1, 0, 3, 4, 5]
		var order: Array = ids.duplicate()
		ids.sort_custom(func(a, b):
			var ra: int = rank[pocket_of(a)]
			var rb: int = rank[pocket_of(b)]
			return ra < rb if ra != rb else order.find(a) < order.find(b))

	var columns := _columns(root)
	var left := _panel(Color(0.10, 0.14, 0.26), Vector2(560, 470))
	columns.add_child(left.get_parent())
	var list := _scroll(left, Vector2(540, 450))
	w._shop_list = list.get_parent()
	if ids.is_empty():
		list.add_child(_label("No tienes nada para vender." if w._shop_sell else "No hay nada a la venta.", 20, SOFT))
	for id in ids:
		var price := int(ItemData.info(id).get("sell" if w._shop_sell else "price", 0))
		var row := _cell(Color(0.24, 0.34, 0.60) if w._sheet_item == id else Color(0.16, 0.21, 0.38),
			GOLD if w._sheet_item == id else Color(1, 1, 1, 0.12), w._shop_select.bind(id), Vector2(530, 60))
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		var name_label := _label(ItemData.item_name(id), 21)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(_label("x%d" % owned.call(id), 18, SOFT))
		var cost := _label(str(price), 22, GOLD if w._shop_sell or money >= price else Color(1.0, 0.45, 0.40))
		cost.custom_minimum_size = Vector2(90, 0)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(cost)
		row.add_child(line)
		list.add_child(row)
	list.get_parent().set_deferred("scroll_vertical", w._shop_scroll)

	var right := _panel(Color(0.12, 0.17, 0.32), Vector2(400, 470))
	columns.add_child(right.get_parent())
	var selected: String = w._sheet_item
	if selected == "" or not ids.has(selected):
		right.add_child(_label("Toca un objeto para ver qué hace.", 20, SOFT, 370))
		return
	var unit := int(ItemData.info(selected).get("sell" if w._shop_sell else "price", 0))
	var most: int = owned.call(selected) if w._shop_sell else mini(99 - owned.call(selected), money / maxi(1, unit))
	var qty: int = clampi(w._shop_qty, 1, maxi(1, most))
	w._shop_qty = qty
	right.add_child(_label(ItemData.item_name(selected), 26, GOLD, 370))
	var desc := _label(str(ItemData.info(selected).get("desc", "")), 19, Color.WHITE, 370)
	desc.custom_minimum_size = Vector2(370, 130)
	right.add_child(desc)
	right.add_child(_label("Tienes %d" % owned.call(selected), 18, SOFT))
	var amount := HBoxContainer.new()
	amount.alignment = BoxContainer.ALIGNMENT_CENTER
	amount.add_theme_constant_override("separation", 8)
	amount.add_child(_button("-10", w._shop_amount.bind(qty - 10), Vector2(70, 58)))
	amount.add_child(_button("-1", w._shop_amount.bind(qty - 1), Vector2(64, 58)))
	var count := _label(str(qty), 30, GOLD)
	count.custom_minimum_size = Vector2(60, 0)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.add_child(count)
	amount.add_child(_button("+1", w._shop_amount.bind(qty + 1), Vector2(64, 58)))
	amount.add_child(_button("+10", w._shop_amount.bind(qty + 10), Vector2(70, 58)))
	right.add_child(amount)
	right.add_child(_label("Total: %d" % (unit * qty), 24, Color.WHITE))
	var confirm := _button("Vender" if w._shop_sell else "Comprar", w._shop_confirm, Vector2(370, 66), 26)
	confirm.disabled = most < 1
	right.add_child(confirm)
	if most < 1 and not w._shop_sell:
		right.add_child(_label("No te alcanza o ya tienes 99.", 18, Color(1.0, 0.55, 0.50), 370))


# ---------------------------------------------------------------- mochila

static func pocket_of(id: String) -> int:
	var d := ItemData.info(id)
	if DexData.MACHINES.has(id):
		return 3
	if d.has("berry"):
		return 4
	if d.has("ball"):
		return 2
	if ItemData.is_medicine(id) and not d.has("stone") or d.has("ppup"):
		return 1
	return 0


## Entradas [texto, id, accion] del bolsillo abierto.
static func _entries(w: Node, info: Dictionary) -> Array:
	var out: Array = []
	var bag: Dictionary = info.get("bag", {})
	var pocket: int = w._pocket
	if pocket == 2 and int(info.get("balls", 0)) > 0:
		out.append(["Poké Ball   x%d" % int(info.get("balls", 0)), "ball", w._select_item.bind("ball")])
	for id in bag:
		if int(bag[id]) > 0 and pocket_of(str(id)) == pocket and str(id) != "ball":
			out.append(["%s   x%d" % [ItemData.item_name(str(id)), int(bag[id])], str(id), w._select_item.bind(str(id))])
	for k in info.get("keys", []):
		var key := str(k)
		if key == "corte":
			out.append([ItemData.item_name("hm01"), "hm01", w._select_item.bind("hm01")])
			continue
		if key == "golpe_roca":
			if pocket == 3:
				out.append([ItemData.item_name("hm06"), "hm06", w._select_item.bind("hm06")])
		elif pocket == 5:
			var text := str(w.KEY_USES[key]) if w.KEY_USES.has(key) else str(ItemData.KEY_ITEMS.get(key, key))
			var action: Callable = w._use_key.bind(key) if w.KEY_USES.has(key) else func(): pass
			out.append([text, "", action])
	if pocket == 0:
		var team: Array = info.get("team", [])
		for i in team.size():
			var held := str((team[i] as Dictionary).get("item", ""))
			if held != "":
				out.append(["Quitar %s a %s" % [ItemData.item_name(held), _name_of(team[i])], "",
					Game.request_item.bind("take", "", i)])
	return out


static func bag(w: Node, info: Dictionary, root: VBoxContainer) -> void:
	_header(root, "Mochila      Dinero %d      Medallas: %s" % [int(info.get("money", 0)),
		medals(info).trim_prefix("Medallas: ")], w)
	var pocket: int = w._pocket
	var color: Color = POCKET_COLORS[pocket]
	var columns := _columns(root)
	var left := _panel(color.darkened(0.55), Vector2(340, 480))
	columns.add_child(left.get_parent())
	var arrows := HBoxContainer.new()
	arrows.add_child(_button("◀", w._change_pocket.bind(-1), Vector2(64, 56), 24))
	var name_label := _label(POCKETS[pocket], 24, GOLD)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrows.add_child(name_label)
	arrows.add_child(_button("▶", w._change_pocket.bind(1), Vector2(64, 56), 24))
	left.add_child(arrows)
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in POCKETS.size():
		var dot := ColorRect.new()
		dot.color = POCKET_COLORS[i] if i == pocket else Color(1, 1, 1, 0.25)
		dot.custom_minimum_size = Vector2(22, 8)
		dots.add_child(dot)
	left.add_child(dots)
	var selected: String = w._sheet_item
	if selected == "":
		left.add_child(_label("Toca un objeto para usarlo o dárselo a un Pokémon.", 18, SOFT, 320))
	else:
		left.add_child(_label(ItemData.item_name(selected), 24, GOLD, 320))
		left.add_child(_label(str(ItemData.info(selected).get("desc", "")), 20, Color.WHITE, 320))

	var right := _panel(color.darkened(0.70), Vector2(620, 480))
	columns.add_child(right.get_parent())
	if selected != "":
		_bag_targets(w, info, right, selected)
		return
	var list := _scroll(right, Vector2(600, 460))
	var entries := _entries(w, info)
	if entries.is_empty():
		list.add_child(_label("Este bolsillo está vacío.", 20, SOFT))
	for e in entries:
		var b := _button(str(e[0]), e[2], Vector2(590, 54))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)


## Equipo al que se le puede usar o dar el objeto elegido.
static func _bag_targets(w: Node, info: Dictionary, right: VBoxContainer, id: String) -> void:
	right.add_child(_button("Atrás", w._select_item.bind(""), Vector2(160, 52)))
	var list := _scroll(right, Vector2(600, 400))
	var d := ItemData.info(id)
	if d.has("repel") or d.has("escape"):
		list.add_child(_button("Usar", w._field.bind(id), Vector2(590, 56)))
	if id == "ball":
		list.add_child(_label("Se lanza durante el combate.", 20, SOFT, 560))
		return
	var team: Array = info.get("team", [])
	var machine := DexData.MACHINES.has(id)
	for i in team.size():
		var md: Dictionary = team[i]
		var full := WorldSave.max_hp(md)
		var card := _panel(Color(0.12, 0.16, 0.32), Vector2(590, 0))
		var row := HBoxContainer.new()
		row.add_child(Icon.new(str(md["species"]), 56))
		var held := str(md.get("item", ""))
		row.add_child(_label("%s  Nv. %d\nPS %d/%d%s" % [_name_of(md), int(md["level"]), int(md.get("hp", full)), full,
			"   Lleva: %s" % ItemData.item_name(held) if held != "" else ""], 18))
		card.add_child(row)
		var actions := HFlowContainer.new()
		card.add_child(actions)
		if machine:
			if not WorldSave.can_learn(md, id):
				actions.add_child(_label("No puede aprenderlo.", 18, SOFT))
			else:
				var known := WorldSave.known_moves(md)
				if known.size() < 4:
					actions.add_child(_button("Enseñar", w._teach.bind(i, -1), Vector2(180, 50)))
				else:
					for f in known.size():
						actions.add_child(_button("Olvidar %s" % str(DexData.MOVES[known[f]]["name"]), w._teach.bind(i, f),
							Vector2(280, 50), 18))
		else:
			if d.has("ppup"):
				var moves: Array = WorldSave.known_moves(md)
				for f in moves.size():
					actions.add_child(_button("%s  PP %d" % [str(DexData.MOVES[moves[f]]["name"]),
						WorldSave.max_pp(md, str(moves[f]))], w._pp_up.bind(i, f), Vector2(280, 50), 18))
			if ItemData.is_medicine(id):
				actions.add_child(_button("Usar", w._use_on.bind(i), Vector2(180, 50)))
			actions.add_child(_button("Dar", w._give.bind(i), Vector2(180, 50)))
		list.add_child(card.get_parent())


# ---------------------------------------------------------------- PC

static func _slot(w: Node, md: Dictionary, where: String, index: int, min_size: Vector2) -> Button:
	var chosen: bool = w._pc_sel == [where, index]
	var b := _cell(Color(0.20, 0.42, 0.34) if where == "box" else Color(0.16, 0.21, 0.42),
		GOLD if chosen else Color(1, 1, 1, 0.20), w._pc_select.bind(where, index), min_size)
	if md.is_empty():
		b.disabled = true
		b.add_theme_stylebox_override("disabled", BattleUi.flat(Color(0.14, 0.28, 0.24), Color(1, 1, 1, 0.10), 2, 8))
		return b
	var icon := Icon.new(str(md["species"]), 0)
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_bottom = -16
	b.add_child(icon)
	var level := _label("Nv. %d" % int(md["level"]), 14)
	level.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	level.offset_top = -20
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(level)
	return b


static func pc(w: Node, info: Dictionary, root: VBoxContainer) -> void:
	var boxes: Array = info.get("boxes", [])
	var box_index: int = w._box
	var stored: Array = boxes[box_index] if box_index < boxes.size() else []
	var team: Array = info.get("team", [])
	_header(root, "PC de Pokémon", w)
	var columns := _columns(root)

	var party := _panel(Color(0.10, 0.13, 0.26), Vector2(204, 480))
	columns.add_child(party.get_parent())
	party.add_child(_label("Equipo", 22, GOLD))
	var party_grid := GridContainer.new()
	party_grid.columns = 2
	party.add_child(party_grid)
	for i in WorldSave.MAX_TEAM:
		party_grid.add_child(_slot(w, team[i] if i < team.size() else {}, "team", i, Vector2(88, 92)))

	var middle := _panel(Color(0.11, 0.24, 0.20), Vector2(540, 480))
	columns.add_child(middle.get_parent())
	var arrows := HBoxContainer.new()
	arrows.add_child(_button("◀", w._change_box.bind(-1), Vector2(72, 52), 24))
	var title := _label("Caja %d   (%d/%d)" % [box_index + 1, stored.size(), WorldSave.BOX_SIZE], 24, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrows.add_child(title)
	arrows.add_child(_button("▶", w._change_box.bind(1), Vector2(72, 52), 24))
	middle.add_child(arrows)
	var grid := GridContainer.new()
	grid.columns = 6
	middle.add_child(grid)
	for i in WorldSave.BOX_SIZE:
		grid.add_child(_slot(w, stored[i] if i < stored.size() else {}, "box", i, Vector2(84, 76)))

	var side := _panel(Color(0.10, 0.13, 0.26), Vector2(300, 480))
	columns.add_child(side.get_parent())
	var sel: Array = w._pc_sel
	var list: Array = team if not sel.is_empty() and sel[0] == "team" else stored
	if sel.is_empty() or int(sel[1]) >= list.size():
		side.add_child(_label("Toca un Pokémon para ver sus datos.", 20, SOFT, 280))
		return
	var index := int(sel[1])
	var md: Dictionary = list[index]
	var sp := str(md["species"])
	var full := WorldSave.max_hp(md)
	var pc_icon := Icon.new(sp, 80)
	pc_icon.shiny = int(md.get("sh", 0)) == 1
	side.add_child(pc_icon)
	side.add_child(_label("%s  Nv. %d" % [_name_of(md), int(md["level"])], 22, GOLD, 280))
	side.add_child(_types_row(sp))
	var held := str(md.get("item", ""))
	var moves: PackedStringArray = []
	for m in WorldSave.known_moves(md):
		moves.append(str(DexData.MOVES[m]["name"]))
	side.add_child(_label("PS %d/%d\nObjeto: %s\n%s" % [int(md.get("hp", full)), full,
		ItemData.item_name(held) if held != "" else "ninguno", "\n".join(moves)], 18, Color.WHITE, 280))
	side.add_child(_button("Ver datos", w._open_summary.bind("team" if sel[0] == "team" else str(box_index), index), Vector2(280, 52)))
	side.add_child(_button("Liberar", func(): TeamUi.ask_release(w, str(sel[0]), box_index, index), Vector2(280, 48)))
	if sel[0] == "team":
		side.add_child(_button("Dejar en la caja", Game.request_pc.bind(true, index, box_index), Vector2(280, 56)))
	else:
		side.add_child(_button("Sacar al equipo", Game.request_pc.bind(false, box_index, index), Vector2(280, 56)))


# ---------------------------------------------------------------- Pokedex

static func pokedex(w: Node, info: Dictionary, root: VBoxContainer) -> void:
	if not (info.get("keys", []) as Array).has("pokedex"):
		_header(root, "Todavía no tienes la Pokédex", w)
		return
	var seen: Array = info.get("seen", [])
	var caught: Array = info.get("caught", [])
	_header(root, "Pokédex      Vistos %d      Atrapados %d" % [seen.size(), caught.size()], w)
	var by_number: Dictionary = {}
	var last := 0
	var first := ""
	for sp in BattleData.species_ids():
		var n := int(BattleData.SPECIES[sp]["dex"])
		by_number[n] = sp
		if seen.has(sp) or caught.has(sp):
			last = maxi(last, n)
			if first == "" or n < int(BattleData.SPECIES[first]["dex"]):
				first = sp
	if w._dex_sel == "":
		w._dex_sel = first
	var sel: String = w._dex_sel

	var columns := _columns(root)
	var left := _panel(Color(0.45, 0.12, 0.14), Vector2(440, 480))
	columns.add_child(left.get_parent())
	if sel != "" and w._dex_zone:
		var zones := DexZones.of(sel)
		left.add_child(_label("Zona de %s" % BattleData.species_name(sel), 24, GOLD, 420))
		var map := LifeUi.TownMap.new()
		map.marks = zones["places"]
		map.scale = Vector2(0.6, 0.6)
		var frame := Control.new()
		frame.custom_minimum_size = Vector2(420, 305)
		frame.add_child(map)
		left.add_child(frame)
		var shown: Array = (zones["lines"] as Array).slice(0, 4)
		if (zones["lines"] as Array).size() > 4:
			shown.append("y %d sitios más" % ((zones["lines"] as Array).size() - 4))
		left.add_child(_label("\n".join(shown), 15, Color.WHITE, 420))
		left.add_child(_button("Datos", w._dex_toggle_zone, Vector2(420, 40)))
	elif sel == "":
		left.add_child(_label("Todavía no has visto ningún Pokémon.", 20, Color.WHITE, 420))
	else:
		var data: Dictionary = BattleData.SPECIES[sel]
		var screen := _panel(Color(0.72, 0.86, 0.78), Vector2(420, 200))
		screen.add_child(Icon.new(sel, 150))
		left.add_child(screen.get_parent())
		var title := _label("Nº %03d   %s" % [int(data["dex"]), BattleData.species_name(sel)], 26, GOLD)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(title)
		left.add_child(_types_row(sel))
		left.add_child(_button("Zona donde aparece", w._dex_toggle_zone, Vector2(420, 40)))
		if caught.has(sel):
			left.add_child(_label("Peso: %.1f kg" % (float(data.get("weight", 0)) / 10.0), 18))
			var stats := GridContainer.new()
			stats.columns = 2
			left.add_child(stats)
			for s in [["PS", "hp"], ["Ataque", "atk"], ["Defensa", "def"], ["At. Esp.", "spa"], ["Def. Esp.", "spd"], ["Velocidad", "spe"]]:
				var value := int((data["base"] as Dictionary)[s[1]])
				stats.add_child(_label("%s  %d" % [s[0], value], 16, Color.WHITE, 140))
				var bar := ProgressBar.new()
				bar.show_percentage = false
				bar.max_value = 160
				bar.value = value
				bar.custom_minimum_size = Vector2(250, 12)
				bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				bar.add_theme_stylebox_override("background", BattleUi.flat(Color(0, 0, 0, 0.4), Color(0, 0, 0, 0), 0, 5))
				bar.add_theme_stylebox_override("fill", BattleUi.flat(Color(0.35, 0.82, 0.42), Color(0, 0, 0, 0), 0, 5))
				stats.add_child(bar)
		else:
			left.add_child(_label("Atrápalo para ver más datos.", 18, SOFT, 420))

	var right := _panel(Color(0.30, 0.08, 0.10), Vector2(520, 480))
	columns.add_child(right.get_parent())
	var list := _scroll(right, Vector2(500, 460))
	for n in range(1, last + 1):
		var sp := str(by_number.get(n, ""))
		var known := sp != "" and (seen.has(sp) or caught.has(sp))
		var mark := "●" if caught.has(sp) else "   "
		var b := _button("%s  %03d   %s" % [mark, n, BattleData.species_name(sp) if known else "-----"],
			w._dex_select.bind(sp) if known else func(): pass, Vector2(490, 50))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not known
		list.add_child(b)
		if sp == sel:
			_reveal.call_deferred(list.get_parent(), b)


## Deja a la vista en la lista la especie abierta (tras colocarse los controles).
static func _reveal(scroll: ScrollContainer, item: Control) -> void:
	for i in 2:
		if not is_instance_valid(item) or not item.is_inside_tree():
			return
		await item.get_tree().process_frame
	if is_instance_valid(item):
		scroll.ensure_control_visible(item)
