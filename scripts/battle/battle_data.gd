class_name BattleData
extends RefCounted
## Datos de combate ORIGINALES de relleno para el prototipo H1.
## Criaturas, tipos y movimientos con nombres propios. El motor (battle_engine.gd) no depende
## de estos datos concretos: en fases posteriores se sustituiran por el contenido definitivo.

const TYPE_NAMES := {
	"llama": "Llama",
	"marea": "Marea",
	"brote": "Brote",
	"comun": "Comun",
}

const TYPE_COLORS := {
	"llama": Color(0.90, 0.38, 0.20),
	"marea": Color(0.25, 0.50, 0.90),
	"brote": Color(0.30, 0.72, 0.35),
	"comun": Color(0.70, 0.68, 0.62),
}

# CHART[tipo_atacante][tipo_defensor] = multiplicador. Lo que no aparece vale 1.0.
const CHART := {
	"llama": {"brote": 2.0, "marea": 0.5, "llama": 0.5},
	"marea": {"llama": 2.0, "brote": 0.5, "marea": 0.5},
	"brote": {"marea": 2.0, "llama": 0.5, "brote": 0.5},
	"comun": {},
}

# target: "foe" = un rival a elegir | "all_foes" = todos los rivales | "all_others" = todos menos el usuario (incluye al aliado)
const MOVES := {
	"zarpazo": {"name": "Zarpazo", "type": "comun", "power": 40, "acc": 100, "prio": 0, "target": "foe"},
	"rapido": {"name": "Embestida veloz", "type": "comun", "power": 30, "acc": 100, "prio": 1, "target": "foe"},
	"gran_golpe": {"name": "Gran golpe", "type": "comun", "power": 70, "acc": 85, "prio": 0, "target": "foe"},
	"temblor": {"name": "Temblor", "type": "comun", "power": 40, "acc": 100, "prio": 0, "target": "all_others"},
	"ascua": {"name": "Ascua", "type": "llama", "power": 45, "acc": 100, "prio": 0, "target": "foe"},
	"chorro": {"name": "Chorro", "type": "marea", "power": 45, "acc": 100, "prio": 0, "target": "foe"},
	"oleada": {"name": "Oleada", "type": "marea", "power": 35, "acc": 100, "prio": 0, "target": "all_foes"},
	"latigazo": {"name": "Latigazo", "type": "brote", "power": 45, "acc": 100, "prio": 0, "target": "foe"},
}

# Estadisticas base (hp, atk, def, spe). Sin separacion fisico/especial en H1.
const SPECIES := {
	"brasin": {"name": "Brasin", "type": "llama", "hp": 44, "atk": 52, "def": 43, "spe": 65,
		"moves": ["ascua", "zarpazo", "rapido", "temblor"]},
	"gotan": {"name": "Gotan", "type": "marea", "hp": 50, "atk": 48, "def": 55, "spe": 43,
		"moves": ["chorro", "oleada", "zarpazo", "gran_golpe"]},
	"folin": {"name": "Folin", "type": "brote", "hp": 48, "atk": 49, "def": 52, "spe": 52,
		"moves": ["latigazo", "zarpazo", "rapido", "gran_golpe"]},
	"roncho": {"name": "Roncho", "type": "comun", "hp": 62, "atk": 58, "def": 50, "spe": 35,
		"moves": ["zarpazo", "gran_golpe", "temblor", "rapido"]},
}


static func effectiveness(atk_type: String, def_type: String) -> float:
	var row: Dictionary = CHART.get(atk_type, {})
	return float(row.get(def_type, 1.0))


static func species_ids() -> Array:
	return SPECIES.keys()
