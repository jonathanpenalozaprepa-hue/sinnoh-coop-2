class_name MapDef
extends RefCounted
## Un mapa del juego ya cargado (sale de un archivo de Tiled en res://maps/).
## Logica pura: sin dibujo ni red. Lo usan el servidor (colisiones, puertas, interaccion)
## y la vista (dibujo).

const WALKABLE := ".,=fBD_rX"

var id := ""
var display_name := ""
var kind := "exterior"                    # "exterior" | "interior"
var theme := ""                           # interiores: "casa" | "laboratorio"
var rows := PackedStringArray()           # una cadena por fila; cada caracter es una casilla
var doors: Dictionary = {}                # Vector2i -> {"map", "tile": Vector2i, "facing": Vector2i}
var signs: Dictionary = {}                # Vector2i -> String (paginas separadas por \n)
var npcs: Array = []                      # [{"name", "tile": Vector2i, "facing": Vector2i, "sprite": String, "text": String}]
var spawns: Array = []                    # Vector2i por hueco de jugador (0 = anfitrion, 1 = invitado)

var _npc_tiles: Dictionary = {}


func width() -> int:
	if rows.is_empty():
		return 0
	return rows[0].length()


func height() -> int:
	return rows.size()


func tile_at(t: Vector2i) -> String:
	var outside := "#" if kind == "exterior" else "W"
	if t.y < 0 or t.y >= rows.size():
		return outside
	var row: String = rows[t.y]
	if t.x < 0 or t.x >= row.length():
		return outside
	return row[t.x]


func npc_index_at(t: Vector2i) -> int:
	return int(_npc_tiles.get(t, -1))


## Casilla por la que se puede caminar (sin contar a los jugadores).
func is_walkable(t: Vector2i) -> bool:
	return WALKABLE.contains(tile_at(t)) and not _npc_tiles.has(t)


func door_at(t: Vector2i) -> Dictionary:
	return doors.get(t, {})


func spawn_for(slot: int) -> Vector2i:
	if slot >= 0 and slot < spawns.size():
		return spawns[slot]
	if not spawns.is_empty():
		return spawns[0]
	return Vector2i.ZERO


func rebuild_index() -> void:
	_npc_tiles = {}
	for i in npcs.size():
		_npc_tiles[(npcs[i] as Dictionary)["tile"]] = i


static func facing_from_text(s: String) -> Vector2i:
	match s:
		"arriba":
			return Vector2i.UP
		"izquierda":
			return Vector2i.LEFT
		"derecha":
			return Vector2i.RIGHT
	return Vector2i.DOWN


## Reemplaza {jugador}, {companero}, {anfitrion} e {invitado} en un texto de dialogo.
static func fill_text(s: String, names: Dictionary) -> String:
	var out := s
	for key in names:
		out = out.replace("{%s}" % str(key), str(names[key]))
	return out
