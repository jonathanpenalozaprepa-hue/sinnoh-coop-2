class_name WorldSave
extends RefCounted
## Datos de un mundo guardado (logica pura: sin disco ni red, facil de probar).
##
## Un mundo es un Dictionary que se guarda como JSON:
##   format, world_id, name, created, saved, revision,
##   stats {battles, wins, losses}, story {step, picks, twins}, slots [slot0, slot1]
## story: paso de la historia (ver StoryData), iniciales elegidos y los de los gemelos.
## Cada slot (0 = anfitrion, 1 = invitado):
##   player_id, name, body (-1 sin elegir, 0 chico, 1 chica), map (id del mapa donde esta), tile [x, y], facing [x, y], team [{species, level, nick}],
##   battles, wins, losses

const FORMAT := 1
const MAX_TEAM := 6
const MAX_NAME := 16
const CODE_PREFIX := "SCW1"


static func new_world(world_name: String) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	return {
		"format": FORMAT,
		"world_id": new_id(),
		"name": clean_name(world_name, "Mi mundo"),
		"created": now,
		"saved": now,
		"revision": 0,
		"stats": {"battles": 0, "wins": 0, "losses": 0},
		"story": StoryData.default_state(),
		"slots": [_new_slot(0), _new_slot(1)],
	}


static func new_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(5)
	return bytes.hex_encode()


## Casa donde empieza cada jugador en un mundo nuevo (0 = anfitrion, 1 = invitado).
static func home_map(slot: int) -> String:
	return "casa_roja" if slot == 0 else "casa_azul"


static func _new_slot(slot: int) -> Dictionary:
	var home := home_map(slot)
	var spawn := MapData.get_map(home).spawn_for(slot)
	return {
		"player_id": "",
		"name": "Anfitrión" if slot == 0 else "Invitado",
		"body": -1,
		"map": home,
		"tile": [spawn.x, spawn.y],
		"facing": [0, -1],
		"team": [],
		"battles": 0,
		"wins": 0,
		"losses": 0,
	}


static func clean_name(raw: String, fallback: String) -> String:
	var s := raw.strip_edges()
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 32 and c != 127:
			out += s[i]
	out = out.left(MAX_NAME).strip_edges()
	return fallback if out.is_empty() else out


static func valid_id(id: String) -> bool:
	if id.length() < 4 or id.length() > 32:
		return false
	for i in id.length():
		var c := id.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 97 and c <= 122)
		if not ok:
			return false
	return true


## Revisa y repara un mundo (lo carga del disco o de un codigo importado).
## Devuelve {"ok": bool, "world": Dictionary, "error": String}. Nunca confia en el contenido:
## cualquier valor fuera de rango se corrige o el mundo se rechaza.
static func sanitize(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return _fail("El archivo no es un mundo válido.")
	var d: Dictionary = raw
	if int(d.get("format", 0)) != FORMAT:
		return _fail("Versión de mundo no compatible (formato %s)." % str(d.get("format", "?")))
	var wid := str(d.get("world_id", ""))
	if not valid_id(wid):
		return _fail("El identificador del mundo no es válido.")
	var slots_raw: Variant = d.get("slots", null)
	if typeof(slots_raw) != TYPE_ARRAY or (slots_raw as Array).size() != 2:
		return _fail("El mundo no tiene los dos jugadores.")
	var stats_in: Dictionary = {}
	if typeof(d.get("stats", null)) == TYPE_DICTIONARY:
		stats_in = d["stats"]
	var world := {
		"format": FORMAT,
		"world_id": wid,
		"name": clean_name(str(d.get("name", "")), "Mundo importado"),
		"created": maxi(0, int(d.get("created", 0))),
		"saved": maxi(0, int(d.get("saved", 0))),
		"revision": maxi(0, int(d.get("revision", 0))),
		"stats": {
			"battles": maxi(0, int(stats_in.get("battles", 0))),
			"wins": maxi(0, int(stats_in.get("wins", 0))),
			"losses": maxi(0, int(stats_in.get("losses", 0))),
		},
		"story": StoryData.sanitize(d.get("story", null)),
		"slots": [],
	}
	var slots_in: Array = slots_raw
	for i in 2:
		world["slots"].append(_sanitize_slot(slots_in[i], i))
	return {"ok": true, "world": world, "error": ""}


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "world": {}, "error": msg}


static func _sanitize_slot(raw: Variant, slot: int) -> Dictionary:
	var base := _new_slot(slot)
	if typeof(raw) != TYPE_DICTIONARY:
		return base
	var s: Dictionary = raw
	var pid := str(s.get("player_id", ""))
	base["player_id"] = pid if (pid.length() <= 64 and _printable(pid)) else ""
	base["name"] = clean_name(str(s.get("name", "")), str(base["name"]))
	base["body"] = clampi(int(s.get("body", -1)), -1, 1)
	var map_id := str(s.get("map", MapData.DEFAULT_MAP))
	base["map"] = map_id if MapData.is_valid_id(map_id) else MapData.DEFAULT_MAP
	base["tile"] = _vec2(s.get("tile", null), base["tile"])
	base["facing"] = _vec2(s.get("facing", null), base["facing"])
	var f: Array = base["facing"]
	if absi(int(f[0])) + absi(int(f[1])) != 1:
		base["facing"] = [0, 1]
	for k in ["battles", "wins", "losses"]:
		base[k] = maxi(0, int(s.get(k, 0)))
	base["team"] = _sanitize_team(s.get("team", null))
	return base


static func _printable(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 33 or c > 126:
			return false
	return true


static func _vec2(raw: Variant, fallback: Array) -> Array:
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() == 2:
		var a: Array = raw
		if (typeof(a[0]) == TYPE_INT or typeof(a[0]) == TYPE_FLOAT) and (typeof(a[1]) == TYPE_INT or typeof(a[1]) == TYPE_FLOAT):
			return [int(a[0]), int(a[1])]
	return fallback.duplicate()


static func _sanitize_team(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	var known: Array = BattleData.species_ids()
	for m in raw:
		if out.size() >= MAX_TEAM:
			break
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var sp := str((m as Dictionary).get("species", ""))
		if not known.has(sp):
			continue
		out.append({
			"species": sp,
			"level": clampi(int((m as Dictionary).get("level", 1)), 1, 100),
			"nick": clean_name(str((m as Dictionary).get("nick", "")), "").left(12),
		})
	return out


# ---------------------------------------------------------------- jugadores

## Asigna el hueco del invitado (1) al jugador `player_id`. El hueco 0 es siempre del anfitrion.
## Devuelve 1 si es el invitado (nuevo o el mismo de antes) o -1 si el hueco ya es de otra persona.
static func claim_guest_slot(world: Dictionary, player_id: String, guest_name: String) -> int:
	var slots: Array = world["slots"]
	if str((slots[0] as Dictionary)["player_id"]) == player_id:
		return -1   # el anfitrion no puede ser tambien el invitado
	var s: Dictionary = slots[1]
	var holder := str(s["player_id"])
	if holder.is_empty():
		s["player_id"] = player_id
		s["name"] = clean_name(guest_name, "Invitado")
		return 1
	if holder == player_id:
		s["name"] = clean_name(guest_name, str(s["name"]))
		return 1
	return -1


## El anfitrion siempre ocupa el hueco 0 (en un mundo importado pasa a ser el nuevo anfitrion).
static func claim_host_slot(world: Dictionary, player_id: String, host_name: String) -> void:
	var slots: Array = world["slots"]
	var s: Dictionary = slots[0]
	s["player_id"] = player_id
	s["name"] = clean_name(host_name, str(s["name"]))
	# El invitado no puede ser la misma persona que el anfitrion.
	var g: Dictionary = slots[1]
	if str(g["player_id"]) == player_id:
		g["player_id"] = ""


static func release_guest_slot(world: Dictionary) -> void:
	var slots: Array = world["slots"]
	(slots[1] as Dictionary)["player_id"] = ""


## Aspecto elegido por el jugador del hueco (0 = chico, 1 = chica). Solo se puede elegir una vez.
## Devuelve true si se aplico.
static func set_slot_body(world: Dictionary, slot: int, body: int) -> bool:
	var s: Dictionary = (world["slots"] as Array)[slot]
	if body < 0 or body > 1 or int(s.get("body", -1)) != -1:
		return false
	s["body"] = body
	return true


static func slot_body(world: Dictionary, slot: int) -> int:
	return int(((world["slots"] as Array)[slot] as Dictionary).get("body", -1))


static func set_slot_position(world: Dictionary, slot: int, map_id: String, tile: Vector2i, facing: Vector2i) -> void:
	var s: Dictionary = (world["slots"] as Array)[slot]
	s["map"] = map_id if MapData.is_valid_id(map_id) else MapData.DEFAULT_MAP
	s["tile"] = [tile.x, tile.y]
	s["facing"] = [facing.x, facing.y]


## Mapa guardado de un hueco.
static func slot_map(world: Dictionary, slot: int) -> String:
	var s: Dictionary = (world["slots"] as Array)[slot]
	var map_id := str(s.get("map", MapData.DEFAULT_MAP))
	return map_id if MapData.is_valid_id(map_id) else MapData.DEFAULT_MAP


## Casilla guardada de un hueco; si ya no es transitable (el mapa cambio) o esta ocupada por `avoid`
## (la casilla del companero SI esta en el mismo mapa), usa un punto de inicio del mapa.
static func slot_tile(world: Dictionary, slot: int, avoid: Vector2i = Vector2i(-1, -1)) -> Vector2i:
	var s: Dictionary = (world["slots"] as Array)[slot]
	var m := MapData.get_map(slot_map(world, slot))
	var t: Array = s["tile"]
	var tile := Vector2i(int(t[0]), int(t[1]))
	if m.is_walkable(tile) and tile != avoid and not m.doors.has(tile):
		return tile
	for sp in m.spawns:
		if sp != avoid:
			return sp
	return m.spawn_for(0)


static func slot_facing(world: Dictionary, slot: int) -> Vector2i:
	var s: Dictionary = (world["slots"] as Array)[slot]
	var f: Array = s["facing"]
	return Vector2i(int(f[0]), int(f[1]))


## Los primeros combatientes de cada equipo, listos para BattleEngine.setup().
## Devuelve {} si el jugador aun no tiene ningun Pokemon.
static func lead_spec(world: Dictionary, slot: int) -> Dictionary:
	var s: Dictionary = (world["slots"] as Array)[slot]
	var team: Array = s["team"]
	if team.is_empty():
		return {}
	var m: Dictionary = team[0]
	return {"species": str(m["species"]), "level": int(m["level"])}


static func has_team(world: Dictionary, slot: int) -> bool:
	return not ((((world["slots"] as Array)[slot]) as Dictionary)["team"] as Array).is_empty()


# ---------------------------------------------------------------- historia

static func story(world: Dictionary) -> Dictionary:
	return world["story"]


static func story_step(world: Dictionary) -> int:
	return int((world["story"] as Dictionary).get("step", 0))


static func set_story_step(world: Dictionary, step: int) -> void:
	(world["story"] as Dictionary)["step"] = clampi(step, 0, StoryData.LAST_STEP)


## Entrega los iniciales (nivel 5) a los dos jugadores y guarda las elecciones. `picks` = [inicial del
## anfitrion, inicial del invitado]; `twins` = {dante, dalia}. Devuelve false si algo no es valido.
static func give_starters(world: Dictionary, picks: Array, twins: Dictionary) -> bool:
	if picks.size() != 2 or not StoryData.is_starter(str(picks[0])) or not StoryData.is_starter(str(picks[1])):
		return false
	if str(picks[0]) == str(picks[1]):
		return false
	var st: Dictionary = world["story"]
	st["picks"] = [str(picks[0]), str(picks[1])]
	var tw := {"dante": "", "dalia": ""}
	for k in ["dante", "dalia"]:
		var sp := str(twins.get(k, ""))
		tw[k] = sp if StoryData.is_starter(sp) else ""
	st["twins"] = tw
	for slot in 2:
		var s: Dictionary = (world["slots"] as Array)[slot]
		s["team"] = [{"species": str(picks[slot]), "level": StoryData.STARTER_LEVEL, "nick": ""}]
	return true


static func record_battle(world: Dictionary, won: bool) -> void:
	var st: Dictionary = world["stats"]
	st["battles"] = int(st["battles"]) + 1
	st[("wins" if won else "losses")] = int(st["wins" if won else "losses"]) + 1
	for s in (world["slots"] as Array):
		var sd: Dictionary = s
		sd["battles"] = int(sd["battles"]) + 1
		sd[("wins" if won else "losses")] = int(sd["wins" if won else "losses"]) + 1


# ---------------------------------------------------------------- exportar / importar

## Codigo de texto: SCW1.<bytes>.<sha8>.<base64 del JSON comprimido>
## Se copia al portapapeles; quien lo recibe lo pega en "Importar mundo".
static func export_code(world: Dictionary) -> String:
	var json := JSON.stringify(world)
	var raw := json.to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var b64 := Marshalls.raw_to_base64(packed)
	return "%s.%d.%s.%s" % [CODE_PREFIX, raw.size(), json.sha256_text().left(8), b64]


## Devuelve {"ok", "world", "error"}. Un codigo roto, cortado o modificado se rechaza con un mensaje claro.
static func import_code(code: String) -> Dictionary:
	var clean := ""
	for i in code.length():
		var c := code.unicode_at(i)
		if c > 32 and c != 127:
			clean += code[i]
	var parts := clean.split(".", true, 3)
	if parts.size() != 4 or parts[0] != CODE_PREFIX:
		return _fail("Eso no parece un código de mundo (debe empezar por %s)." % CODE_PREFIX)
	var size := int(parts[1])
	if size <= 0 or size > 262144:
		return _fail("El código está dañado (tamaño no válido).")
	var packed := Marshalls.base64_to_raw(parts[3])
	if packed.is_empty():
		return _fail("El código está incompleto o dañado.")
	var raw := packed.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size:
		return _fail("El código está incompleto o dañado (no se pudo descomprimir).")
	var json := raw.get_string_from_utf8()
	if json.sha256_text().left(8) != parts[2]:
		return _fail("El código no coincide con su firma: se copió mal o fue modificado.")
	var parsed: Variant = JSON.parse_string(json)
	var res := sanitize(parsed)
	if bool(res["ok"]):
		release_ownership(res["world"])
	return res


## Al importar, nadie es dueno de los huecos: quien importe sera el anfitrion y el primero en unirse, el invitado.
static func release_ownership(world: Dictionary) -> void:
	for s in (world["slots"] as Array):
		(s as Dictionary)["player_id"] = ""
