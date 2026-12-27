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
const TWINS_BATTLE := 5   # Dante y Dalia retan a los jugadores antes de salir del laboratorio
const GO_ARENA := 6       # entregar el maletin a Serbal en Pueblo Arena: Pokedex y Poke Balls
const GO_HOME := 7        # volver a casa: Diario y paquete
const CATCH := 8          # Ruta 202: leccion de captura
const SCHOOL := 9         # Ciudad Jubileo: entregar el paquete a los gemelos
const POKETCH := 10       # reunir tres cupones y recoger el Poketch
const RIVALS := 11        # Ruta 203: revancha de los gemelos
const ROCK := 12          # Puerta Pirita: MO Golpe Roca
const MINE := 13          # buscar a Roco en la mina
const GYM := 14           # gimnasio
const BADGE := 15         # escena de la medalla
const GALAXY := 16        # Ciudad Jubileo: combate doble contra los reclutas Galaxia
const DONE := 17
const LAST_STEP := 17
## Personas de Ciudad Jubileo que dan un cupon.
const COUPON_NPCS := ["Payaso Pompón", "Jardinera Lis", "Guardia Teo"]
## Zonas donde empiezan las escenas (ambos a la vez): paso -> [mapa, escena, x, y, ancho, alto].
const ZONES := {
	6: ["lab_serbal", "serbal", 6, 4, 4, 2],
	7: ["casa_roja", "casa", 5, 5, 3, 3],
	8: ["ruta_202", "captura", 14, 34, 2, 3],
	9: ["escuela", "paquete", 6, 4, 4, 2],
	10: ["poketch", "poketch", 4, 4, 8, 3],
	11: ["ruta_203", "rivales", 3, 10, 2, 2],
	12: ["puerta_pirita_1", "golpe_roca", 3, 8, 3, 2],
	13: ["mina_pirita_2", "mina", 3, 5, 3, 3],
	16: ["ciudad_jubileo", "galaxia", 23, 6, 2, 2],
}
## Personajes que solo aparecen en un paso: [mapa, nombre, sprite, x, y, mira, paso, texto].
const STORY_NPCS := [
	["ruta_202", "Ayudante Vera", "assistant", 16, 34, "izquierda", 8, "Acérquense y les enseño."],
	["escuela", "Dante", "rival_m", 5, 4, "derecha", 9, "¿Traen algo para nosotros?"],
	["escuela", "Dalia", "rival_f", 10, 4, "izquierda", 9, "¡Qué bueno verlos!"],
	["ruta_203", "Dante", "rival_m", 5, 9, "abajo", 11, "Los estaba esperando."],
	["ruta_203", "Dalia", "rival_f", 5, 12, "arriba", 11, "¡Revancha!"],
	["mina_pirita_2", "Líder Roco", "worker", 6, 6, "izquierda", 13, "Esta veta es preciosa."],
	["ciudad_jubileo", "Recluta Galaxia 1", "man", 22, 4, "abajo", 16, "¡Danos los datos de la Pokédex!"],
	["ciudad_jubileo", "Recluta Galaxia 2", "woman", 25, 4, "abajo", 16, "¡No te hagas el sordo, profesor!"],
	["ciudad_jubileo", "Prof. Serbal", "prof", 22, 6, "derecha", 16, "Estos dos no me dejan pasar."],
	["ciudad_jubileo", "Dalia", "rival_f", 25, 6, "izquierda", 16, "¡Tienen que ayudar al profesor!"],
]
const NEVER := 99         # "hasta" de un personaje que nunca desaparece

const STARTER_LEVEL := 5
const STARLY_LEVEL := 3

## Como arranca cada paso: "auto" = en cuanto estan los dos conectados; "gate" = cuando AMBOS pisan la zona
## del mapa; "none" = no hay escena. La zona sale de los objetos "zone" del mapa (evento y paso).
const TRIGGERS := {
	0: {"kind": "auto", "scene": "intro"},
	1: {"kind": "gate", "scene": "lab"},
	2: {"kind": "gate", "scene": "lago"},
	3: {"kind": "auto", "scene": "lago_combate"},
	4: {"kind": "auto", "scene": "lago_fin"},
	5: {"kind": "auto", "scene": "gemelos"},
	6: {"kind": "gate", "scene": "serbal"},
	7: {"kind": "gate", "scene": "casa"},
	8: {"kind": "gate", "scene": "captura"},
	9: {"kind": "gate", "scene": "paquete"},
	10: {"kind": "gate", "scene": "poketch"},
	11: {"kind": "gate", "scene": "rivales"},
	12: {"kind": "gate", "scene": "golpe_roca"},
	13: {"kind": "gate", "scene": "mina"},
	14: {"kind": "none", "scene": ""},
	15: {"kind": "auto", "scene": "medalla"},
	16: {"kind": "gate", "scene": "galaxia"},
	17: {"kind": "none", "scene": ""},
}

## Texto de "Objetivo" que ven los jugadores en pantalla.
const OBJECTIVES := {
	0: "Esperando a tu compañero para empezar la aventura…",
	1: "Ve al laboratorio del Prof. Almendra. Deben entrar los dos juntos.",
	2: "Ve al Lago Veraz: sal del pueblo por el norte y toma el desvío al oeste.",
	3: "",
	4: "",
	5: "",
	6: "Lleva el maletín al laboratorio de Serbal en Pueblo Arena (este de la Ruta 201).",
	7: "Vuelvan a casa, en Pueblo Brisa, para avisar de su viaje.",
	8: "Vayan a la Ruta 202, al norte de Pueblo Arena.",
	9: "Entreguen el paquete a los gemelos en la Escuela de Ciudad Jubileo.",
	10: "Pidan 3 cupones en Jubileo (payaso, jardinera y guardia) y vayan a Pokétch.",
	11: "Sigan hacia el este por la Ruta 203.",
	12: "Crucen Puerta Pirita.",
	13: "Busquen al líder Roco en el sótano de la Mina Pirita.",
	14: "Desafíen al líder en el Gimnasio de Ciudad Pirita.",
	15: "",
	16: "Vayan juntos al norte de Ciudad Jubileo.",
	17: "¡Ahuyentaron al Equipo Galaxia! Fin del capítulo.",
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
