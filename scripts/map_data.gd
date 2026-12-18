class_name MapData
extends RefCounted
## Mapa de prueba: aldea con rio, puente y rutas (generado por tools/gen_map.py).
## Para cambiar el mapa, edita tools/gen_map.py y vuelve a ejecutarlo (o edita ROWS
## a mano respetando la leyenda; todas las filas deben medir lo mismo).
##   #  bosque (borde, no transitable)   ~  agua (no transitable)
##   .  hierba      ,  hierba alta (encuentros)    =  camino      B  puente
##   f  flores      b  arbusto (bloquea)           T  arbol 2x2 (bloquea)
##   H  casa 4x3 (bloquea)                         F  valla (bloquea)   S  cartel (bloquea)

const TILE := 32
const WALKABLE := ".,=fB"

const ROWS := [
	"################################",
	"################################",
	"##.............~~~..........TT##",
	"##..HHHHTTHHHH.~~~TT.,,,,,,.TT##",
	"##..HHHHTTHHHH.~~~TT,,,,,,,,..##",
	"##.bHHHHbbHHHH.~~~..,,,,,,,,..##",
	"##.ff==ff.f==fb~~~.f,,,,,,,,TT##",
	"##..f==ff.f==ff~~~bf,,,,,,,.TT##",
	"##FFF==FFFF==FF~~~...,,,,,....##",
	"##ff.==..ff==f.~~~....ff..f...##",
	"##=============BBB============##",
	"##=============BBB============##",
	"##..ff.......S.~~~...ff..f.ff.##",
	"##TT...,,,,,,.b~~~b..,,,,,,.TT##",
	"##TT..,,,,,,,..~~~..,,,,,,,.TT##",
	"##....,,,,,,,..~~~TT,,,,,,,...##",
	"##TT..,,,,,,..b~~~TT,,,,,,....##",
	"##TT...........~~~............##",
	"################################",
	"################################",
]

const SPAWNS := [Vector2i(3, 10), Vector2i(4, 10)]


static func width() -> int:
	var first: String = ROWS[0]
	return first.length()


static func height() -> int:
	return ROWS.size()


static func tile_at(t: Vector2i) -> String:
	if t.y < 0 or t.y >= ROWS.size():
		return "#"
	var row: String = ROWS[t.y]
	if t.x < 0 or t.x >= row.length():
		return "#"
	return row[t.x]


static func is_walkable(t: Vector2i) -> bool:
	return WALKABLE.contains(tile_at(t))
