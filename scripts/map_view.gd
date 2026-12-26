class_name MapView
extends Node2D
## Dibuja el mapa con pixel art en capas (de abajo arriba):
##   suelo -> agua animada -> decorado (camino, bosque, puente, objetos) -> hierba alta
##   animada -> [jugadores, los pone World] -> copas de los arboles (por encima de ellos).
## Las orillas del rio, los bordes del camino, del bosque y de la hierba se eligen solos
## segun los vecinos (autotiling de 47 piezas), asi que basta con editar el mapa (Tiled).
## Si el atlas no se puede cargar, usa un dibujo de rectangulos de colores como respaldo.
## Los interiores (casas, laboratorio) se dibujan con suelo de madera, paredes y muebles.

const TS := MapData.TILE
const SCALE := 2.0                 # px de mundo por texel (TILE = 16 texels * 2)
const WATER_MS := 350
const GRASS_MS := 450

const N := 1
const E := 2
const S := 4
const W := 8
const NE := 16
const SE := 32
const SW := 64
const NW := 128

const HOUSE_STYLES := {"H": "red", "I": "blue", "L": "ochre", "O": "cave"}

const KIND_WATER := 0
const KIND_PATH := 1
const KIND_FOREST := 2
const KIND_TGRASS := 3

## Capa con las copas de los arboles. Va por encima de los jugadores (z_index 2).
var over_layer: MapLayer = null
## Nombres de regiones que faltaban en el atlas (la prueba automatica exige que este vacia).
var missing: Array = []

## Mapa que se dibuja. Se asigna antes de anadir el nodo al arbol (si no, el del pueblo).
var map: MapDef = null

var _fallback := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if map == null:
		map = MapData.get_map(MapData.DEFAULT_MAP)
	var tex := TileArt.texture()
	if tex == null:
		push_warning("MapView: no se pudo cargar el atlas del mundo; se usa el dibujo de respaldo.")
		_fallback = true
		queue_redraw()
		return
	_build(tex)


func _new_layer(tex: Texture2D, period: int, layer_name: String) -> MapLayer:
	var layer := MapLayer.new()
	layer.name = layer_name
	layer.texture = tex
	layer.period_ms = period
	add_child(layer)
	return layer


func _build(tex: Texture2D) -> void:
	var ground := _new_layer(tex, 0, "Suelo")
	var water := _new_layer(tex, WATER_MS, "Agua")
	var deco := _new_layer(tex, 0, "Decorado")
	var tall := _new_layer(tex, GRASS_MS, "HierbaAlta")
	over_layer = _new_layer(tex, 0, "Copas")
	over_layer.z_index = 2
	if map.kind == "interior":
		_build_interior(ground, deco)
		return

	var consumed := {}             # casillas ya cubiertas por una casa o un arbol grande
	for y in map.height():
		for x in map.width():
			var here := Vector2i(x, y)
			var c := map.tile_at(here)
			var dst := Rect2(x * TS, y * TS, TS, TS)

			# 1) suelo (bajo todo)
			var ground_name := "grass_%d" % (_hash(x, y, 3) % 4)
			if c == "f":
				ground_name = "flowers_%d" % (_hash(x, y, 4) % 3)
			elif c == "#" and _touches_path(x, y):
				ground_name = "path_255"
			_put(ground, dst, [ground_name])

			# 2) segun el tipo de casilla
			if c == "~":
				_put(water, dst, _names("water_%d" % _mask(KIND_WATER, x, y), 4))
			elif c == "=":
				var pm := _mask(KIND_PATH, x, y)
				var pname := "path_%d" % pm
				if pm == 255:
					var pv := _hash(x, y, 5) % 4
					if pv > 0:
						pname = "path_255_v%d" % pv
				_put(deco, dst, [pname])
			elif c == "#":
				_put(deco, dst, ["forest_%d" % _mask(KIND_FOREST, x, y)])
			elif c == ",":
				_put(tall, dst, _names("tgrass_%d" % _mask(KIND_TGRASS, x, y), 2))
			elif c == "B":
				var bn := 0 if map.tile_at(Vector2i(x, y - 1)) == "B" else 1
				var bs := 0 if map.tile_at(Vector2i(x, y + 1)) == "B" else 1
				var bw := 0 if map.tile_at(Vector2i(x - 1, y)) == "B" else 1
				var be := 0 if map.tile_at(Vector2i(x + 1, y)) == "B" else 1
				_put(deco, dst, ["bridge_%d%d%d%d" % [bn, bs, bw, be]])
			elif c == "b":
				_put(deco, dst, ["bush"])
			elif c == "S":
				_put(deco, dst, ["sign"])
			elif c == "F":
				var left := map.tile_at(Vector2i(x - 1, y)) == "F"
				var right := map.tile_at(Vector2i(x + 1, y)) == "F"
				var fk := "s"
				if left and right:
					fk = "m"
				elif right:
					fk = "l"
				elif left:
					fk = "r"
				_put(deco, dst, ["fence_" + fk])
			elif c == "Z":
				if not consumed.has(here):
					_claim(consumed, x, y, 6, 4)
					_put(deco, _sized_dst("lab_building", x, y), ["lab_building"])
			elif HOUSE_STYLES.has(c):
				if not consumed.has(here):
					_claim(consumed, x, y, 4, 3)
					var hname: String = "house_" + str(HOUSE_STYLES[c])
					_put(deco, _sized_dst(hname, x, y), [hname])
			elif c == "T":
				if not consumed.has(here):
					_claim(consumed, x, y, 2, 2)
					var tv := 1 if _hash(x, y, 9) % 10 < 4 else 0
					var base := "tree_base_%d" % tv
					var top := "tree_top_%d" % tv
					_put(deco, _sized_dst(base, x, y), [base])
					var top_r := TileArt.region(top)
					var top_dst := Rect2(x * TS, y * TS - top_r.size.y * SCALE, top_r.size.x * SCALE, top_r.size.y * SCALE)
					_put(over_layer, top_dst, [top])


# ----------------------------------------------------------------- ayudas
func _put(layer: MapLayer, dst: Rect2, region_names: Array) -> void:
	var rects: Array = []
	for n in region_names:
		var rn := str(n)
		if not TileArt.has_region(rn):
			missing.append(rn)
			return
		rects.append(TileArt.region(rn))
	layer.add(dst, rects)


func _names(prefix: String, count: int) -> Array:
	var out: Array = []
	for i in count:
		out.append("%s_%d" % [prefix, i])
	return out


func _sized_dst(region_name: String, x: int, y: int) -> Rect2:
	var r := TileArt.region(region_name)
	return Rect2(x * TS, y * TS, r.size.x * SCALE, r.size.y * SCALE)


func _claim(consumed: Dictionary, x: int, y: int, w: int, h: int) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			consumed[Vector2i(xx, yy)] = true


func _touches_path(x: int, y: int) -> bool:
	return (map.tile_at(Vector2i(x + 1, y)) == "="
		or map.tile_at(Vector2i(x - 1, y)) == "="
		or map.tile_at(Vector2i(x, y + 1)) == "="
		or map.tile_at(Vector2i(x, y - 1)) == "=")


## Hash entero determinista (sin desbordar 64 bits).
static func _hash(x: int, y: int, salt: int) -> int:
	var n: int = (x * 73856093 + y * 19349663 + salt * 83492791) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return (n ^ (n >> 16)) & 0x7FFFFFFF


## Pertenece la casilla (x, y) al mismo "terreno" que se esta dibujando?
## Fuera del mapa cuenta como pertenencia (menos la hierba alta): asi no hay borde en el limite.
func _member(kind: int, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= map.width() or y >= map.height():
		return kind != KIND_TGRASS
	var c := map.tile_at(Vector2i(x, y))
	if kind == KIND_WATER:
		return c == "~" or c == "B" or c == "#"     # el rio se mete bajo el bosque y el puente
	if kind == KIND_PATH:
		return c == "=" or c == "B" or c == "#" or c == "D" or c == "Z" or HOUSE_STYLES.has(c)
	if kind == KIND_FOREST:
		return c == "#"
	if kind == KIND_TGRASS:
		return c == ","
	return false


## Mascara canonica de 8 vecinos (N=1 E=2 S=4 W=8 NE=16 SE=32 SW=64 NW=128).
## Una diagonal solo cuenta si sus dos vecinos ortogonales tambien estan.
func _mask(kind: int, x: int, y: int) -> int:
	var m := 0
	if _member(kind, x, y - 1):
		m |= N
	if _member(kind, x + 1, y):
		m |= E
	if _member(kind, x, y + 1):
		m |= S
	if _member(kind, x - 1, y):
		m |= W
	if _member(kind, x + 1, y - 1):
		m |= NE
	if _member(kind, x + 1, y + 1):
		m |= SE
	if _member(kind, x - 1, y + 1):
		m |= SW
	if _member(kind, x - 1, y - 1):
		m |= NW
	if (m & NE) != 0 and ((m & N) == 0 or (m & E) == 0):
		m &= ~NE
	if (m & SE) != 0 and ((m & S) == 0 or (m & E) == 0):
		m &= ~SE
	if (m & SW) != 0 and ((m & S) == 0 or (m & W) == 0):
		m &= ~SW
	if (m & NW) != 0 and ((m & N) == 0 or (m & W) == 0):
		m &= ~NW
	return m


# ---------------------------------------------------------------- interiores
func _build_cave(ground: MapLayer, deco: MapLayer) -> void:
	var things := {"K": "cave_coal", "G": "cave_crystal", "P": "cave_stalagmite", "M": "cave_cart", "C": "cave_beam", "S": "sign"}
	for y in map.height():
		for x in map.width():
			var c := map.tile_at(Vector2i(x, y))
			var dst := Rect2(x * TS, y * TS, TS, TS)
			if c == "W":
				var below := map.tile_at(Vector2i(x, y + 1))
				var face := below != "W" and y + 1 < map.height()
				_put(ground, dst, ["cave_wall_face" if face else "cave_wall_top"])
				continue
			if c == "~":
				_put(ground, dst, ["cave_water_%d" % (_hash(x, y, 17) % 2)])
				continue
			_put(ground, dst, ["cave_floor_%d" % (_hash(x, y, 11) % 2)])
			if c == "r":
				var vertical := map.tile_at(Vector2i(x, y - 1)) == "r" or map.tile_at(Vector2i(x, y + 1)) == "r"
				_put(deco, dst, ["cave_rails" if vertical else "cave_rails_h"])
			elif c == "X":
				var edge := x == 0 or y == 0 or x == map.width() - 1 or y == map.height() - 1
				_put(deco, dst, ["exit_mat" if edge else "cave_ladder"])
			elif things.has(c):
				_put(deco, dst, [things[c]])


func _build_interior(ground: MapLayer, deco: MapLayer) -> void:
	if map.theme == "cueva":
		_build_cave(ground, deco)
		return
	var lab := map.theme == "laboratorio"
	var pre := "lab_" if lab else ""
	var consumed := {}
	for y in map.height():
		for x in map.width():
			var here := Vector2i(x, y)
			var c := map.tile_at(here)
			var dst := Rect2(x * TS, y * TS, TS, TS)
			if c == "W" or c == "Y":
				# la cara visible de la pared es la que tiene suelo debajo; el resto es el borde superior
				var below := map.tile_at(Vector2i(x, y + 1))
				var face := below != "W" and below != "Y" and y + 1 < map.height()
				if c == "Y":
					_put(deco, dst, ["board_%d" % (_hash(x, y, 13) % 2)])
				else:
					_put(deco, dst, [pre + ("wall_face" if face else "wall_top")])
				continue
			_put(ground, dst, [("lab_floor_%d" if lab else "floor_wood_%d") % (_hash(x, y, 11) % 2)])
			match c:
				"X":
					_put(deco, dst, ["exit_mat"])
				"r":
					_put(deco, dst, ["rug"])
				"E":
					if not consumed.has(here):
						_claim(consumed, x, y, 2, 2)
						_put(deco, _sized_dst("bed", x, y), ["bed"])
				"Q":
					_put(deco, dst, ["lab_micro" if lab else "table"])
				"K":
					_put(deco, dst, ["lab_shelf" if lab else "bookshelf"])
				"P":
					_put(deco, dst, ["plant"])
				"C":
					_put(deco, dst, ["lab_bench" if lab else "counter"])
				"M":
					_put(deco, dst, ["lab_machine" if lab else "machine"])
				"G":
					_put(deco, dst, ["lab_tube"])
				"S":
					_put(deco, dst, ["sign"])


# ---------------------------------------------------------------- respaldo
func _draw() -> void:
	if not _fallback:
		return
	for y in map.height():
		for x in map.width():
			var c := map.tile_at(Vector2i(x, y))
			var col := Color(0.38, 0.62, 0.30)
			match c:
				"#":
					col = Color(0.15, 0.36, 0.22)
				"~":
					col = Color(0.25, 0.48, 0.82)
				",":
					col = Color(0.22, 0.50, 0.24)
				"=":
					col = Color(0.80, 0.68, 0.46)
				"B":
					col = Color(0.55, 0.38, 0.22)
				"T", "b":
					col = Color(0.12, 0.42, 0.18)
				"H", "I", "Z", "L", "D":
					col = Color(0.75, 0.30, 0.25)
				"W", "Y":
					col = Color(0.29, 0.23, 0.32)
				"_", "r", "X":
					col = Color(0.79, 0.57, 0.36)
				"E", "Q", "K", "P", "C", "M", "G":
					col = Color(0.55, 0.40, 0.28)
				"F", "S":
					col = Color(0.60, 0.42, 0.25)
			draw_rect(Rect2(x * TS, y * TS, TS, TS), col)
