class_name BattleData
extends RefCounted
## Datos de combate. Los datos reales (especies, ataques, tabla de tipos) salen de DexData, que genera
## tools/gen_dex.py a partir de PokeAPI. Aqui solo hay consultas y los colores de la interfaz.
## El motor (battle_engine.gd) no depende de especies concretas.

const Dex = preload("res://scripts/battle/dex_data.gd")

const TYPE_NAMES := Dex.TYPE_NAMES
const TYPE_CHART := Dex.TYPE_CHART
const MOVES := Dex.MOVES
const SPECIES := Dex.SPECIES

## Valores provisionales hasta que existan las IV/EV/naturalezas del jugador (fase de entrenamiento).
const DEFAULT_IV := 15
const DEFAULT_EV := 0

const CATEGORY_NAMES := {"physical": "Físico", "special": "Especial", "status": "Estado"}
const STAT_NAMES := {"atk": "Ataque", "def": "Defensa", "spa": "Ataque Esp.", "spd": "Defensa Esp.", "spe": "Velocidad", "acc": "Precisión", "eva": "Evasión"}
## Con articulo, para frases: "El Ataque de X bajo."
const STAT_LABELS := {"atk": "El Ataque", "def": "La Defensa", "spa": "El Ataque Esp.", "spd": "La Defensa Esp.", "spe": "La Velocidad", "acc": "La Precisión", "eva": "La Evasión"}
const STAT_SHORT := {"atk": "ATQ", "def": "DEF", "spa": "A.ESP", "spd": "D.ESP", "spe": "VEL", "acc": "PREC", "eva": "EVA"}

# Colores de interfaz por tipo (paleta propia).
const TYPE_COLORS := {
	"normal": Color(0.66, 0.65, 0.58),
	"fighting": Color(0.76, 0.30, 0.24),
	"flying": Color(0.55, 0.62, 0.92),
	"poison": Color(0.63, 0.34, 0.72),
	"ground": Color(0.82, 0.68, 0.38),
	"rock": Color(0.72, 0.64, 0.42),
	"bug": Color(0.62, 0.72, 0.20),
	"ghost": Color(0.42, 0.36, 0.62),
	"steel": Color(0.62, 0.66, 0.74),
	"fire": Color(0.92, 0.42, 0.20),
	"water": Color(0.26, 0.52, 0.92),
	"grass": Color(0.32, 0.72, 0.36),
	"electric": Color(0.96, 0.80, 0.20),
	"psychic": Color(0.96, 0.38, 0.60),
	"ice": Color(0.50, 0.82, 0.86),
	"dragon": Color(0.38, 0.30, 0.88),
	"dark": Color(0.40, 0.32, 0.30),
	"fairy": Color(0.94, 0.58, 0.80),
}


## Multiplicador de un ataque de tipo `atk_type` contra un defensor con uno o dos tipos.
static func effectiveness(atk_type: String, def_types: Array) -> float:
	var row: Dictionary = TYPE_CHART.get(atk_type, {})
	var m := 1.0
	for t in def_types:
		m *= float(row.get(str(t), 1.0))
	return m


static func is_damaging(move_id: String) -> bool:
	return str((MOVES[move_id] as Dictionary)["category"]) != "status"


static func species_ids() -> Array:
	return SPECIES.keys()


static func has_species(id: String) -> bool:
	return SPECIES.has(id)


static func species_name(id: String) -> String:
	if SPECIES.has(id):
		return str((SPECIES[id] as Dictionary)["name"])
	return id


static func species_types(id: String) -> Array:
	if SPECIES.has(id):
		return (SPECIES[id] as Dictionary)["types"]
	return ["normal"]


## Especie a la que evoluciona al alcanzar ese nivel ("" si no toca). Las evoluciones por
## piedra, intercambio o amistad estan en los datos, pero todavia no hay como activarlas.
static func level_evolution(species: String, level: int) -> String:
	if SPECIES.has(species):
		for e in ((SPECIES[species] as Dictionary)["evolves"] as Array):
			var evo: Dictionary = e
			if str(evo["trigger"]) == "level" and level >= int(evo["level"]):
				return str(evo["to"])
	return ""


## Objeto que hay que llevar para evolucionar al intercambiarse (se gasta).
const TRADE_ITEMS := {"onix": "metal_coat"}


## Especie a la que evoluciona al ser intercambiado llevando `item`, o "".
static func trade_evolution(species: String, item: String) -> String:
	if item == "everstone" and species != "kadabra":
		return ""
	if TRADE_ITEMS.has(species) and item != str(TRADE_ITEMS[species]):
		return ""
	if SPECIES.has(species):
		for e in ((SPECIES[species] as Dictionary)["evolves"] as Array):
			if str((e as Dictionary)["trigger"]) == "trade":
				return str((e as Dictionary)["to"])
	return ""


const FRIEND_START := 70
const FRIEND_EVOLVE := 220
## Evoluciones por amistad que en Platino solo ocurren de dia.
const DAY_ONLY := ["budew"]


## Especie a la que evoluciona al subir de nivel con esa amistad, o "".
static func friend_evolution(species: String, friendship: int, night: bool) -> String:
	if friendship < FRIEND_EVOLVE or (night and DAY_ONLY.has(species)) or not SPECIES.has(species):
		return ""
	for e in ((SPECIES[species] as Dictionary)["evolves"] as Array):
		if str((e as Dictionary)["trigger"]) == "friendship":
			return str((e as Dictionary)["to"])
	return ""


static func stone_evolution(species: String, stone: String) -> String:
	if SPECIES.has(species):
		for e in ((SPECIES[species] as Dictionary)["evolves"] as Array):
			if str((e as Dictionary)["trigger"]) == "item" and str((e as Dictionary)["item"]) == stone:
				return str((e as Dictionary)["to"])
	return ""


## Estadisticas de combate (generacion 3 en adelante) con naturaleza neutra.
static func calc_stats(species: String, level: int, iv: int = DEFAULT_IV, ev: int = DEFAULT_EV) -> Dictionary:
	var base: Dictionary = (SPECIES[species] as Dictionary)["base"]
	var out := {}
	for k in ["hp", "atk", "def", "spa", "spd", "spe"]:
		var core: int = int(floor(float(2 * int(base[k]) + iv + (ev >> 2)) * float(level) / 100.0))
		out[k] = core + level + 10 if k == "hp" else core + 5
	return out


## Hasta 4 ataques que sabe una especie a ese nivel: los ultimos aprendidos entre los que el motor soporta.
static func moves_at_level(species: String, level: int) -> Array:
	var known: Array = []
	if SPECIES.has(species):
		for entry in ((SPECIES[species] as Dictionary)["learnset"] as Array):
			var e: Array = entry
			if int(e[0]) > level:
				continue
			var mid := str(e[1])
			if not MOVES.has(mid) or not bool((MOVES[mid] as Dictionary)["implemented"]):
				continue
			if known.has(mid):
				known.erase(mid)
			known.append(mid)
	if known.is_empty():
		known = ["tackle"]
	if known.size() <= 4:
		return known
	var last := known.slice(known.size() - 4)
	if not last.any(is_damaging):
		# Que no se quede solo con ataques de estado si conoce alguno de dano.
		for j in range(known.size() - 5, -1, -1):
			if is_damaging(str(known[j])):
				last[0] = known[j]
				break
	return last


const HIDDEN_SLOT := 2


static func ability_of(species: String, slot: int) -> String:
	if slot == HIDDEN_SLOT and SPECIES.has(species) and str((SPECIES[species] as Dictionary)["hidden"]) != "":
		return str((SPECIES[species] as Dictionary)["hidden"])
	var list: Array = (SPECIES[species] as Dictionary)["abilities"] if SPECIES.has(species) else []
	return "" if list.is_empty() else str(list[absi(slot) % list.size()])


static func ability_name(id: String) -> String:
	return str((DexData.ABILITIES[id] as Dictionary)["name"]) if DexData.ABILITIES.has(id) else ""


## "m", "f" o "" (sin sexo). roll: 0..99.
static func sex_of(species: String, roll: int) -> String:
	var rate := int((SPECIES[species] as Dictionary)["female"]) if SPECIES.has(species) else -1
	if rate < 0:
		return ""
	return "f" if float(roll % 100) < rate * 12.5 else "m"
