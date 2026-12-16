class_name MapData
extends RefCounted
## Mapa de prueba (H0). Se sustituira por mapas importados de Tiled en H4.
##   #  roca (no transitable)     T  arbol (no transitable)
##   ~  agua (no transitable)     ,  hierba alta (transitable; ahi ira el combate en H1)
##   .  suelo (transitable)

const TILE := 32

const ROWS := [
	"########################",
	"#......................#",
	"#..TT.......~~~~...TT..#",
	"#..TT.......~~~~...TT..#",
	"#...........~~~~.......#",
	"#,,,,,,.....~~~~.,,,,,,#",
	"#,,,,,,.....~~~~.,,,,,,#",
	"#,,,,,,..............,,#",
	"#...........~~~~.......#",
	"#..TT.......~~~~...TT..#",
	"#..TT..................#",
	"#......................#",
	"#......................#",
	"########################",
]

const SPAWNS := [Vector2i(3, 11), Vector2i(4, 11)]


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
	var c := tile_at(t)
	return c == "." or c == ","
