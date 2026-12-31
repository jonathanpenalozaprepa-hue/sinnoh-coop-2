extends RefCounted
## Efectos de las habilidades fuera de combate. "leads" = primer Pokemon de cada jugador presente.

const DESC := {
	"intimidate": "Con él al frente, salen la mitad de salvajes de menor nivel.",
	"keen_eye": "Con él al frente, salen la mitad de salvajes de menor nivel.",
	"stench": "Al frente, salen la mitad de salvajes.",
	"quick_feet": "Al frente, salen la mitad de salvajes.",
	"infiltrator": "Al frente, salen la mitad de salvajes.",
	"no_guard": "Al frente, salen el doble de salvajes.",
	"synchronize": "Al frente, los salvajes suelen salir con su naturaleza.",
	"cute_charm": "Al frente, los salvajes suelen ser del sexo opuesto.",
	"pressure": "Al frente, los salvajes suelen salir con más nivel.",
	"hustle": "Al frente, los salvajes suelen salir con más nivel.",
	"vital_spirit": "Al frente, los salvajes suelen salir con más nivel.",
	"magnet_pull": "Al frente, atrae Pokémon de tipo Acero.",
	"flash_fire": "Al frente, atrae Pokémon de tipo Fuego.",
	"lightning_rod": "Al frente, atrae Pokémon de tipo Eléctrico.",
	"storm_drain": "Al frente, atrae Pokémon de tipo Agua.",
	"compound_eyes": "Al frente, los salvajes llevan objetos más a menudo.",
	"suction_cups": "Al frente, los peces pican más.",
	"sticky_hold": "Al frente, los peces pican más.",
	"pickup": "Tras ganar un combate puede encontrar objetos, mejores a más nivel.",
	"honey_gather": "Tras ganar un combate puede encontrar Miel.",
	"natural_cure": "Cura sus problemas de estado al acabar el combate.",
	"flame_body": "En el equipo, los huevos eclosionan antes.",
}
const ATTRACT := {"magnet_pull": "steel", "flash_fire": "fire", "lightning_rod": "electric", "storm_drain": "water"}
const PICKUP := [
	["potion", "antidote", "oran_berry", "repel"],
	["super_potion", "great_ball", "repel", "escape_rope", "paralyze_heal"],
	["super_repel", "revive", "ultra_ball", "heart_scale", "sitrus_berry"],
	["revive", "ultra_ball", "pp_up", "max_revive"],
]


static func ability(mon: Dictionary) -> String:
	return BattleData.ability_of(str(mon["species"]), int(mon.get("ab", 0)))


static func _any(leads: Array, ids: Array) -> bool:
	return leads.any(func(m): return ids.has(ability(m)))


static func rate_mult(leads: Array) -> float:
	var out := 1.0
	if _any(leads, ["stench", "quick_feet", "infiltrator"]):
		out *= 0.5
	if _any(leads, ["no_guard"]):
		out *= 2.0
	return out


## Intimidacion / Vista Lince: true si el encuentro se evita.
static func scared(leads: Array, enemies: Array, rng: RandomNumberGenerator) -> bool:
	for m in leads:
		if ["intimidate", "keen_eye"].has(ability(m)) and enemies.all(func(e): return int(e["level"]) < int(m["level"])):
			return rng.randf() < 0.5
	return false


## Modifica un salvaje recien elegido de `table`.
static func shape(e: Dictionary, table: Array, leads: Array, rng: RandomNumberGenerator) -> Dictionary:
	var out := e
	for m in leads:
		var ab := ability(m)
		if ATTRACT.has(ab) and rng.randf() < 0.5:
			var only := table.filter(func(t): return (BattleData.SPECIES[str(t["species"])]["types"] as Array).has(ATTRACT[ab]))
			var found := MapDef.pick_from(only, rng.randf(), rng.randf())
			if not found.is_empty():
				out = found
	for m in leads:
		var ab := ability(m)
		if ["pressure", "hustle", "vital_spirit"].has(ab) and rng.randf() < 0.5:
			for t in table:
				if str(t["species"]) == str(out["species"]):
					out["level"] = maxi(int(out["level"]), int(t["max"]))
		if ab == "cute_charm":
			var mine := BattleData.sex_of(str(m["species"]), int(m.get("sx", 0)))
			if mine != "" and rng.randf() < 2.0 / 3.0:
				for n in 40:
					var roll := rng.randi_range(0, 99)
					var sex := BattleData.sex_of(str(out["species"]), roll)
					if sex != "" and sex != mine:
						out["sx"] = roll
						break
	return out


static func more_items(leads: Array) -> bool:
	return _any(leads, ["compound_eyes"])


static func fish_fail(leads: Array) -> float:
	return 0.1 if _any(leads, ["suction_cups", "sticky_hold"]) else 0.25


## Objeto que encuentra un Pokemon tras ganar, o "".
static func found_item(mon: Dictionary, rng: RandomNumberGenerator) -> String:
	var level := int(mon["level"])
	match ability(mon):
		"pickup":
			if rng.randf() < minf(0.08 + level * 0.002, 0.25):
				var tier := clampi((level - 1) / 15, 0, PICKUP.size() - 1)
				if rng.randf() < 0.05:
					tier = mini(tier + 1, PICKUP.size() - 1)
				return PICKUP[tier][rng.randi_range(0, PICKUP[tier].size() - 1)]
		"honey_gather":
			if rng.randf() < minf(0.05 * ceilf(level / 10.0), 0.5):
				return "honey"
	return ""
