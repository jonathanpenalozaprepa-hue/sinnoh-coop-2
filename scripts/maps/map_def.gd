class_name MapDef
extends RefCounted
## Un mapa del juego ya cargado (sale de un archivo de Tiled en res://maps/).
## Logica pura: sin dibujo ni red. Lo usan el servidor (colisiones, puertas, interaccion)
## y la vista (dibujo).
##
## Los personajes pueden depender de la historia: cada NPC tiene una ventana de pasos (desde..hasta), una
## marca opcional (solo se ve si esa marca esta activa) y textos distintos segun el paso. Esa informacion
## viaja en un "contexto" {"step": int, "flags": Dictionary}; sin contexto se usa el final del capitulo.

const WALKABLE := ".,=fBD_rX"

var id := ""
var display_name := ""
var kind := "exterior"                    # "exterior" | "interior"
var theme := ""                           # interiores: "casa" | "laboratorio"
var rows := PackedStringArray()           # una cadena por fila; cada caracter es una casilla
## Puertas. Vector2i -> {"map", "tile": Vector2i, "facing": Vector2i, "blocked_until": int}
## "blocked_until": mientras el paso de la historia sea <= ese valor la puerta no se abre (-1 = siempre abierta).
var doors: Dictionary = {}
var signs: Dictionary = {}                # Vector2i -> String (paginas separadas por \n)
## [{"name", "tile": Vector2i, "facing": Vector2i, "sprite": String, "text": String, "texts": [[paso, texto]],
##   "from": int, "to": int, "flag": String}]
var npcs: Array = []
var spawns: Array = []                    # Vector2i por hueco de jugador (0 = anfitrion, 1 = invitado)
## Zonas de espera de la historia: [{"event": String, "step": int, "tiles": [Vector2i]}]
var zones: Array = []
## Pokemon salvajes de la hierba alta: [{"species": String, "min": int, "max": int, "weight": int}]
var encounters: Array = []                 # manana (y todo el dia si no hay otras)
var encounters_day: Array = []             # tarde
var encounters_night: Array = []

var _npc_tiles: Dictionary = {}           # Vector2i -> [indices de NPC en esa casilla]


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


# ---------------------------------------------------------------- personajes y la historia

static func ctx_step(ctx: Dictionary) -> int:
	return int(ctx.get("step", 99))


## Se ve (y bloquea el paso) el NPC `i` con este contexto?
func npc_visible(i: int, ctx: Dictionary = {}) -> bool:
	if i < 0 or i >= npcs.size():
		return false
	var n: Dictionary = npcs[i]
	var step := ctx_step(ctx)
	if step < int(n["from"]) or step > int(n["to"]):
		return false
	var flag := str(n["flag"])
	if flag != "" and not bool((ctx.get("flags", {}) as Dictionary).get(flag, false)):
		return false
	return true


## NPC visible en la casilla `t` (-1 si no hay).
func npc_index_at(t: Vector2i, ctx: Dictionary = {}) -> int:
	for i in (_npc_tiles.get(t, []) as Array):
		if npc_visible(int(i), ctx):
			return int(i)
	return -1


## Texto del NPC `i` en ese paso: el de la ultima variante cuyo paso inicial ya llego.
func npc_text(i: int, step: int) -> String:
	var n: Dictionary = npcs[i]
	var best := str(n["text"])
	var best_from := -1
	for entry in (n["texts"] as Array):
		var e: Array = entry
		if int(e[0]) <= step and int(e[0]) > best_from:
			best_from = int(e[0])
			best = str(e[1])
	return best


## Casilla por la que se puede caminar (sin contar a los jugadores).
func is_walkable(t: Vector2i, ctx: Dictionary = {}) -> bool:
	return WALKABLE.contains(tile_at(t)) and npc_index_at(t, ctx) < 0


## Zona de espera de la historia que cubre la casilla `t` en ese paso ({} si no hay).
func zone_at(t: Vector2i, step: int) -> Dictionary:
	for z in zones:
		var zd: Dictionary = z
		if int(zd["step"]) == step and (zd["tiles"] as Array).has(t):
			return zd
	return {}


func door_at(t: Vector2i) -> Dictionary:
	return doors.get(t, {})


func spawn_for(slot: int) -> Vector2i:
	if slot >= 0 and slot < spawns.size():
		return spawns[slot]
	if not spawns.is_empty():
		return spawns[0]
	return Vector2i.ZERO


## Elige un Pokemon salvaje de la tabla del mapa segun los pesos. `roll` en [0, 1). {} si no hay tabla.
## Donde puede saltar un salvaje: hierba alta, o el suelo de una cueva.
func wild_tile(cell: Vector2i) -> bool:
	return tile_at(cell) == ("_" if theme == "cueva" else ",")


func encounters_for(stage: int) -> Array:
	var table: Array = [encounters, encounters_day, encounters_night][clampi(stage, 0, 2)]
	return encounters if table.is_empty() else table


func pick_encounter(roll: float, level_roll: float, stage: int = 0) -> Dictionary:
	var table := encounters_for(stage)
	var total := 0
	for e in table:
		total += int((e as Dictionary)["weight"])
	if total <= 0:
		return {}
	var acc := 0.0
	var target := clampf(roll, 0.0, 0.9999) * float(total)
	for e in table:
		var ed: Dictionary = e
		acc += float(ed["weight"])
		if target < acc:
			var lo := int(ed["min"])
			var hi := maxi(lo, int(ed["max"]))
			var lvl := lo + int(floor(clampf(level_roll, 0.0, 0.9999) * float(hi - lo + 1)))
			return {"species": str(ed["species"]), "level": lvl}
	return {}


func rebuild_index() -> void:
	_npc_tiles = {}
	for i in npcs.size():
		var t: Vector2i = (npcs[i] as Dictionary)["tile"]
		if not _npc_tiles.has(t):
			_npc_tiles[t] = []
		(_npc_tiles[t] as Array).append(i)


static func facing_from_text(s: String) -> Vector2i:
	match s:
		"arriba":
			return Vector2i.UP
		"izquierda":
			return Vector2i.LEFT
		"derecha":
			return Vector2i.RIGHT
	return Vector2i.DOWN


## Reemplaza {jugador}, {companero}, {anfitrion} e {invitado} (y lo que haya en `names`) en un texto de dialogo.
static func fill_text(s: String, names: Dictionary) -> String:
	var out := s
	for key in names:
		out = out.replace("{%s}" % str(key), str(names[key]))
	return out
