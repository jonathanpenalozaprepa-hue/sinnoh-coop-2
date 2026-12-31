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
const BOXES := 8            # cajas del PC
const BOX_SIZE := 30
const MAX_NAME := 16
const START_BALLS := 0        # las entrega el profesor Serbal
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
		"clock": DayClock.START,
		"life": LifeData.fresh(),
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
		"balls": START_BALLS,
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
		"clock": fposmod(float(d.get("clock", DayClock.START)), DayClock.DAY),
		"life": LifeData.sanitize(d.get("life", null)),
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
	base["balls"] = clampi(int(s.get("balls", START_BALLS)), 0, 99)
	base["team"] = _sanitize_team(s.get("team", null))
	if typeof(s.get("boxes", null)) == TYPE_ARRAY:
		var kept_boxes: Array = []
		for k in BOXES:
			kept_boxes.append(_sanitize_team((s["boxes"] as Array)[k] if k < (s["boxes"] as Array).size() else [], BOX_SIZE))
		base["boxes"] = kept_boxes
	if s.has("money"):
		base["money"] = clampi(int(s["money"]), 0, 999999)
	if typeof(s.get("bag", null)) == TYPE_DICTIONARY:
		var bag := {}
		for k in s["bag"]:
			if ItemData.exists(str(k)):
				bag[str(k)] = clampi(int(s["bag"][k]), 0, 99)
		base["bag"] = bag
	for list_key in ["keys", "seen", "caught"]:
		if typeof(s.get(list_key, null)) == TYPE_ARRAY:
			var kept: Array = []
			for x in s[list_key]:
				if typeof(x) == TYPE_STRING and (ItemData.KEY_ITEMS.has(x) if list_key == "keys" else BattleData.has_species(x)):
					kept.append(x)
			base[list_key] = kept
	if typeof(s.get("taken", null)) == TYPE_ARRAY:
		base["taken"] = (s["taken"] as Array).filter(func(x): return typeof(x) == TYPE_STRING and x.length() < 60)
	for counter in ["repel", "steps", "egg"]:
		if s.has(counter):
			base[counter] = clampi(int(s[counter]), 0, 9999999)
	if s.has("coupons") and typeof(s["coupons"]) == TYPE_ARRAY:
		base["coupons"] = (s["coupons"] as Array).filter(func(x): return StoryData.COUPON_NPCS.has(x))
	if MapData.is_valid_id(str(s.get("respawn", ""))):
		base["respawn"] = str(s["respawn"])
		base["respawn_tile"] = _vec2(s.get("respawn_tile", null), [5, 7])
	if typeof(s.get("rematch", null)) == TYPE_DICTIONARY:
		var days := {}
		for k in s["rematch"]:
			if TrainerData.rematchable(str(k)):
				days[str(k)] = str(s["rematch"][k]).left(10)
		base["rematch"] = days
	var beaten: Variant = s.get("beaten", null)
	if typeof(beaten) == TYPE_ARRAY:
		base["beaten"] = (beaten as Array).filter(func(x): return typeof(x) == TYPE_STRING and not TrainerData.get_trainer(x).is_empty())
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


static func _sanitize_team(raw: Variant, limit: int = MAX_TEAM) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	var known: Array = BattleData.species_ids()
	for m in raw:
		if out.size() >= limit:
			break
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var sp := str((m as Dictionary).get("species", ""))
		if not known.has(sp):
			continue
		var entry := {
			"species": sp,
			"level": clampi(int((m as Dictionary).get("level", 1)), 1, 100),
			"nick": clean_name(str((m as Dictionary).get("nick", "")), "").left(12),
		}
		# Naturaleza, IV, EV y origen (antes de los PS, que dependen de ellos).
		if (m as Dictionary).has("nat"):
			entry["nat"] = MonStats.clamp_nature(int(m["nat"]))
		if typeof(m.get("iv", null)) == TYPE_ARRAY:
			entry["iv"] = MonStats.ivs_of(m)
		if typeof(m.get("ev", null)) == TYPE_ARRAY:
			entry["ev"] = MonStats.evs_of(m)
		if (m as Dictionary).has("ot"):
			entry["ot"] = clampi(int(m["ot"]), 0, 99999)
			entry["otn"] = clean_name(str(m.get("otn", "")), "Entrenador")
		if (m as Dictionary).has("met"):
			entry["met"] = str(m["met"]) if MapData.is_valid_id(str(m["met"])) else ""
			entry["ml"] = clampi(int(m.get("ml", 1)), 1, 100)
		if (m as Dictionary).has("hp"):
			entry["hp"] = clampi(int(m["hp"]), 0, max_hp(entry))
		if ["par", "slp", "frz", "brn", "psn", "tox"].has(str((m as Dictionary).get("status", ""))):
			entry["status"] = str(m["status"])
		for key in ["ab", "sx", "fr", "sh", "lux"]:
			if (m as Dictionary).has(key):
				entry[key] = clampi(int(m[key]), 0, 255 if key == "fr" else 99)
		if (m as Dictionary).has("xp"):
			entry["xp"] = MonStats.xp_of({"species": sp, "level": entry["level"], "xp": int(m["xp"]), "xv": int(m.get("xv", 1))})
			entry["xv"] = 2
		for key in ["moves", "learn"]:
			if typeof(m.get(key, null)) == TYPE_ARRAY:
				var list: Array = []
				for id in m[key]:
					if typeof(id) == TYPE_STRING and BattleData.MOVES.has(id) and not list.has(id):
						list.append(id)
				if key == "moves":
					list = list.slice(0, 4)
				if not list.is_empty():
					entry[key] = list
		for key in ["evo", "evofx"]:
			if BattleData.has_species(str((m as Dictionary).get(key, ""))):
				entry[key] = str(m[key])
		if bool((m as Dictionary).get("ask_nick", false)):
			entry["ask_nick"] = true
		if Accessories.LIST.has(str(m.get("acc", ""))):
			entry["acc"] = str(m["acc"])
		if ItemData.ITEMS.has(str(m.get("item", ""))) and str(m["item"]) != "ball":
			entry["item"] = str(m["item"])
		if typeof(m.get("ppup", null)) == TYPE_DICTIONARY:
			var ups := {}
			for id in m["ppup"]:
				if BattleData.MOVES.has(str(id)):
					ups[str(id)] = clampi(int(m["ppup"][id]), 0, 3)
			entry["ppup"] = ups
		if typeof(m.get("pp", null)) == TYPE_DICTIONARY:
			var pp := {}
			for id in m["pp"]:
				if BattleData.MOVES.has(str(id)):
					pp[str(id)] = clampi(int(m["pp"][id]), 0, max_pp(entry, str(id)))
			entry["pp"] = pp
		out.append(entry)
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
	if (m.is_walkable(tile) or rock_broken(world, slot, m.id, tile)) and tile != avoid and not m.doors.has(tile):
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


## Equipo completo para el combate; "idx" es su posicion guardada.
static func team_specs(world: Dictionary, slot: int) -> Array:
	var out: Array = []
	var team: Array = ((world["slots"] as Array)[slot] as Dictionary)["team"]
	for k in team.size():
		var m: Dictionary = team[k]
		var spec := {"species": str(m["species"]), "level": int(m["level"]), "idx": k}
		for key in ["hp", "status", "ab", "sx", "moves", "pp", "ppup", "item", "nat", "iv", "ev", "fr", "sh", "lux"]:
			if m.has(key):
				spec[key] = m[key]
		spec["xpf"] = MonStats.xp_ratio(m)
		out.append(spec)
	return out


static func max_hp(mon: Dictionary) -> int:
	return int(MonStats.stats_of(mon)["hp"])


static func slot_data(world: Dictionary, slot: int) -> Dictionary:
	return (world["slots"] as Array)[slot]


static func money(world: Dictionary, slot: int) -> int:
	return int(slot_data(world, slot).get("money", ItemData.START_MONEY))


static func add_money(world: Dictionary, slot: int, n: int) -> void:
	slot_data(world, slot)["money"] = clampi(money(world, slot) + n, 0, 999999)


static func item_count(world: Dictionary, slot: int, id: String) -> int:
	if id == "ball":
		return balls(world, slot)
	return int((slot_data(world, slot).get("bag", {}) as Dictionary).get(id, 0))


static func add_item(world: Dictionary, slot: int, id: String, n: int) -> void:
	if id == "ball":
		set_balls(world, slot, balls(world, slot) + n)
		return
	var s := slot_data(world, slot)
	if not s.has("bag"):
		s["bag"] = {}
	s["bag"][id] = clampi(item_count(world, slot, id) + n, 0, 99)


static func add_to_list(world: Dictionary, slot: int, key: String, value: String) -> void:
	var s := slot_data(world, slot)
	if not s.has(key):
		s[key] = []
	if not (s[key] as Array).has(value):
		(s[key] as Array).append(value)


static func heal_team(world: Dictionary, slot: int) -> void:
	for m in slot_data(world, slot)["team"]:
		(m as Dictionary).erase("hp")
		(m as Dictionary).erase("status")
		(m as Dictionary).erase("pp")


static func team_down(world: Dictionary, slot: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	return not team.is_empty() and team.all(func(m): return int((m as Dictionary).get("hp", 1)) <= 0)


## Usa un objeto sobre un Pokemon fuera de combate. Devuelve el mensaje, o "" si no tendria efecto.
static func use_item(world: Dictionary, slot: int, id: String, index: int) -> String:
	var team: Array = slot_data(world, slot)["team"]
	if id == "ball" or index < 0 or index >= team.size() or item_count(world, slot, id) <= 0:
		return ""
	var item: Dictionary = ItemData.info(id)
	var m: Dictionary = team[index]
	var full := max_hp(m)
	var hp := int(m.get("hp", full))
	if item.has("vit"):
		var gain := MonStats.flat(0)
		gain[int(item["vit"])] = 10
		if MonStats.add_evs(m, gain, MonStats.VITAMIN_CAP) == 0:
			return ""
		if m.has("hp") and hp > 0:
			m["hp"] = hp + maxi(0, max_hp(m) - full)
		add_friendship(m, 5)
		add_item(world, slot, id, -1)
		return "%s: sube la base de %s de %s." % [ItemData.item_name(id), MonStats.NAMES[int(item["vit"])],
			BattleData.species_name(str(m["species"]))]
	if item.has("stone"):
		var to := BattleData.stone_evolution(str(m["species"]), id)
		if to == "":
			return ""
		var old_name := BattleData.species_name(str(m["species"]))
		ensure_moves(m)
		if ask_evolution:
			m["evofx"] = str(m["species"])
		m["species"] = to
		if m.has("hp") and hp > 0:
			m["hp"] = hp + maxi(0, max_hp(m) - full)
		var out: Array = ["¡%s evolucionó a %s!" % [old_name, BattleData.species_name(to)]]
		_learn_at(m, int(m["level"]), BattleData.species_name(to), out)
		add_to_list(world, slot, "seen", to)
		add_to_list(world, slot, "caught", to)
		add_item(world, slot, id, -1)
		return " ".join(PackedStringArray(out))
	if item.has("revive"):
		if hp > 0:
			return ""
		m["hp"] = full if item.has("full") else maxi(1, full / 2)
		m.erase("status")
	elif item.has("heal") or item.has("heal_frac"):
		if hp <= 0 or hp >= full:
			return ""
		m["hp"] = mini(full, hp + (int(item["heal"]) if item.has("heal") else full / int(item["heal_frac"])))
	elif item.has("cure"):
		if hp <= 0 or not (item["cure"] as Array).has(str(m.get("status", ""))):
			return ""
		m.erase("status")
	else:
		return ""
	if item.has("bitter"):
		add_friendship(m, -int(item["bitter"]))
	add_item(world, slot, id, -1)
	return "%s usado en %s." % [ItemData.item_name(id), BattleData.species_name(str(m["species"]))]


static func can_learn(mon: Dictionary, id: String) -> bool:
	if not DexData.MACHINES.has(id):
		return false
	var move := str(DexData.MACHINES[id])
	return (BattleData.SPECIES[str(mon["species"])]["tm"] as Array).has(id) and not known_moves(mon).has(move)


static func known_moves(mon: Dictionary) -> Array:
	var copy := mon.duplicate(true)
	ensure_moves(copy)
	return copy["moves"]


## Enseña una MT/MO. `forget` = ataque que se olvida (solo si ya tiene cuatro). Las MT se gastan.
static func teach(world: Dictionary, slot: int, index: int, id: String, forget: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	if index < 0 or index >= team.size() or not can_learn(team[index], id):
		return false
	var reusable := bool(ItemData.info(id)["reusable"])
	var owned := item_count(world, slot, id) > 0 or (id == "hm06" and (slot_data(world, slot).get("keys", []) as Array).has("golpe_roca")) or (id == "hm01" and (slot_data(world, slot).get("keys", []) as Array).has("corte"))
	if not owned:
		return false
	var m: Dictionary = team[index]
	ensure_moves(m)
	var moves: Array = m["moves"]
	var move := str(DexData.MACHINES[id])
	if moves.size() < 4:
		moves.append(move)
	elif forget >= 0 and forget < moves.size():
		(m.get("pp", {}) as Dictionary).erase(moves[forget])
		(m.get("ppup", {}) as Dictionary).erase(moves[forget])
		moves[forget] = move
	else:
		return false
	if not reusable:
		add_item(world, slot, id, -1)
	return true


## Equipa un objeto de la mochila (el que llevara antes vuelve a ella).
static func give_item(world: Dictionary, slot: int, index: int, id: String) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	if index < 0 or index >= team.size() or id == "ball" or DexData.MACHINES.has(id) or not ItemData.ITEMS.has(id) or item_count(world, slot, id) <= 0:
		return false
	take_item(world, slot, index)
	team[index]["item"] = id
	add_item(world, slot, id, -1)
	return true


static func take_item(world: Dictionary, slot: int, index: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	if index < 0 or index >= team.size() or str((team[index] as Dictionary).get("item", "")) == "":
		return false
	var id := str(team[index]["item"])
	if item_count(world, slot, id) >= 99:
		return false
	add_item(world, slot, id, 1)
	team[index].erase("item")
	return true


static func sell_item(world: Dictionary, slot: int, id: String) -> bool:
	var price := int(ItemData.info(id).get("sell", 0))
	if price <= 0 or item_count(world, slot, id) <= 0:
		return false
	add_item(world, slot, id, -1)
	add_money(world, slot, price)
	return true


static func taken(world: Dictionary, slot: int, id: String) -> bool:
	return (slot_data(world, slot).get("taken", []) as Array).has(id)


## Rocas de las cuevas (casilla "Q") que se rompen con Golpe Roca. Rotas quedan para los dos.
static func is_rock(map_id: String, tile: Vector2i) -> bool:
	if is_tree(map_id, tile):
		return true
	var m := MapData.get_map(map_id)
	return m.theme == "cueva" and m.tile_at(tile) == "Q"


## Arbolitos que se cortan con Corte.
const TREES := {"ciudad_vetusta": [Vector2i(42, 9), Vector2i(43, 9)], "ruta_205": [Vector2i(7, 7)], "ruta_204_norte": [Vector2i(7, 7)]}


static func is_tree(map_id: String, tile: Vector2i) -> bool:
	return (TREES.get(map_id, []) as Array).has(tile)


static func rock_id(map_id: String, tile: Vector2i) -> String:
	return "rock_%s_%d_%d" % [map_id, tile.x, tile.y]


static func rock_broken(world: Dictionary, slot: int, map_id: String, tile: Vector2i) -> bool:
	return is_rock(map_id, tile) and taken(world, slot, rock_id(map_id, tile))


static func max_pp(m: Dictionary, id: String) -> int:
	var top := int(BattleData.MOVES[id]["pp"])
	return top + top * int((m.get("ppup", {}) as Dictionary).get(id, 0)) / 5


## Mas PP sobre el ataque numero `move` del Pokemon `index` (tres veces como mucho).
static func use_pp_up(world: Dictionary, slot: int, index: int, move: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	if index < 0 or index >= team.size() or item_count(world, slot, "pp_up") <= 0:
		return false
	var m: Dictionary = team[index]
	ensure_moves(m)
	if move < 0 or move >= (m["moves"] as Array).size():
		return false
	var id := str(m["moves"][move])
	var ups: Dictionary = m.get("ppup", {})
	if int(ups.get(id, 0)) >= 3 or int(BattleData.MOVES[id]["pp"]) < 5:
		return false
	var before := max_pp(m, id)
	ups[id] = int(ups.get(id, 0)) + 1
	m["ppup"] = ups
	if (m.get("pp", {}) as Dictionary).has(id):
		m["pp"][id] = int(m["pp"][id]) + max_pp(m, id) - before
	add_item(world, slot, "pp_up", -1)
	return true


# ---------------------------------------------------------------- loteria

const LOTTERY_PRIZES := ["", "ultra_ball", "pp_up", "exp_share", "max_revive", "master_ball"]   # por cifras iguales


static func trainer_id(world: Dictionary, slot: int) -> int:
	return hash("%s:%d" % [str(world.get("world_id", "")), slot]) % 100000


static func lottery_number(world: Dictionary, date: String) -> int:
	return hash("%s#%s" % [str(world.get("world_id", "")), date]) % 100000


## Cifras iguales contando desde la derecha.
static func lottery_matches(a: int, b: int) -> int:
	var x := "%05d" % a
	var y := "%05d" % b
	var n := 0
	while n < 5 and x[4 - n] == y[4 - n]:
		n += 1
	return n


static func has_species_in_team(world: Dictionary, slot: int, species: String) -> int:
	var team: Array = slot_data(world, slot)["team"]
	for i in team.size():
		var sp := str(team[i]["species"])
		if sp == species or (species == "geodude" and sp == "graveler"):
			return i
	return -1


static func has_beaten(world: Dictionary, slot: int, id: String) -> bool:
	return (((world["slots"] as Array)[slot] as Dictionary).get("beaten", []) as Array).has(id)


static func today() -> String:
	return Time.get_date_string_from_system()


## Una revancha por entrenador y dia real.
static func rematch_ready(world: Dictionary, slot: int, id: String) -> bool:
	var s: Dictionary = (world["slots"] as Array)[slot]
	return TrainerData.rematchable(id) and has_beaten(world, slot, id) and (s.get("keys", []) as Array).has("vs_seeker") \
		and str((s.get("rematch", {}) as Dictionary).get(id, "")) != today()


static func set_beaten(world: Dictionary, slot: int, id: String) -> void:
	var s: Dictionary = (world["slots"] as Array)[slot]
	if TrainerData.rematchable(id):
		if not s.has("rematch"):
			s["rematch"] = {}
		s["rematch"][id] = today()
	if not s.has("beaten"):
		s["beaten"] = []
	if not (s["beaten"] as Array).has(id):
		(s["beaten"] as Array).append(id)


static func has_team(world: Dictionary, slot: int) -> bool:
	return not ((((world["slots"] as Array)[slot]) as Dictionary)["team"] as Array).is_empty()


# ---------------------------------------------------------------- experiencia y captura

static func balls(world: Dictionary, slot: int) -> int:
	return int(((world["slots"] as Array)[slot] as Dictionary).get("balls", START_BALLS))


static func set_balls(world: Dictionary, slot: int, n: int) -> void:
	((world["slots"] as Array)[slot] as Dictionary)["balls"] = clampi(n, 0, 99)


static func team_size(world: Dictionary, slot: int) -> int:
	return (((world["slots"] as Array)[slot] as Dictionary)["team"] as Array).size()


## Fija habilidad y sexo a los Pokemon que aun no los tienen (partidas anteriores, iniciales).
static func ensure_traits(world: Dictionary) -> void:
	# MT de cada lider (tambien para quien gano la medalla antes de que existieran las MT).
	for slot in (world["slots"] as Array).size():
		for prize in [["gym_roco", "tm76"], ["gym_gardenia", "tm86"]]:
			if has_beaten(world, slot, prize[0]) and not taken(world, slot, prize[1]):
				if item_count(world, slot, prize[1]) == 0:
					add_item(world, slot, prize[1], 1)
				var data: Dictionary = world["slots"][slot]
				if not data.has("taken"):
					data["taken"] = []
				(data["taken"] as Array).append(prize[1])
	for s in world["slots"]:
		var all: Array = ((s as Dictionary)["team"] as Array).duplicate()
		for box in (s as Dictionary).get("boxes", []):
			all.append_array(box)
		for m in all:
			ensure_moves(m)
			if not m.has("ab"):
				m["ab"] = randi() % 2
			if not m.has("sx"):
				m["sx"] = randi() % 100
			if not m.has("sh"):
				m["sh"] = roll_shiny()
			_ensure_stats(m)
			if not m.has("ot"):
				m["ot"] = trainer_id(world, (world["slots"] as Array).find(s))
				m["otn"] = str((s as Dictionary).get("name", "Entrenador"))


const SHINY_ODDS := 2048


static func roll_shiny() -> int:
	return 1 if randi() % SHINY_ODDS == 0 else 0


## Con `ask_evolution` la evolucion por nivel queda pendiente hasta que el jugador la vea (y puede cancelarla).
static var ask_evolution := false


## Naturaleza, IV, EV y experiencia de un Pokemon que todavia no los tenga. Los PS que faltaban se respetan.
static func _ensure_stats(m: Dictionary) -> void:
	if not m.has("nat") or not m.has("iv"):
		var before := max_hp(m)
		if not m.has("nat"):
			m["nat"] = randi() % MonStats.NATURES.size()
		if not m.has("iv"):
			m["iv"] = MonStats.random_ivs()
		if m.has("hp") and int(m["hp"]) > 0:
			var full := max_hp(m)
			m["hp"] = clampi(full - (before - int(m["hp"])), 1, full)
			if int(m["hp"]) >= full:
				m.erase("hp")
	if not m.has("ev"):
		m["ev"] = MonStats.flat(0)
	if int(m.get("xv", 1)) < 2:
		m["xp"] = MonStats.xp_of(m)
		m["xv"] = 2


static func add_to_team(world: Dictionary, slot: int, species: String, level: int, traits: Dictionary = {}) -> bool:
	if team_size(world, slot) >= MAX_TEAM:
		return false
	(((world["slots"] as Array)[slot] as Dictionary)["team"] as Array).append({"species": species, "level": level, "nick": ""})
	var added: Dictionary = (((world["slots"] as Array)[slot] as Dictionary)["team"] as Array).back()
	_apply_traits(added, traits)
	for key in ["hp", "status"]:
		if traits.has(key):
			added[key] = traits[key]
	_mark_caught(added, level, traits)
	ensure_traits(world)
	return true


## Los atrapados (traen "met") quedan marcados para preguntar el apodo.
static func _mark_caught(m: Dictionary, level: int, traits: Dictionary) -> void:
	if str(traits.get("met", "")) != "":
		m["ml"] = level
		m["ask_nick"] = true


## Lo que trae consigo un Pokemon recien obtenido.
static func _apply_traits(mon: Dictionary, traits: Dictionary) -> void:
	for key in ["ab", "sx", "nat", "ml", "sh", "lux"]:
		if traits.has(key):
			mon[key] = int(traits[key])
	for key in ["item", "met"]:
		if traits.has(key):
			mon[key] = str(traits[key])
	if traits.has("iv"):
		mon["iv"] = (traits["iv"] as Array).duplicate()


## Los ataques quedan guardados: desde ahi solo cambian al aprender.
static func ensure_moves(m: Dictionary) -> void:
	if m.has("moves"):
		return
	var moves: Array = BattleData.moves_at_level(str(m["species"]), int(m["level"])).duplicate()
	if moves.size() < 4 and not moves.any(BattleData.is_damaging):
		moves.append("tackle")
	m["moves"] = moves


static func _learn_at(m: Dictionary, level: int, name: String, out: Array) -> void:
	for entry in BattleData.SPECIES[str(m["species"])]["learnset"]:
		var id := str(entry[1])
		if int(entry[0]) != level or not BattleData.MOVES.has(id) or not bool(BattleData.MOVES[id]["implemented"]):
			continue
		var moves: Array = m["moves"]
		if moves.has(id) or (m.get("learn", []) as Array).has(id):
			continue
		var shown := str(BattleData.MOVES[id]["name"])
		if moves.size() < 4:
			moves.append(id)
			out.append("¡%s aprendió %s!" % [name, shown])
		else:
			if not m.has("learn"):
				m["learn"] = []
			(m["learn"] as Array).append(id)
			out.append("%s quiere aprender %s." % [name, shown])


## Responde a un ataque pendiente: `forget` = posicion del que se olvida, o -1 para no aprenderlo.
static func learn_move(world: Dictionary, slot: int, index: int, move: String, forget: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	if index < 0 or index >= team.size():
		return false
	var m: Dictionary = team[index]
	var pending: Array = m.get("learn", [])
	if not pending.has(move) or forget < -1 or forget >= (m.get("moves", []) as Array).size():
		return false
	if forget >= 0:
		(m.get("pp", {}) as Dictionary).erase(m["moves"][forget])
		(m.get("ppup", {}) as Dictionary).erase(m["moves"][forget])
		m["moves"][forget] = move
	pending.erase(move)
	if pending.is_empty():
		m.erase("learn")
	return true


# ---------------------------------------------------------------- PC

static func boxes(world: Dictionary, slot: int) -> Array:
	var s := slot_data(world, slot)
	if not s.has("boxes"):
		var fresh: Array = []
		for k in BOXES:
			fresh.append([])
		s["boxes"] = fresh
	return s["boxes"]


static func has_room(world: Dictionary, slot: int) -> bool:
	return team_size(world, slot) < MAX_TEAM or boxes(world, slot).any(func(b): return (b as Array).size() < BOX_SIZE)


## Un Pokemon atrapado va al equipo o, si esta lleno, a la primera caja con sitio.
## Devuelve 0 (equipo), el numero de caja (1..) o -1 si no cabe.
static func add_caught(world: Dictionary, slot: int, species: String, level: int, traits: Dictionary = {}) -> int:
	if add_to_team(world, slot, species, level, traits):
		return 0
	var all := boxes(world, slot)
	for k in BOXES:
		if (all[k] as Array).size() < BOX_SIZE:
			var mon := {"species": species, "level": level, "nick": ""}
			_apply_traits(mon, traits)
			_mark_caught(mon, level, traits)
			(all[k] as Array).append(mon)
			ensure_traits(world)
			return k + 1
	return -1


## Decision tras atrapar: el Pokemon marcado con `cid` va al PC o al equipo.
## Con el equipo lleno, `out` es el que se va al PC en su lugar.
static func place_caught(world: Dictionary, slot: int, cid: String, to_pc: bool, out: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	var all := boxes(world, slot)
	for i in team.size():
		if str((team[i] as Dictionary).get("cid", "")) == cid:
			if not to_pc:
				return true
			for k in BOXES:
				if (all[k] as Array).size() < BOX_SIZE:
					return deposit(world, slot, i, k)
			return false
	for k in BOXES:
		var box: Array = all[k]
		for i in box.size():
			if str((box[i] as Dictionary).get("cid", "")) != cid:
				continue
			if to_pc:
				return true
			if team.size() < MAX_TEAM:
				return withdraw(world, slot, k, i)
			if out < 0 or out >= team.size():
				return false
			var old: Dictionary = team[out]
			for key in ["hp", "status", "pp"]:
				old.erase(key)
			team[out] = box[i]
			box[i] = old
			return true
	return false


## Del equipo a una caja (queda curado). Nunca deja al jugador sin un Pokemon en pie.
static func deposit(world: Dictionary, slot: int, index: int, box: int) -> bool:
	var team: Array = slot_data(world, slot)["team"]
	if index < 0 or index >= team.size() or box < 0 or box >= BOXES or (boxes(world, slot)[box] as Array).size() >= BOX_SIZE:
		return false
	var rest := team.duplicate()
	rest.remove_at(index)
	if not rest.any(func(m): return int((m as Dictionary).get("hp", 1)) > 0):
		return false
	var mon: Dictionary = team[index]
	for key in ["hp", "status", "pp"]:
		mon.erase(key)
	team.remove_at(index)
	(boxes(world, slot)[box] as Array).append(mon)
	return true


static func withdraw(world: Dictionary, slot: int, box: int, index: int) -> bool:
	if box < 0 or box >= BOXES or team_size(world, slot) >= MAX_TEAM:
		return false
	var from: Array = boxes(world, slot)[box]
	if index < 0 or index >= from.size():
		return false
	(slot_data(world, slot)["team"] as Array).append(from[index])
	from.remove_at(index)
	return true


## Lista donde esta un Pokemon: el equipo o una caja.
static func mon_list(world: Dictionary, slot: int, where: String, box: int) -> Array:
	if where == "team":
		return slot_data(world, slot)["team"]
	if where == "box" and box >= 0 and box < BOXES:
		return boxes(world, slot)[box]
	return []


static func swap_order(list: Array, a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= list.size() or b >= list.size():
		return false
	var t: Variant = list[a]
	list[a] = list[b]
	list[b] = t
	return true


static func swap_moves(world: Dictionary, slot: int, where: String, box: int, index: int, a: int, b: int) -> bool:
	var list := mon_list(world, slot, where, box)
	if index < 0 or index >= list.size():
		return false
	ensure_moves(list[index])
	return swap_order(list[index]["moves"], a, b)


static func set_nick(world: Dictionary, slot: int, where: String, box: int, index: int, text: String) -> bool:
	var list := mon_list(world, slot, where, box)
	if index < 0 or index >= list.size() or not bool((list[index] as Dictionary).get("ask_nick", false)):
		return false
	list[index]["nick"] = clean_name(text, "").left(12)
	(list[index] as Dictionary).erase("ask_nick")
	return true


## Libera un Pokemon (su objeto vuelve a la mochila). Nunca deja al jugador sin un Pokemon en pie.
static func release(world: Dictionary, slot: int, where: String, box: int, index: int, species: String) -> bool:
	var list := mon_list(world, slot, where, box)
	if index < 0 or index >= list.size() or str((list[index] as Dictionary)["species"]) != species:
		return false
	if where == "team":
		var rest := list.duplicate()
		rest.remove_at(index)
		if not rest.any(func(m): return int((m as Dictionary).get("hp", 1)) > 0):
			return false
	var held := str((list[index] as Dictionary).get("item", ""))
	if held != "":
		add_item(world, slot, held, 1)
	list.remove_at(index)
	return true


## Pone al frente (el que combate) el Pokemon de la posicion `index`.
static func set_lead(world: Dictionary, slot: int, index: int) -> bool:
	var team: Array = ((world["slots"] as Array)[slot] as Dictionary)["team"]
	if index <= 0 or index >= team.size():
		return false
	var m: Variant = team[index]
	team.remove_at(index)
	team.push_front(m)
	return true


## Experiencia al Pokemon (cada especie con su curva). Devuelve los mensajes a mostrar.
## `in_battle`: sube de nivel pero deja la evolucion y la amistad del combate para el final (ver `after_battle_growth`).
static func grant_xp(world: Dictionary, slot: int, amount: int, index: int = 0, night: bool = false, in_battle: bool = false) -> Array:
	var team: Array = ((world["slots"] as Array)[slot] as Dictionary)["team"]
	var out: Array = []
	if index < 0 or index >= team.size() or amount <= 0:
		return out
	var m: Dictionary = team[index]
	var level := int(m["level"])
	if level >= 100:
		return out
	var xp := MonStats.xp_of(m) + amount
	var sp := str(m["species"])
	var old_stats := MonStats.stats_of(m)
	var name := BattleData.species_name(str(m["species"]))
	out.append("%s gana %d puntos de experiencia." % [name, amount])
	ensure_moves(m)
	if not in_battle:
		add_friendship(m, 3)      # cada combate ganado
	var before := level
	while level < 100 and xp >= MonStats.xp_for(sp, level + 1):
		level += 1
		out.append("¡%s sube al nivel %d!" % [name, level])
		_learn_at(m, level, name, out)
		add_friendship(m, 10)
	m["level"] = level
	if level > before:
		var now := MonStats.stats_of(m)
		if m.has("hp") and int(m["hp"]) > 0:
			m["hp"] = int(m["hp"]) + maxi(0, int(now["hp"]) - int(old_stats["hp"]))
		var ups: PackedStringArray = []
		for k in 6:
			var diff := int(now[MonStats.KEYS[k]]) - int(old_stats[MonStats.KEYS[k]])
			if diff > 0:
				ups.append("%s +%d" % [MonStats.NAMES[k], diff])
		out.append("%s: %s" % [name, ", ".join(ups)])
	m["xp"] = clampi(xp, MonStats.xp_for(sp, level), MonStats.xp_for(sp, level + 1) - 1)
	m["xv"] = 2
	if not in_battle:
		_evolve(m, name, level > before, night, out)
	return out


## Lo que quedo pendiente al terminar un combate: amistad (si se gano) y evolucion.
static func after_battle_growth(world: Dictionary, slot: int, index: int, leveled: bool, won: bool, night: bool) -> Array:
	var team: Array = ((world["slots"] as Array)[slot] as Dictionary)["team"]
	var out: Array = []
	if index < 0 or index >= team.size():
		return out
	var m: Dictionary = team[index]
	if won:
		add_friendship(m, 3)
	_evolve(m, BattleData.species_name(str(m["species"])), leveled, night, out)
	return out


static func _evolve(m: Dictionary, name: String, leveled: bool, night: bool, out: Array) -> void:
	var level := int(m["level"])
	var evolved := BattleData.level_evolution(str(m["species"]), level)
	if evolved == "" and leveled:
		evolved = BattleData.friend_evolution(str(m["species"]), friendship(m), night)
	if str(m.get("item", "")) == "everstone" or evolved == "":
		return
	if ask_evolution:
		m["evo"] = evolved
		return
	_apply_evolution(m, name, evolved, out)


## Acepta o cancela la evolucion pendiente del Pokemon `index`. Devuelve los mensajes.
static func finish_evolution(world: Dictionary, slot: int, index: int, accept: bool) -> Array:
	var team: Array = slot_data(world, slot)["team"]
	var out: Array = []
	if index < 0 or index >= team.size() or str((team[index] as Dictionary).get("evo", "")) == "":
		return out
	var m: Dictionary = team[index]
	var to := str(m["evo"])
	m.erase("evo")
	if accept:
		_apply_evolution(m, BattleData.species_name(str(m["species"])), to, out)
		add_to_list(world, slot, "seen", to)
		add_to_list(world, slot, "caught", to)
	return out


static func _apply_evolution(m: Dictionary, name: String, evolved: String, out: Array) -> void:
	var level := int(m["level"])
	var old_max := max_hp(m)
	ensure_moves(m)
	m["species"] = evolved
	out.append("¡%s evolucionó a %s!" % [name, BattleData.species_name(evolved)])
	_learn_at(m, level, BattleData.species_name(evolved), out)
	if m.has("hp") and int(m["hp"]) > 0:
		m["hp"] = int(m["hp"]) + maxi(0, max_hp(m) - old_max)


# ---------------------------------------------------------------- intercambio entre jugadores

## El cambio no puede dejar a nadie con todo el equipo debilitado.
static func can_swap(world: Dictionary, a: int, ia: int, b: int, ib: int) -> bool:
	if ia < 0 or ia >= team_size(world, a) or ib < 0 or ib >= team_size(world, b):
		return false
	for side in [[a, ia, b, ib], [b, ib, a, ia]]:
		var team: Array = (slot_data(world, side[0])["team"] as Array).duplicate()
		team[side[1]] = (slot_data(world, side[2])["team"] as Array)[side[3]]
		if team.all(func(m): return int((m as Dictionary).get("hp", 1)) <= 0):
			return false
	return true


## Cambia un Pokemon por otro (con objeto, ataques, PS y experiencia) y evoluciona al que corresponda.
## Devuelve [mensajes para `a`, mensajes para `b`], o [] si no se puede.
static func swap_mons(world: Dictionary, a: int, ia: int, b: int, ib: int) -> Array:
	if not can_swap(world, a, ia, b, ib):
		return []
	var ta: Array = slot_data(world, a)["team"]
	var tb: Array = slot_data(world, b)["team"]
	var ma: Dictionary = ta[ia]
	var mb: Dictionary = tb[ib]
	ta[ia] = mb
	tb[ib] = ma
	return [_receive(world, a, mb), _receive(world, b, ma)]


static func _receive(world: Dictionary, slot: int, m: Dictionary) -> Array:
	var species := str(m["species"])
	var name := BattleData.species_name(species)
	var out: Array = ["¡Recibiste a %s!" % name]
	add_to_list(world, slot, "seen", species)
	add_to_list(world, slot, "caught", species)
	m.erase("fr")      # la amistad vuelve a empezar con el nuevo entrenador
	var evolved := BattleData.trade_evolution(species, str(m.get("item", "")))
	if evolved == "":
		return out
	var old_max := max_hp(m)
	ensure_moves(m)
	if ask_evolution:
		m["evofx"] = species
	m["species"] = evolved
	if BattleData.TRADE_ITEMS.has(species):
		m.erase("item")
	if m.has("hp") and int(m["hp"]) > 0:
		m["hp"] = int(m["hp"]) + maxi(0, max_hp(m) - old_max)
	out.append("¡%s evolucionó a %s!" % [name, BattleData.species_name(evolved)])
	_learn_at(m, int(m["level"]), BattleData.species_name(evolved), out)
	add_to_list(world, slot, "seen", evolved)
	add_to_list(world, slot, "caught", evolved)
	return out


static func friendship(m: Dictionary) -> int:
	return int(m.get("fr", BattleData.FRIEND_START))


static func add_friendship(m: Dictionary, n: int) -> void:
	if n > 0 and str(m.get("item", "")) == "soothe_bell":
		n = int(ceil(n * 1.5))
	if n > 0 and int(m.get("lux", 0)) == 1:
		n *= 2
	m["fr"] = clampi(friendship(m) + n, 0, 255)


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
		s["team"] = [{"species": str(picks[slot]), "level": StoryData.STARTER_LEVEL, "nick": "",
			"met": "ruta_201", "ml": StoryData.STARTER_LEVEL}]
		add_to_list(world, slot, "seen", str(picks[slot]))
		add_to_list(world, slot, "caught", str(picks[slot]))
	return true


static func record_battle(world: Dictionary, won: bool, who: Array = [0, 1]) -> void:
	var st: Dictionary = world["stats"]
	st["battles"] = int(st["battles"]) + 1
	st[("wins" if won else "losses")] = int(st["wins" if won else "losses"]) + 1
	for slot in who:
		var sd: Dictionary = (world["slots"] as Array)[slot]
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
