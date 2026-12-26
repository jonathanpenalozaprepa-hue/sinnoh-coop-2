class_name MapData
extends RefCounted
## Registro de mapas. Los mapas son archivos de Tiled en res://maps/ (los genera tools/gen_maps.py
## y se pueden abrir y editar en Tiled). Aqui se cargan una vez y se guardan en cache.

const TILE := 32
const DIR := "res://maps/"
const EXT := ".json"
const DEFAULT_MAP := "pueblo"
## El orden de esta lista es el indice de mapa que viaja por la red; solo se pueden anadir al final.
const IDS := ["pueblo", "casa_roja", "casa_azul", "laboratorio", "casa_vecina", "ruta_201", "lago_veraz", "pueblo_arena", "ruta_202", "ciudad_jubileo", "ruta_203", "ciudad_pirita",
	"lab_serbal", "centro_arena", "tienda_arena", "casa_arena_1", "casa_arena_2", "escuela", "poketch", "centro_jubileo", "tienda_jubileo",
	"casa_jubileo_1", "casa_jubileo_2", "casa_jubileo_3", "casa_jubileo_4", "centro_pirita", "tienda_pirita", "gimnasio_pirita",
	"casa_pirita_1", "casa_pirita_2", "casa_pirita_3", "casa_pirita_4",
	"puerta_pirita_1", "puerta_pirita_2", "mina_pirita_1", "mina_pirita_2", "galeria_antigua", "tv_jubileo"]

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
	m.encounters = parse_encounters(str(mprops.get("encuentros", "")))
	m.encounters_day = parse_encounters(str(mprops.get("encuentros_tarde", "")))
	m.encounters_night = parse_encounters(str(mprops.get("encuentros_noche", "")))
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
	for t in TrainerData.LIST:
		if str(t["map"]) == map_id:
			m.npcs.append({"name": str(t["name"]), "tile": Vector2i(int(t["tile"][0]), int(t["tile"][1])),
				"facing": MapDef.facing_from_text(str(t["facing"])), "sprite": str(t["sprite"]), "text": str(t["after"]),
				"texts": [], "from": 0, "to": StoryData.NEVER, "flag": "", "trainer": str(t.get("alias", t["id"])), "sight": int(t["sight"])})
	for n in StoryData.STORY_NPCS:
		if str(n[0]) == map_id:
			m.npcs.append({"name": str(n[1]), "tile": Vector2i(int(n[3]), int(n[4])), "facing": MapDef.facing_from_text(str(n[5])),
				"sprite": str(n[2]), "text": str(n[7]), "texts": [], "from": int(n[6]), "to": int(n[6]), "flag": ""})
	for step in StoryData.ZONES:
		var z: Array = StoryData.ZONES[step]
		if str(z[0]) != map_id:
			continue
		var tiles: Array = []
		for ty in int(z[5]):
			for tx in int(z[4]):
				tiles.append(Vector2i(int(z[2]) + tx, int(z[3]) + ty))
		m.zones.append({"event": str(z[1]), "step": int(step), "tiles": tiles})
	m.rebuild_index()
	return m


## Tabla de encuentros: "especie:min-max:peso,especie:min-max:peso". Ignora las entradas mal escritas.
static func parse_encounters(text: String) -> Array:
	var out: Array = []
	for part in text.split(",", false):
		var f := part.strip_edges().split(":")
		if f.size() != 3 or not BattleData.has_species(f[0]):
			continue
		var lv := f[1].split("-")
		var lo := int(lv[0])
		var hi := int(lv[1]) if lv.size() > 1 else lo
		var weight := int(f[2])
		if lo < 1 or hi < lo or weight <= 0:
			continue
		out.append({"species": f[0], "min": lo, "max": hi, "weight": weight})
	return out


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
				"blocked_until": int(p.get("bloqueada_hasta", -1)),
			}
		"sign":
			m.signs[tile] = str(p.get("texto", ""))
		"npc":
			var variants: Array = []
			for key in p:
				var ks := str(key)
				if ks.begins_with("texto@"):
					variants.append([int(ks.substr(6)), str(p[key])])
			m.npcs.append({
				"name": str(o.get("name", "")),
				"tile": tile,
				"facing": MapDef.facing_from_text(str(p.get("mira", "abajo"))),
				"sprite": str(p.get("sprite", "man")),
				"text": str(p.get("texto", "")),
				"texts": variants,
				"from": int(p.get("desde", 0)),
				"to": int(p.get("hasta", StoryData.NEVER)),
				"flag": str(p.get("marca", "")),
			})
		"zone":
			var x0 := tile.x
			var y0 := tile.y
			var x1 := int(ceil((float(o.get("x", 0)) + float(o.get("width", TILE))) / TILE))
			var y1 := int(ceil((float(o.get("y", 0)) + float(o.get("height", TILE))) / TILE))
			var tiles: Array = []
			for ty in range(y0, y1):
				for tx in range(x0, x1):
					tiles.append(Vector2i(tx, ty))
			m.zones.append({"event": str(p.get("evento", "")), "step": int(p.get("paso", 0)), "tiles": tiles})
		"spawn":
			var slot := int(p.get("jugador", 0))
			while m.spawns.size() <= slot:
				m.spawns.append(tile)
			m.spawns[slot] = tile
