extends SceneTree
## Prueba del arte y del mapa del mundo: el mapa es coherente, el atlas se carga, el
## dibujo del mapa no pide piezas que no existan y los sprites tienen el tamano esperado.
## Ejecutar:  godot --headless --path . -s tests/test_world_art.gd
## Requiere que el proyecto ya este importado (los PNG se importan con --import).

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _run() -> void:
	_test_map_data()
	_test_atlas()
	await _test_map_view()
	_test_characters_and_ui()
	_test_distinct_designs()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _test_map_data() -> void:
	for map_id in MapData.ids():
		_test_one_map(str(map_id))
	_check(MapView.SCALE * 16.0 == float(MapData.TILE), "MapView.SCALE coincide con MapData.TILE")


func _test_one_map(map_id: String) -> void:
	var m: MapDef = MapData.get_map(map_id)
	_check(m != null and m.id == map_id, "%s: se carga el mapa" % map_id)
	if m == null:
		return
	var w := m.width()
	var h := m.height()
	_check(w >= 8 and h >= 6, "%s: tamano razonable (%dx%d)" % [map_id, w, h])
	for y in h:
		var row: String = m.rows[y]
		_check(row.length() == w, "%s: fila %d con ancho %d (esperado %d)" % [map_id, y, row.length(), w])

	var valid := "#~.,=BfbTHILDFSZ" if m.kind == "exterior" else "W_rXEQKPCMGY"
	var unknown := 0
	var t_cells := 0
	for y in h:
		for x in w:
			var c := m.tile_at(Vector2i(x, y))
			if not valid.contains(c):
				unknown += 1
			if c == "T":
				t_cells += 1
	_check(unknown == 0, "%s: todos los caracteres son conocidos (%d desconocidos)" % [map_id, unknown])
	_check(t_cells % 4 == 0, "%s: los arboles son bloques de 2x2" % map_id)
	if m.kind == "exterior":
		for x in w:
			var top_ok := m.tile_at(Vector2i(x, 0)) == "#" or m.doors.has(Vector2i(x, 0))        # las salidas rompen el borde
			var bottom_ok := m.tile_at(Vector2i(x, h - 1)) == "#" or m.doors.has(Vector2i(x, h - 1))
			_check(top_ok and bottom_ok, "%s: borde de bosque en x=%d" % [map_id, x])

	_check(m.spawns.size() >= 2, "%s: hay inicio para los dos jugadores" % map_id)
	for s in m.spawns:
		var sp: Vector2i = s
		_check(m.is_walkable(sp), "%s: el inicio %s es transitable" % [map_id, str(sp)])

	# todas las casillas transitables se alcanzan desde el primer inicio
	var start: Vector2i = m.spawn_for(0)
	var seen := {}
	seen[start] = true
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if not seen.has(nxt) and m.is_walkable(nxt):
				seen[nxt] = true
				queue.append(nxt)
	var unreachable := 0
	for y in h:
		for x in w:
			var t := Vector2i(x, y)
			if m.is_walkable(t) and not seen.has(t):
				unreachable += 1
	_check(unreachable == 0, "%s: todas las casillas transitables son alcanzables (%d no)" % [map_id, unreachable])

	# puertas: caen en D/X, el destino existe, es transitable y hay vuelta
	_check(not m.doors.is_empty(), "%s: tiene puertas" % map_id)
	for dk in m.doors:
		var dt: Vector2i = dk
		var door: Dictionary = m.doors[dk]
		# puertas de edificio: casilla D/X; salidas entre exteriores: casilla de camino en el borde del mapa
		var on_edge := dt.x == 0 or dt.y == 0 or dt.x == w - 1 or dt.y == h - 1
		_check("DX".contains(m.tile_at(dt)) or (m.kind == "exterior" and on_edge and m.tile_at(dt) == "="), "%s: la puerta %s esta sobre una casilla D/X o un camino del borde" % [map_id, str(dt)])
		var dest: MapDef = MapData.get_map(str(door["map"]))
		_check(dest != null and dest.id == str(door["map"]), "%s: el destino %s existe" % [map_id, str(door["map"])])
		if dest != null:
			var dtile: Vector2i = door["tile"]
			_check(dest.is_walkable(dtile) and dest.door_at(dtile).is_empty(), "%s: destino %s transitable y sin puerta" % [map_id, str(dtile)])
			var back := false
			for ok in dest.doors:
				if str((dest.doors[ok] as Dictionary)["map"]) == map_id:
					back = true
			_check(back, "%s: %s tiene puerta de vuelta" % [map_id, dest.id])
	for y in h:
		for x in w:
			var t2 := Vector2i(x, y)
			if "DX".contains(m.tile_at(t2)):
				_check(m.doors.has(t2), "%s: la casilla D/X %s tiene puerta" % [map_id, str(t2)])
			if m.tile_at(t2) == "S":
				_check(m.signs.has(t2) and not str(m.signs[t2]).is_empty(), "%s: el cartel %s tiene texto" % [map_id, str(t2)])
	for i in m.npcs.size():
		var nd: Dictionary = m.npcs[i]
		var nt: Vector2i = nd["tile"]
		var is_prop := PlayerView.PROP_KEYS.has(str(nd["sprite"]))     # aves y maletin: decorado de las escenas
		_check(is_prop or PlayerView.NPC_KEYS.has(str(nd["sprite"])), "%s: el NPC %s usa un sprite conocido (%s)" % [map_id, str(nd["name"]), str(nd["sprite"])])
		_check("DX".contains(m.tile_at(nt)) == false and m.tile_at(nt) != "#", "%s: el NPC %s esta en suelo valido" % [map_id, str(nd["name"])])
		# bloquea su casilla mientras se ve (en su primer paso y con su marca activa)
		var flags := {}
		if str(nd["flag"]) != "":
			flags[str(nd["flag"])] = true
		var ctx := {"step": int(nd["from"]), "flags": flags}
		_check(m.npc_index_at(nt, ctx) >= 0 and not m.is_walkable(nt, ctx), "%s: el NPC %s bloquea su casilla cuando se ve" % [map_id, str(nd["name"])])
		_check(int(nd["from"]) <= int(nd["to"]), "%s: el NPC %s tiene una ventana de pasos valida" % [map_id, str(nd["name"])])
		if not is_prop:
			_check(not str(nd["text"]).is_empty(), "%s: el NPC %s tiene dialogo" % [map_id, str(nd["name"])])


func _test_atlas() -> void:
	var tex := TileArt.texture()
	_check(tex != null, "el atlas world_tiles.png se carga (el proyecto debe estar importado)")
	if tex == null:
		return
	var size := Vector2(tex.get_width(), tex.get_height())
	_check(size.x > 0.0 and size.y > 0.0, "el atlas tiene tamano")
	var bad := 0
	for key in TileArt.REGIONS:
		var r: Rect2 = TileArt.REGIONS[key]
		if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > size.x or r.end.y > size.y:
			bad += 1
	_check(bad == 0, "todas las regiones caen dentro del atlas (%d fuera)" % bad)
	_check(TileArt.REGIONS.size() > 300, "el atlas tiene mas de 300 regiones (%d)" % TileArt.REGIONS.size())


func _test_map_view() -> void:
	for map_id in MapData.ids():
		await _test_one_view(str(map_id))


func _test_one_view(map_id: String) -> void:
	var m: MapDef = MapData.get_map(map_id)
	var mv := MapView.new()
	mv.map = m
	root.add_child(mv)
	await process_frame
	_check(mv.missing.is_empty(), "%s: el dibujo no pide regiones que falten (faltan: %s)" % [map_id, str(mv.missing.slice(0, 5))])
	_check(mv.over_layer != null, "%s: existe la capa de copas" % map_id)
	var layers := 0
	var tiles := 0
	for child in mv.get_children():
		if child is MapLayer:
			layers += 1
			var ml: MapLayer = child
			tiles += ml.count()
	_check(layers == 5, "%s: el mapa crea 5 capas (hay %d)" % [map_id, layers])
	_check(tiles > m.width() * m.height() / 2, "%s: las capas dibujan muchas casillas (%d)" % [map_id, tiles])
	if m.kind == "exterior" and mv.over_layer != null:
		var t_cells := 0
		for y in m.height():
			for x in m.width():
				if m.tile_at(Vector2i(x, y)) == "T":
					t_cells += 1
		_check(mv.over_layer.count() == t_cells / 4, "%s: una copa por arbol (%d copas, %d arboles)" % [map_id, mv.over_layer.count(), t_cells / 4])
	mv.queue_free()


func _test_distinct_designs() -> void:
	# los NPC y protagonistas no son solo cambios de color: las hojas deben diferir tambien en la silueta
	var keys: Array = []
	for slot in 1:
		for body in 2:
			keys.append(PlayerView.sheet_path(slot, body))
	for key in PlayerView.NPC_KEYS:
		keys.append(PlayerView.npc_sheet_path(str(key)))
	var shapes: Array = []
	for path in keys:
		var img := (load(str(path)) as Texture2D).get_image()
		var sig := PackedByteArray()
		for y in range(0, 24):
			for x in range(0, 16):
				sig.append(1 if img.get_pixel(x, y).a > 0.5 else 0)
		shapes.append(sig)
	for i in shapes.size():
		for j in range(i + 1, shapes.size()):
			_check(shapes[i] != shapes[j], "%s y %s tienen distinta silueta" % [str(keys[i]).get_file(), str(keys[j]).get_file()])


func _test_characters_and_ui() -> void:
	var sheets: Array = []
	for slot in 2:
		for body in 2:
			sheets.append(PlayerView.sheet_path(slot, body))
	for key in PlayerView.NPC_KEYS:
		sheets.append(PlayerView.npc_sheet_path(str(key)))
	_check(sheets.size() == 4 + PlayerView.NPC_KEYS.size(), "hay una hoja por protagonista (4) y por NPC")
	for sheet in sheets:
		var path: String = sheet
		var t := load(path) as Texture2D
		_check(t != null, "se carga la hoja %s" % path)
		if t != null:
			_check(t.get_width() == 48 and t.get_height() == 96,
				"la hoja %s mide 48x96 (mide %dx%d)" % [path, t.get_width(), t.get_height()])
	var win := PixelUi.window_texture()
	_check(win != null and win.get_width() == 24, "la ventana de menu se carga y mide 24 px")
	_check(PixelUi.box() is StyleBoxTexture, "la caja de ventana usa la textura")

	var pv := PlayerView.new()
	pv.setup(1, "Prueba", Color.RED, true, 1)
	root.add_child(pv)
	pv.apply_state(Vector2(96, 320), Vector2i.RIGHT, true)
	_check(pv.position == Vector2(96, 320), "el jugador toma la posicion inicial")
	_check(pv._row_for(Vector2i.DOWN) == 0 and pv._row_for(Vector2i.LEFT) == 1
		and pv._row_for(Vector2i.RIGHT) == 2 and pv._row_for(Vector2i.UP) == 3,
		"filas de la hoja segun la direccion")
	pv.queue_free()
