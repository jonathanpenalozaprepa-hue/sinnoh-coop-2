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
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _test_map_data() -> void:
	var w := MapData.width()
	var h := MapData.height()
	_check(w == 32 and h == 20, "el mapa mide 32x20 (es %dx%d)" % [w, h])
	for y in h:
		var row: String = MapData.ROWS[y]
		_check(row.length() == w, "fila %d con ancho %d (esperado %d)" % [y, row.length(), w])
	for x in w:
		_check(MapData.tile_at(Vector2i(x, 0)) == "#" and MapData.tile_at(Vector2i(x, h - 1)) == "#",
			"borde superior e inferior de bosque en x=%d" % x)

	var valid := "#~.,=BfbTHFS"
	var unknown := 0
	var tall := 0
	var t_cells := 0
	for y in h:
		for x in w:
			var c := MapData.tile_at(Vector2i(x, y))
			if not valid.contains(c):
				unknown += 1
			if c == ",":
				tall += 1
			if c == "T":
				t_cells += 1
	_check(unknown == 0, "todos los caracteres del mapa son conocidos (%d desconocidos)" % unknown)
	_check(tall > 0, "hay hierba alta para los encuentros")
	_check(t_cells % 4 == 0, "los arboles son bloques completos de 2x2 (%d casillas)" % t_cells)

	for s in MapData.SPAWNS:
		var sp: Vector2i = s
		_check(MapData.is_walkable(sp), "el punto de salida %s es transitable" % str(sp))

	# todas las casillas transitables se alcanzan desde la primera salida
	var start: Vector2i = MapData.SPAWNS[0]
	var seen := {}
	seen[start] = true
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if not seen.has(nxt) and MapData.is_walkable(nxt):
				seen[nxt] = true
				queue.append(nxt)
	var unreachable := 0
	for y in h:
		for x in w:
			var t := Vector2i(x, y)
			if MapData.is_walkable(t) and not seen.has(t):
				unreachable += 1
	_check(unreachable == 0, "todas las casillas transitables son alcanzables (%d no lo son)" % unreachable)
	_check(MapView.SCALE * 16.0 == float(MapData.TILE), "MapView.SCALE coincide con MapData.TILE")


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
	var mv := MapView.new()
	root.add_child(mv)
	await process_frame
	_check(mv.missing.is_empty(), "el mapa no pide regiones que falten en el atlas (faltan: %s)" % str(mv.missing.slice(0, 5)))
	_check(mv.over_layer != null, "existe la capa de copas de arboles")
	var layers := 0
	var tiles := 0
	for child in mv.get_children():
		if child is MapLayer:
			layers += 1
			var ml: MapLayer = child
			tiles += ml.count()
	_check(layers == 5, "el mapa crea 5 capas (hay %d)" % layers)
	_check(tiles > 500, "las capas dibujan muchas casillas (%d)" % tiles)
	if mv.over_layer != null:
		var t_cells := 0
		for y in MapData.height():
			for x in MapData.width():
				if MapData.tile_at(Vector2i(x, y)) == "T":
					t_cells += 1
		_check(mv.over_layer.count() == t_cells / 4, "hay una copa por arbol (%d copas, %d arboles)" % [mv.over_layer.count(), t_cells / 4])
	mv.queue_free()


func _test_characters_and_ui() -> void:
	for sheet in PlayerView.SHEETS:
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
