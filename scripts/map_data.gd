class_name MapData
extends RefCounted
## Registro de mapas. Los mapas son archivos de Tiled en res://maps/ (los genera tools/gen_maps.py
## y se pueden abrir y editar en Tiled). Aqui se cargan una vez y se guardan en cache.

const TILE := 32
const DIR := "res://maps/"
const EXT := ".json"
const DEFAULT_MAP := "pueblo"
## El orden de esta lista es el indice de mapa que viaja por la red; solo se pueden anadir al final.
const IDS := ["pueblo", "casa_roja", "casa_azul", "laboratorio", "casa_vecina"]

static var _cache: Dictionary = {}


static func ids() -> Array:
	return IDS


static func is_valid_id(map_id: String) -> bool:
	return IDS.has(map_id)


static func index_of(map_id: String) -> int:
	return IDS.find(map_id)


static func id_at(index: int) -> String:
	if index >= 0 and index < IDS.size():
		return str(IDS[index])
	return DEFAULT_MAP


## Devuelve el mapa (o el de por defecto si el identificador no existe). Nunca devuelve null
## salvo que falte el archivo del mapa por defecto.
static func get_map(map_id: String) -> MapDef:
	var wanted := map_id if is_valid_id(map_id) else DEFAULT_MAP
	if _cache.has(wanted):
		return _cache[wanted]
	var m := load_map(wanted)
	if m != null:
		_cache[wanted] = m
	return m


static func load_map(map_id: String) -> MapDef:
	var path := DIR + map_id + EXT
	var raw: Variant = null
	var res := load(path)
	if res is JSON:
		raw = (res as JSON).data
	elif FileAccess.file_exists(path):
		raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(raw) != TYPE_DICTIONARY:
		push_error("No se pudo leer el mapa %s" % path)
		return null
	return parse(map_id, raw as Dictionary)


static func _props(d: Dictionary) -> Dictionary:
	var out := {}
	for p in (d.get("properties", []) as Array):
		var pd: Dictionary = p
		out[str(pd.get("name", ""))] = pd.get("value")
	return out


## Convierte un mapa de Tiled (JSON ya leido) en un MapDef.
static func parse(map_id: String, raw: Dictionary) -> MapDef:
	var m := MapDef.new()
	m.id = map_id
	var mprops := _props(raw)
	m.display_name = str(mprops.get("nombre", map_id))
	m.kind = str(mprops.get("tipo", "exterior"))
	m.theme = str(mprops.get("tema", "casa" if m.kind == "interior" else ""))
	var w := int(raw.get("width", 0))
	var h := int(raw.get("height", 0))

	# gid -> caracter, segun la propiedad "char" de cada patron de la leyenda
	var chars: Dictionary = {}
	for ts in (raw.get("tilesets", []) as Array):
		var tsd: Dictionary = ts
		var first := int(tsd.get("firstgid", 1))
		for t in (tsd.get("tiles", []) as Array):
			var td: Dictionary = t
			var tp := _props(td)
			if tp.has("char"):
				chars[first + int(td.get("id", 0))] = str(tp["char"])

	var rows := PackedStringArray()
	for layer in (raw.get("layers", []) as Array):
		var ld: Dictionary = layer
		var lname := str(ld.get("name", ""))
		var ltype := str(ld.get("type", ""))
		if ltype == "tilelayer" and lname == "terreno":
			var data: Array = ld.get("data", [])
			for y in h:
				var line := ""
				for x in w:
					var gid := 0
					var i := y * w + x
					if i < data.size():
						gid = int(data[i])
					line += str(chars.get(gid, "#" if m.kind == "exterior" else "W"))
				rows.append(line)
		elif ltype == "objectgroup":
			for o in (ld.get("objects", []) as Array):
				_parse_object(m, o as Dictionary)
	m.rows = rows
	m.rebuild_index()
	return m


static func _parse_object(m: MapDef, o: Dictionary) -> void:
	var kind := str(o.get("class", o.get("type", "")))
	var tile := Vector2i(int(floor(float(o.get("x", 0)) / TILE)), int(floor(float(o.get("y", 0)) / TILE)))
	var p := _props(o)
	match kind:
		"door":
			m.doors[tile] = {
				"map": str(p.get("destino", "")),
				"tile": Vector2i(int(p.get("destino_x", 0)), int(p.get("destino_y", 0))),
				"facing": MapDef.facing_from_text(str(p.get("mira", "abajo"))),
			}
		"sign":
			m.signs[tile] = str(p.get("texto", ""))
		"npc":
			m.npcs.append({
				"name": str(o.get("name", "")),
				"tile": tile,
				"facing": MapDef.facing_from_text(str(p.get("mira", "abajo"))),
				"sprite": str(p.get("sprite", "man")),
				"text": str(p.get("texto", "")),
			})
		"spawn":
			var slot := int(p.get("jugador", 0))
			while m.spawns.size() <= slot:
				m.spawns.append(tile)
			m.spawns[slot] = tile
