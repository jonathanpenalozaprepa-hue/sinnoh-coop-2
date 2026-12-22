class_name DexData
extends RefCounted
## GENERADO por tools/gen_dex.py a partir de los CSV de PokeAPI (Pokemon Platino, ataques por nivel hasta Nv. 10).
## NO editar a mano: se sobrescribe. Para anadir especies, editar SPECIES en tools/gen_dex.py.

const MAX_LEVEL := 10
const TYPES := ["normal", "fighting", "flying", "poison", "ground", "rock", "bug", "ghost", "steel", "fire", "water", "grass", "electric", "psychic", "ice", "dragon", "dark", "fairy"]

const TYPE_NAMES := {
	"normal": "Normal",
	"fighting": "Lucha",
	"flying": "Volador",
	"poison": "Veneno",
	"ground": "Tierra",
	"rock": "Roca",
	"bug": "Bicho",
	"ghost": "Fantasma",
	"steel": "Acero",
	"fire": "Fuego",
	"water": "Agua",
	"grass": "Planta",
	"electric": "Eléctrico",
	"psychic": "Psíquico",
	"ice": "Hielo",
	"dragon": "Dragón",
	"dark": "Siniestro",
	"fairy": "Hada",
}

## Multiplicadores de dano atacante -> defensor. Lo que no aparece vale 1.0.
const TYPE_CHART := {
	"normal": {"rock": 0.5, "ghost": 0.0, "steel": 0.5},
	"fighting": {"normal": 2.0, "flying": 0.5, "poison": 0.5, "rock": 2.0, "bug": 0.5, "ghost": 0.0, "steel": 2.0, "psychic": 0.5, "ice": 2.0, "dark": 2.0, "fairy": 0.5},
	"flying": {"fighting": 2.0, "rock": 0.5, "bug": 2.0, "steel": 0.5, "grass": 2.0, "electric": 0.5},
	"poison": {"poison": 0.5, "ground": 0.5, "rock": 0.5, "ghost": 0.5, "steel": 0.0, "grass": 2.0, "fairy": 2.0},
	"ground": {"flying": 0.0, "poison": 2.0, "rock": 2.0, "bug": 0.5, "steel": 2.0, "fire": 2.0, "grass": 0.5, "electric": 2.0},
	"rock": {"fighting": 0.5, "flying": 2.0, "ground": 0.5, "bug": 2.0, "steel": 0.5, "fire": 2.0, "ice": 2.0},
	"bug": {"fighting": 0.5, "flying": 0.5, "poison": 0.5, "ghost": 0.5, "steel": 0.5, "fire": 0.5, "grass": 2.0, "psychic": 2.0, "dark": 2.0, "fairy": 0.5},
	"ghost": {"normal": 0.0, "ghost": 2.0, "psychic": 2.0, "dark": 0.5},
	"steel": {"rock": 2.0, "steel": 0.5, "fire": 0.5, "water": 0.5, "electric": 0.5, "ice": 2.0, "fairy": 2.0},
	"fire": {"rock": 0.5, "bug": 2.0, "steel": 2.0, "fire": 0.5, "water": 0.5, "grass": 2.0, "ice": 2.0, "dragon": 0.5},
	"water": {"ground": 2.0, "rock": 2.0, "fire": 2.0, "water": 0.5, "grass": 0.5, "dragon": 0.5},
	"grass": {"flying": 0.5, "poison": 0.5, "ground": 2.0, "rock": 2.0, "bug": 0.5, "steel": 0.5, "fire": 0.5, "water": 2.0, "grass": 0.5, "dragon": 0.5},
	"electric": {"flying": 2.0, "ground": 0.0, "water": 2.0, "grass": 0.5, "electric": 0.5, "dragon": 0.5},
	"psychic": {"fighting": 2.0, "poison": 2.0, "steel": 0.5, "psychic": 0.5, "dark": 0.0},
	"ice": {"flying": 2.0, "ground": 2.0, "steel": 0.5, "fire": 0.5, "water": 0.5, "grass": 2.0, "ice": 0.5, "dragon": 2.0},
	"dragon": {"steel": 0.5, "dragon": 2.0, "fairy": 0.0},
	"dark": {"fighting": 0.5, "ghost": 2.0, "psychic": 2.0, "dark": 0.5, "fairy": 0.5},
	"fairy": {"fighting": 2.0, "poison": 0.5, "steel": 0.5, "fire": 0.5, "dragon": 2.0, "dark": 2.0},
}

## category: physical | special | status. acc 0 = no falla. target: foe | all_foes | all_others | self.
## stat: [[estadistica, cambio], ...] (se aplica al objetivo, o al usuario si target = self).
## implemented = false: el motor de combate todavia no soporta su efecto; no se ofrece en combate.
const MOVES := {
	"tackle": {"name": "Placaje", "type": "normal", "category": "physical", "power": 40, "acc": 100, "prio": 0, "target": "foe", "pp": 35, "stat": [], "implemented": true, "note": ""},
	"growl": {"name": "Gruñido", "type": "normal", "category": "status", "power": 0, "acc": 100, "prio": 0, "target": "all_foes", "pp": 40, "stat": [["atk", -1]], "implemented": true, "note": ""},
	"leech_seed": {"name": "Drenadoras", "type": "grass", "category": "status", "power": 0, "acc": 90, "prio": 0, "target": "foe", "pp": 10, "stat": [], "implemented": false, "note": "efecto de estado pendiente"},
	"vine_whip": {"name": "Látigo Cepa", "type": "grass", "category": "physical", "power": 45, "acc": 100, "prio": 0, "target": "foe", "pp": 25, "stat": [], "implemented": true, "note": ""},
	"scratch": {"name": "Arañazo", "type": "normal", "category": "physical", "power": 40, "acc": 100, "prio": 0, "target": "foe", "pp": 35, "stat": [], "implemented": true, "note": ""},
	"ember": {"name": "Ascuas", "type": "fire", "category": "special", "power": 40, "acc": 100, "prio": 0, "target": "foe", "pp": 25, "stat": [], "implemented": false, "note": "efecto secundario pendiente"},
	"smokescreen": {"name": "Pantalla de Humo", "type": "normal", "category": "status", "power": 0, "acc": 100, "prio": 0, "target": "foe", "pp": 20, "stat": [], "implemented": false, "note": "efecto de estado pendiente"},
	"tail_whip": {"name": "Agitacola", "type": "normal", "category": "status", "power": 0, "acc": 100, "prio": 0, "target": "all_foes", "pp": 30, "stat": [["def", -1]], "implemented": true, "note": ""},
	"bubble": {"name": "Burbuja", "type": "water", "category": "special", "power": 40, "acc": 100, "prio": 0, "target": "all_foes", "pp": 30, "stat": [["spe", -1]], "implemented": false, "note": "efecto secundario pendiente"},
	"withdraw": {"name": "Refugio", "type": "water", "category": "status", "power": 0, "acc": 0, "prio": 0, "target": "self", "pp": 40, "stat": [["def", 1]], "implemented": true, "note": ""},
	"razor_leaf": {"name": "Hoja Afilada", "type": "grass", "category": "physical", "power": 55, "acc": 95, "prio": 0, "target": "all_foes", "pp": 25, "stat": [], "implemented": false, "note": "efecto secundario pendiente"},
	"poison_powder": {"name": "Polvo Veneno", "type": "poison", "category": "status", "power": 0, "acc": 75, "prio": 0, "target": "foe", "pp": 35, "stat": [], "implemented": false, "note": "efecto de estado pendiente"},
	"leer": {"name": "Malicioso", "type": "normal", "category": "status", "power": 0, "acc": 100, "prio": 0, "target": "all_foes", "pp": 30, "stat": [["def", -1]], "implemented": true, "note": ""},
	"water_gun": {"name": "Pistola Agua", "type": "water", "category": "special", "power": 40, "acc": 100, "prio": 0, "target": "foe", "pp": 25, "stat": [], "implemented": true, "note": ""},
	"rage": {"name": "Furia", "type": "normal", "category": "physical", "power": 20, "acc": 100, "prio": 0, "target": "foe", "pp": 20, "stat": [], "implemented": false, "note": "efecto secundario pendiente"},
	"pound": {"name": "Destructor", "type": "normal", "category": "physical", "power": 40, "acc": 100, "prio": 0, "target": "foe", "pp": 35, "stat": [], "implemented": true, "note": ""},
	"absorb": {"name": "Absorber", "type": "grass", "category": "special", "power": 20, "acc": 100, "prio": 0, "target": "foe", "pp": 25, "stat": [], "implemented": false, "note": "efecto secundario pendiente"},
	"focus_energy": {"name": "Foco Energía", "type": "normal", "category": "status", "power": 0, "acc": 0, "prio": 0, "target": "self", "pp": 30, "stat": [], "implemented": false, "note": "efecto de estado pendiente"},
	"mud_slap": {"name": "Bofetón Lodo", "type": "ground", "category": "special", "power": 20, "acc": 100, "prio": 0, "target": "foe", "pp": 10, "stat": [], "implemented": false, "note": "efecto secundario pendiente"},
	"taunt": {"name": "Mofa", "type": "dark", "category": "status", "power": 0, "acc": 100, "prio": 0, "target": "foe", "pp": 20, "stat": [], "implemented": false, "note": "efecto de estado pendiente"},
	"quick_attack": {"name": "Ataque Rápido", "type": "normal", "category": "physical", "power": 40, "acc": 100, "prio": 1, "target": "foe", "pp": 30, "stat": [], "implemented": true, "note": ""},
	"wing_attack": {"name": "Ataque Ala", "type": "flying", "category": "physical", "power": 60, "acc": 100, "prio": 0, "target": "foe", "pp": 35, "stat": [], "implemented": true, "note": ""},
	"defense_curl": {"name": "Rizo Defensa", "type": "normal", "category": "status", "power": 0, "acc": 0, "prio": 0, "target": "self", "pp": 40, "stat": [["def", 1]], "implemented": true, "note": ""},
}

## base: hp, atk, def, spa, spd, spe. learnset: [[nivel, ataque], ...].
const SPECIES := {
	"bulbasaur": {"dex": 1, "name": "Bulbasaur", "types": ["grass", "poison"], "base": {"hp": 45, "atk": 49, "def": 49, "spa": 65, "spd": 65, "spe": 45}, "learnset": [[1, "tackle"], [3, "growl"], [7, "leech_seed"], [9, "vine_whip"]]},
	"charmander": {"dex": 4, "name": "Charmander", "types": ["fire"], "base": {"hp": 39, "atk": 52, "def": 43, "spa": 60, "spd": 50, "spe": 65}, "learnset": [[1, "scratch"], [1, "growl"], [7, "ember"], [10, "smokescreen"]]},
	"squirtle": {"dex": 7, "name": "Squirtle", "types": ["water"], "base": {"hp": 44, "atk": 48, "def": 65, "spa": 50, "spd": 64, "spe": 43}, "learnset": [[1, "tackle"], [4, "tail_whip"], [7, "bubble"], [10, "withdraw"]]},
	"chikorita": {"dex": 152, "name": "Chikorita", "types": ["grass"], "base": {"hp": 45, "atk": 49, "def": 65, "spa": 49, "spd": 65, "spe": 45}, "learnset": [[1, "tackle"], [1, "growl"], [6, "razor_leaf"], [9, "poison_powder"]]},
	"cyndaquil": {"dex": 155, "name": "Cyndaquil", "types": ["fire"], "base": {"hp": 39, "atk": 52, "def": 43, "spa": 60, "spd": 50, "spe": 65}, "learnset": [[1, "tackle"], [1, "leer"], [4, "smokescreen"], [10, "ember"]]},
	"totodile": {"dex": 158, "name": "Totodile", "types": ["water"], "base": {"hp": 50, "atk": 65, "def": 64, "spa": 44, "spd": 48, "spe": 43}, "learnset": [[1, "scratch"], [1, "leer"], [6, "water_gun"], [8, "rage"]]},
	"treecko": {"dex": 252, "name": "Treecko", "types": ["grass"], "base": {"hp": 40, "atk": 45, "def": 35, "spa": 65, "spd": 55, "spe": 70}, "learnset": [[1, "pound"], [1, "leer"], [6, "absorb"]]},
	"torchic": {"dex": 255, "name": "Torchic", "types": ["fire"], "base": {"hp": 45, "atk": 60, "def": 40, "spa": 70, "spd": 50, "spe": 45}, "learnset": [[1, "scratch"], [1, "growl"], [7, "focus_energy"], [10, "ember"]]},
	"mudkip": {"dex": 258, "name": "Mudkip", "types": ["water"], "base": {"hp": 50, "atk": 70, "def": 50, "spa": 50, "spd": 50, "spe": 40}, "learnset": [[1, "tackle"], [1, "growl"], [6, "mud_slap"], [10, "water_gun"]]},
	"turtwig": {"dex": 387, "name": "Turtwig", "types": ["grass"], "base": {"hp": 55, "atk": 68, "def": 64, "spa": 45, "spd": 55, "spe": 31}, "learnset": [[1, "tackle"], [5, "withdraw"], [9, "absorb"]]},
	"chimchar": {"dex": 390, "name": "Chimchar", "types": ["fire"], "base": {"hp": 44, "atk": 58, "def": 44, "spa": 58, "spd": 44, "spe": 61}, "learnset": [[1, "scratch"], [1, "leer"], [7, "ember"], [9, "taunt"]]},
	"piplup": {"dex": 393, "name": "Piplup", "types": ["water"], "base": {"hp": 53, "atk": 51, "def": 53, "spa": 61, "spd": 56, "spe": 40}, "learnset": [[1, "pound"], [4, "growl"], [8, "bubble"]]},
	"starly": {"dex": 396, "name": "Starly", "types": ["normal", "flying"], "base": {"hp": 40, "atk": 55, "def": 30, "spa": 30, "spd": 30, "spe": 60}, "learnset": [[1, "tackle"], [1, "growl"], [5, "quick_attack"], [9, "wing_attack"]]},
	"bidoof": {"dex": 399, "name": "Bidoof", "types": ["normal"], "base": {"hp": 59, "atk": 45, "def": 40, "spa": 35, "spd": 40, "spe": 31}, "learnset": [[1, "tackle"], [5, "growl"], [9, "defense_curl"]]},
}
