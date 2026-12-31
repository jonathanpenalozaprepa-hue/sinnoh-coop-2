class_name SummaryView
extends Control
## Ficha de datos de un Pokemon: quien es, sus estadisticas (naturaleza, IV, EV), sus ataques y una ayuda que
## explica cada cosa. Se abre desde el equipo y desde el PC. `source` devuelve la lista actual de Pokemon.

const FieldAbilities = preload("res://scripts/systems/field_abilities.gd")
signal closed

const GOLD := Color(1.0, 0.84, 0.42)
const SOFT := Color(0.80, 0.85, 0.95)
const UP := Color(1.0, 0.55, 0.50)       # estadistica que la naturaleza sube
const DOWN := Color(0.50, 0.72, 1.0)     # y la que baja
const TABS := ["Datos", "Estadísticas", "Ataques", "Ayuda"]

var index := 0
var where := "team"           # "team" o el numero de caja
var tab := 0
var slot_trainer_id := -1       # para saber si es de intercambio
var _source := Callable()
var _body: VBoxContainer


## Hexagono con los IV (dorado) sobre el maximo posible.
class Radar extends Control:
	var values: Array = []

	func _init(iv: Array) -> void:
		values = iv
		custom_minimum_size = Vector2(250, 250)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# En sentido horario desde arriba: PS, Ataque, Defensa, Velocidad, Def. Esp., At. Esp.
		var order := [0, 1, 2, 5, 4, 3]
		var names := ["PS", "Atq", "Def", "Vel", "D.Esp", "A.Esp"]
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.34
		var font := ThemeDB.fallback_font
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for n in 6:
			var dir := Vector2.UP.rotated(TAU * n / 6.0)
			outer.append(c + dir * r)
			inner.append(c + dir * r * maxf(0.06, float(values[order[n]]) / float(MonStats.IV_MAX)))
			var at := c + dir * (r + 22.0)
			draw_string(font, at + Vector2(-30, 6), names[n], HORIZONTAL_ALIGNMENT_CENTER, 60, 15, Color(0.80, 0.85, 0.95))
		draw_colored_polygon(outer, Color(0.03, 0.04, 0.09))
		draw_colored_polygon(inner, Color(1.0, 0.84, 0.42, 0.75))
		for n in 6:
			draw_line(c, outer[n], Color(1, 1, 1, 0.18), 1.0)
			draw_line(outer[n], outer[(n + 1) % 6], Color(1, 1, 1, 0.45), 2.0)


var choices: Array = []      # [[texto, accion]]: ficha que obliga a decidir


func open(source: Callable, start: int, trainer_id: int = -1) -> void:
	_source = source
	choices = []
	index = start
	tab = 0
	slot_trainer_id = trainer_id
	visible = true
	move_to_front()
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := BattleUi.flat(Color(0.05, 0.07, 0.15), Color(0.91, 0.72, 0.34), 3, 0)
	style.set_content_margin_all(12)
	bg.add_theme_stylebox_override("panel", style)
	add_child(bg)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	bg.add_child(_body)


func set_tab(n: int) -> void:
	tab = n
	refresh()


func step(n: int) -> void:
	var list: Array = _source.call()
	if list.is_empty():
		return
	index = posmod(index + n, list.size())
	refresh()


func refresh() -> void:
	if not visible:
		return
	var list: Array = _source.call()
	if list.is_empty():
		close()
		return
	index = clampi(index, 0, list.size() - 1)
	var m: Dictionary = list[index]
	for c in _body.get_children():
		c.hide()
		c.queue_free()
	var sp := str(m["species"])

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	if choices.is_empty():
		header.add_child(_button("◀", step.bind(-1), Vector2(64, 56)))
		header.add_child(_button("▶", step.bind(1), Vector2(64, 56)))
	var title := _label("%s   Nv. %d" % [GameScreens._name_of(m), int(m["level"])], 28, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	for n in TABS.size():
		var b := _button(TABS[n], set_tab.bind(n), Vector2(170, 56))
		if n == tab:
			b.modulate = Color(1.35, 1.15, 0.6)
		header.add_child(b)
	if choices.is_empty():
		header.add_child(_button("Cerrar", close, Vector2(120, 56)))
	_body.add_child(header)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(columns)

	var left := _panel(columns, Vector2(320, 0))
	var face := GameScreens.Icon.new(sp, 170)
	face.shiny = int(m.get("sh", 0)) == 1
	left.add_child(face)
	left.add_child(GameScreens._types_row(sp))
	var full := WorldSave.max_hp(m)
	var hp := int(m.get("hp", full))
	left.add_child(_label("PS %d / %d" % [hp, full], 20))
	left.add_child(_bar(hp, full, Color(0.35, 0.82, 0.42), Vector2(290, 14)))
	var level := int(m["level"])
	if level >= 100:
		left.add_child(_label("Nivel máximo", 20, GOLD))
	else:
		left.add_child(_label("Experiencia: %d\nPara el Nv. %d faltan %d" % [MonStats.xp_of(m), level + 1,
			MonStats.xp_for(sp, level + 1) - MonStats.xp_of(m)], 18, SOFT))
		left.add_child(_bar(int(MonStats.xp_ratio(m) * 1000.0), 1000, Color(0.35, 0.65, 1.0), Vector2(290, 10)))
	var sex := BattleData.sex_of(sp, int(m.get("sx", 0)))
	var status := str(m.get("status", "")).to_upper()
	if hp <= 0:
		status = "DEBILITADO"
	left.add_child(_label("%s%s" % ["Macho" if sex == "m" else ("Hembra" if sex == "f" else "Sin sexo"),
		"     Estado: " + status if status != "" else ""], 18, SOFT))

	var right := _panel(columns, Vector2(0, 0))
	(right.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 6)
	scroll.add_child(page)
	match tab:
		0:
			_page_info(page, m)
		1:
			_page_stats(page, m)
		2:
			_page_moves(page, m)
		_:
			_page_help(page)
	if not choices.is_empty():
		var bar := HFlowContainer.new()
		bar.alignment = FlowContainer.ALIGNMENT_CENTER
		bar.add_theme_constant_override("h_separation", 12)
		for c in choices:
			bar.add_child(_button(str(c[0]), c[1], Vector2(240, 60)))
		_body.add_child(bar)


func _page_info(page: VBoxContainer, m: Dictionary) -> void:
	var sp := str(m["species"])
	var nature := int(m.get("nat", 0))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	var rows: Array = [["Especie", "Nº %03d  %s" % [int(BattleData.SPECIES[sp]["dex"]), BattleData.species_name(sp)]]]
	var ot := int(m.get("ot", slot_trainer_id))
	var traded := slot_trainer_id >= 0 and ot != slot_trainer_id
	rows.append(["Entrenador", "%s   ID %05d%s" % [str(m.get("otn", "—")), maxi(0, ot),
		"   (intercambio: gana 50 % más experiencia)" if traded else ""]])
	var met := MapData.get_map(str(m.get("met", ""))) if str(m.get("met", "")) != "" else null
	rows.append(["Encontrado", "%s, al Nv. %d" % [met.display_name, int(m.get("ml", 1))] if met != null else "Antes de registrarse estos datos"])
	rows.append(["Naturaleza", "%s. %s\n%s" % [MonStats.NATURES[MonStats.clamp_nature(nature)], MonStats.nature_text(nature),
		MonStats.flavor_text(nature)]])
	rows.append(["Característica", MonStats.trait_text(MonStats.ivs_of(m))])
	var ab := BattleData.ability_of(sp, int(m.get("ab", 0)))
	if ab != "":
		rows.append(["Habilidad", "%s. %s" % [BattleData.ability_name(ab), str(DexData.ABILITIES[ab]["desc"])
			+ ("\nFuera de combate: " + str(FieldAbilities.DESC[ab]) if FieldAbilities.DESC.has(ab) else "")]])
	var held := str(m.get("item", ""))
	rows.append(["Objeto", "%s. %s" % [ItemData.item_name(held), str(ItemData.info(held).get("desc", ""))] if held != "" else "Ninguno"])
	var fr := WorldSave.friendship(m)
	var mood := "Te adora." if fr >= 220 else ("Te tiene mucho cariño." if fr >= 150 else ("Se está encariñando." if fr >= 70 else "Aún desconfía."))
	rows.append(["Amistad", "%d / 255. %s" % [fr, mood]])
	for row in rows:
		grid.add_child(_label(row[0], 19, GOLD))
		grid.add_child(_label(row[1], 19, Color.WHITE, 620))


func _page_stats(page: VBoxContainer, m: Dictionary) -> void:
	var stats := MonStats.stats_of(m)
	var iv := MonStats.ivs_of(m)
	var ev := MonStats.evs_of(m)
	var nature := int(m.get("nat", 0))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	page.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	top.add_child(grid)
	for head in ["Estadística", "Valor", "IV (de 31)", "EV (de 252)"]:
		grid.add_child(_label(head, 17, GOLD))
	for k in 6:
		var effect := MonStats.nature_effect(nature, MonStats.KEYS[k])
		var color := UP if effect > 0 else (DOWN if effect < 0 else Color.WHITE)
		grid.add_child(_label(MonStats.NAMES[k] + ("  ▲" if effect > 0 else ("  ▼" if effect < 0 else "")), 21, color))
		grid.add_child(_label(str(stats[MonStats.KEYS[k]]), 23, color))
		grid.add_child(_label("%d  %s" % [iv[k], MonStats.iv_word(iv[k])], 19, GOLD if iv[k] == MonStats.IV_MAX else Color.WHITE))
		var cell := HBoxContainer.new()
		cell.add_child(_label(str(ev[k]), 19, Color.WHITE))
		cell.get_child(0).custom_minimum_size = Vector2(40, 0)
		cell.add_child(_bar(ev[k], MonStats.EV_STAT_MAX, Color(0.55, 0.85, 0.95), Vector2(90, 10)))
		grid.add_child(cell)
	top.add_child(Radar.new(iv))
	page.add_child(_label("%s (IV en el hexágono)     EV acumulados: %d / %d" % [MonStats.potential_text(iv),
		MonStats.ev_total(m), MonStats.EV_TOTAL_MAX], 19, GOLD))
	page.add_child(_label("▲ rojo: la naturaleza %s la sube.   ▼ azul: la baja." % MonStats.NATURES[MonStats.clamp_nature(nature)], 17, SOFT))


func _page_moves(page: VBoxContainer, m: Dictionary) -> void:
	for id in WorldSave.known_moves(m):
		var mv: Dictionary = BattleData.MOVES[id]
		if int(mv["fx"]) == 136:
			mv = mv.duplicate()
			mv.merge(MonStats.hidden_power(MonStats.ivs_of(m)), true)
		var box := _panel(page, Vector2(0, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := _label(str(mv["name"]), 23, GOLD)
		name_label.custom_minimum_size = Vector2(230, 0)
		row.add_child(name_label)
		row.add_child(BattleUi.pill(BattleUi.type_name(str(mv["type"])), BattleUi.type_color(str(mv["type"])), 16))
		var pp: Dictionary = m.get("pp", {})
		var top := WorldSave.max_pp(m, str(id))
		row.add_child(_label("%s   Potencia %s   Precisión %s   PP %d/%d" % [
			str(BattleData.CATEGORY_NAMES.get(str(mv["category"]), "")),
			"—" if int(mv["power"]) <= 0 else str(int(mv["power"])),
			"—" if int(mv["acc"]) <= 0 else "%d %%" % int(mv["acc"]), int(pp.get(id, top)), top], 18))
		box.add_child(row)
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 8)
		var text := _label(describe(mv), 16, SOFT, 680)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(text)
		var known: Array = WorldSave.known_moves(m)
		var k := known.find(id)
		for way in [[-1, "▲"], [1, "▼"]]:
			var other: int = k + int(way[0])
			var b := _button(way[1], _swap_moves.bind(k, other), Vector2(64, 48))
			b.disabled = other < 0 or other >= known.size()
			bottom.add_child(b)
		box.add_child(bottom)


func _swap_moves(a: int, b: int) -> void:
	var in_team := where == "team"
	Game.request_team("moves", ["team" if in_team else "box", 0 if in_team else int(where), index, a, b])


## Lo que hace un ataque, en palabras.
static func describe(mv: Dictionary) -> String:
	var out: PackedStringArray = ["Alcanza: %s." % BattleUi.target_text(str(mv["target"]))]
	var ail := {"par": "paralizar", "slp": "dormir", "frz": "congelar", "brn": "quemar", "psn": "envenenar",
		"conf": "confundir", "trap": "atrapar"}
	if ail.has(str(mv.get("ail", ""))):
		var chance := int(mv.get("ail_p", 0))
		out.append("Puede %s%s." % [ail[mv["ail"]], " (%d %%)" % chance if chance > 0 and chance < 100 else ""])
	for e in mv.get("stat", []):
		var p := int(mv.get("stat_p", 0))
		out.append("%s %s%s." % ["Sube" if int(e[1]) > 0 else "Baja", str(BattleData.STAT_NAMES.get(str(e[0]), e[0])),
			" (%d %%)" % p if p > 0 and p < 100 else ""])
	if int(mv.get("flinch", 0)) > 0:
		out.append("Puede hacer retroceder (%d %%)." % int(mv["flinch"]))
	if int(mv.get("drain", 0)) > 0:
		out.append("Recupera PS con el daño hecho.")
	elif int(mv.get("drain", 0)) < 0:
		out.append("Quien lo usa sufre retroceso.")
	if int(mv.get("crit", 0)) > 0:
		out.append("Más golpes críticos.")
	if int(mv.get("prio", 0)) > 0:
		out.append("Ataca antes.")
	elif int(mv.get("prio", 0)) < 0:
		out.append("Ataca al final.")
	if not (mv.get("hits", []) as Array).is_empty():
		out.append("Golpea varias veces.")
	return " ".join(out)


func _page_help(page: VBoxContainer) -> void:
	for entry in [
		["Naturaleza", "Cada Pokémon nace con una. Casi todas suben una estadística un 10 % y bajan otra un 10 %. No cambia nunca. Si el primero de tu equipo tiene Sincronía, la mitad de los salvajes salen con su naturaleza."],
		["IV (valores individuales)", "De 0 a 31 en cada estadística. Vienen de nacimiento: cuanto más altos, mejor. Dos Pokémon de la misma especie casi nunca son iguales."],
		["EV (puntos de esfuerzo)", "Se ganan al vencer rivales; cada especie da unos distintos. Máximo 252 en una estadística y 510 en total. Cada 4 EV son 1 punto más al nivel 100. Se notan al subir de nivel y en el siguiente combate."],
		["Cómo entrenar EV", "Repartir Exp también los reparte. El Brazal Firme los duplica (a cambio de Velocidad). Las vitaminas de la tienda de Ciudad Jubileo dan 10 EV, hasta 100 por estadística."],
		["Experiencia", "Cada especie sube a su ritmo. Los Pokémon recibidos en un intercambio ganan un 50 % más."],
		["Amistad", "Sube al combatir y subir de nivel. Algunas especies evolucionan con mucha amistad y cambia la fuerza de ataques como Retribución."],
	]:
		page.add_child(_label(entry[0], 21, GOLD))
		page.add_child(_label(entry[1], 18, Color.WHITE, 840))


static func _label(text: String, font_size: int, color := Color.WHITE, width := 0.0) -> Label:
	return GameScreens._label(text, font_size, color, width)


static func _button(text: String, action: Callable, min_size: Vector2) -> Button:
	return GameScreens._button(text, action, min_size, 19)


static func _bar(value: int, top: int, fill: Color, min_size: Vector2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = top
	bar.value = value
	bar.custom_minimum_size = min_size
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_theme_stylebox_override("background", BattleUi.flat(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 0, 5))
	bar.add_theme_stylebox_override("fill", BattleUi.flat(fill, Color(0, 0, 0, 0), 0, 5))
	return bar


static func _panel(parent: Control, min_size: Vector2) -> VBoxContainer:
	var v := GameScreens._panel(Color(0.11, 0.15, 0.30), min_size)
	parent.add_child(v.get_parent())
	return v
