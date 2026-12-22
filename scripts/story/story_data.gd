class_name StoryData
extends RefCounted
## Datos fijos de la historia (capitulo 1): pasos, iniciales, objetivos y tablas.
## Logica pura, sin red ni disco. El guion de las escenas esta en story_scenes.gd.
##
## La historia avanza por PASOS. El paso actual se guarda en el mundo y manda sobre todo:
## que escena toca, que personajes se ven y que puertas estan abiertas.

const INTRO := 0          # cada uno en su casa; al conectarse los dos, los padres los mandan al laboratorio
const GO_LAB := 1         # caminar al laboratorio; la escena empieza cuando AMBOS estan en la entrada
const GO_LAKE := 2        # el profesor y los gemelos esperan en el Lago Veraz
const LAKE_BATTLE := 3    # ya eligieron inicial: combate contra los Starly
const LAKE_AFTER := 4     # fin del combate: volver al laboratorio y recibir el encargo
const GO_ARENA := 5       # ir a Pueblo Arena (aun no existe): fin de este capitulo
const LAST_STEP := 5
const NEVER := 99         # "hasta" de un personaje que nunca desaparece

const STARTER_LEVEL := 5
const STARLY_LEVEL := 2

## Como arranca cada paso: "auto" = en cuanto estan los dos conectados; "gate" = cuando AMBOS pisan la zona
## del mapa; "none" = no hay escena. La zona sale de los objetos "zone" del mapa (evento y paso).
const TRIGGERS := {
	0: {"kind": "auto", "scene": "intro"},
	1: {"kind": "gate", "scene": "lab"},
	2: {"kind": "gate", "scene": "lago"},
	3: {"kind": "auto", "scene": "lago_combate"},
	4: {"kind": "auto", "scene": "lago_fin"},
	5: {"kind": "none", "scene": ""},
}

## Texto de "Objetivo" que ven los jugadores en pantalla.
const OBJECTIVES := {
	0: "Esperando a tu compañero para empezar la aventura…",
	1: "Ve al laboratorio del Prof. Almendra. Deben entrar los dos juntos.",
	2: "Ve al Lago Veraz: sal del pueblo por el norte y toma el desvío al oeste.",
	3: "",
	4: "",
	5: "Lleva el maletín a Pueblo Arena (el camino aún está en obras).",
}

const REGIONS := ["Kanto", "Johto", "Hoenn", "Sinnoh"]
const KINDS := ["grass", "fire", "water"]
const KIND_NAMES := {"grass": "Planta", "fire": "Fuego", "water": "Agua"}
## El tipo que le gana a cada tipo inicial (lo que eligen los gemelos).
const COUNTER := {"grass": "fire", "fire": "water", "water": "grass"}

## Los 12 iniciales: por region (filas de 3: planta, fuego, agua).
const STARTERS := [
	{"id": "bulbasaur", "region": 0, "kind": "grass"},
	{"id": "charmander", "region": 0, "kind": "fire"},
	{"id": "squirtle", "region": 0, "kind": "water"},
	{"id": "chikorita", "region": 1, "kind": "grass"},
	{"id": "cyndaquil", "region": 1, "kind": "fire"},
	{"id": "totodile", "region": 1, "kind": "water"},
	{"id": "treecko", "region": 2, "kind": "grass"},
	{"id": "torchic", "region": 2, "kind": "fire"},
	{"id": "mudkip", "region": 2, "kind": "water"},
	{"id": "turtwig", "region": 3, "kind": "grass"},
	{"id": "chimchar", "region": 3, "kind": "fire"},
	{"id": "piplup", "region": 3, "kind": "water"},
]


static func starter_ids() -> Array:
	var out: Array = []
	for s in STARTERS:
		out.append(str((s as Dictionary)["id"]))
	return out


static func is_starter(id: String) -> bool:
	return starter_ids().has(id)


static func starter_info(id: String) -> Dictionary:
	for s in STARTERS:
		if str((s as Dictionary)["id"]) == id:
			return s
	return {}


static func starter_kind(id: String) -> String:
	return str(starter_info(id).get("kind", ""))


static func starter_region(id: String) -> int:
	return int(starter_info(id).get("region", -1))


## Que inicial toma un gemelo para ganarle al del jugador: el tipo que le gana, de la misma region si esta
## libre y, si no, de la primera region con uno libre. `taken` son los ya elegidos por otros.
## Devuelve "" si no hay ninguno (no deberia pasar: hay 4 de cada tipo y solo 3 elecciones previas).
static func counter_pick(player_pick: String, taken: Array) -> String:
	var want: String = str(COUNTER.get(starter_kind(player_pick), "fire"))
	var region := starter_region(player_pick)
	for s in STARTERS:
		var d: Dictionary = s
		if str(d["kind"]) == want and int(d["region"]) == region and not taken.has(str(d["id"])):
			return str(d["id"])
	for s in STARTERS:
		var d2: Dictionary = s
		if str(d2["kind"]) == want and not taken.has(str(d2["id"])):
			return str(d2["id"])
	return ""


static func objective_for(step: int) -> String:
	return str(OBJECTIVES.get(step, ""))


static func trigger_for(step: int) -> Dictionary:
	return TRIGGERS.get(step, {"kind": "none", "scene": ""})


## Mundo nuevo: la historia empieza en el paso 0.
static func default_state() -> Dictionary:
	return {"step": INTRO, "picks": ["", ""], "twins": {"dante": "", "dalia": ""}}


## Repara el estado de la historia leido del disco (nunca se fia del contenido).
static func sanitize(raw: Variant) -> Dictionary:
	var out := default_state()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = raw
	out["step"] = clampi(int(d.get("step", 0)), 0, LAST_STEP)
	var picks_in: Variant = d.get("picks", null)
	if typeof(picks_in) == TYPE_ARRAY and (picks_in as Array).size() == 2:
		var picks: Array = []
		for p in (picks_in as Array):
			var sp := str(p)
			picks.append(sp if is_starter(sp) or sp == "" else "")
		if str(picks[0]) != "" and str(picks[0]) == str(picks[1]):
			picks[1] = ""
		out["picks"] = picks
	var tw: Variant = d.get("twins", null)
	if typeof(tw) == TYPE_DICTIONARY:
		for k in ["dante", "dalia"]:
			var sp2 := str((tw as Dictionary).get(k, ""))
			(out["twins"] as Dictionary)[k] = sp2 if is_starter(sp2) else ""
	return out
