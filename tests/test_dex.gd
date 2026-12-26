extends SceneTree
## Pruebas de los datos de Pokemon (scripts/battle/dex_data.gd, generado desde PokeAPI).
## Ejecutar:  godot --headless --path . -s tests/test_dex.gd

const Dex = preload("res://scripts/battle/dex_data.gd")
const Data = preload("res://scripts/battle/battle_data.gd")

var _fails := 0
var _checks := 0

const STARTERS := ["bulbasaur", "charmander", "squirtle", "chikorita", "cyndaquil", "totodile",
	"treecko", "torchic", "mudkip", "turtwig", "chimchar", "piplup"]


func _init() -> void:
	_test_types()
	_test_species()
	_test_known_values()
	_test_moves()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _test_types() -> void:
	_check(Dex.TYPES.size() == 18, "hay 18 tipos (con Hada)")
	_check(Dex.TYPES.has("fairy"), "existe el tipo Hada")
	for t in Dex.TYPES:
		_check(Dex.TYPE_NAMES.has(t) and str(Dex.TYPE_NAMES[t]) != "", "el tipo %s tiene nombre en español" % t)
		_check(Dex.TYPE_CHART.has(t), "el tipo %s tiene fila en la tabla" % t)
		_check(Data.TYPE_COLORS.has(t), "el tipo %s tiene color de interfaz" % t)
		for d in (Dex.TYPE_CHART[t] as Dictionary):
			_check(Dex.TYPES.has(d), "la tabla de %s menciona un tipo valido (%s)" % [t, d])
			var v := float((Dex.TYPE_CHART[t] as Dictionary)[d])
			_check(v == 0.0 or v == 0.5 or v == 2.0, "multiplicador valido %s->%s (%s)" % [t, d, str(v)])
	_check(str(Dex.TYPE_NAMES["fire"]) == "Fuego" and str(Dex.TYPE_NAMES["grass"]) == "Planta" and str(Dex.TYPE_NAMES["water"]) == "Agua", "nombres de los tipos de los iniciales")


func _test_species() -> void:
	var expect := STARTERS + ["starly", "bidoof", "ivysaur", "infernape", "staraptor", "kricketune", "pidgeot",
		"noctowl", "furret", "luxray", "linoone", "mightyena", "ledian", "alakazam", "crobat", "nidoqueen", "nidoking",
		"primeape", "fearow", "golem", "sandslash", "aggron", "hariyama", "steelix", "machamp", "rampardos"]
	for sid in Dex.SPECIES:
		for e in Dex.SPECIES[sid]["evolves"]:
			_check(Dex.SPECIES.has(str(e["to"])), "%s evoluciona a una especie que existe" % sid)
	_check(Data.level_evolution("turtwig", 17) == "" and Data.level_evolution("turtwig", 18) == "grotle", "Turtwig evoluciona al 18")
	_check(Data.level_evolution("kadabra", 100) == "", "Kadabra no evoluciona solo por nivel")
	for sid in expect:
		_check(Dex.SPECIES.has(sid), "existe %s" % sid)
		if not Dex.SPECIES.has(sid):
			continue
		var sp: Dictionary = Dex.SPECIES[sid]
		_check(str(sp["name"]) != "", "%s tiene nombre" % sid)
		var types: Array = sp["types"]
		_check(types.size() >= 1 and types.size() <= 2, "%s tiene 1 o 2 tipos" % sid)
		for t in types:
			_check(Dex.TYPES.has(t), "%s: tipo valido %s" % [sid, t])
		var base: Dictionary = sp["base"]
		for k in ["hp", "atk", "def", "spa", "spd", "spe"]:
			_check(int(base[k]) > 0 and int(base[k]) < 256, "%s: estadistica base %s razonable" % [sid, k])
		var ls: Array = sp["learnset"]
		_check(not ls.is_empty(), "%s tiene ataques de nivel" % sid)
		var last := 0
		for e in ls:
			var entry: Array = e
			_check(int(entry[0]) >= last and int(entry[0]) <= Dex.MAX_LEVEL, "%s: nivel de aprendizaje ordenado y <= %d" % [sid, Dex.MAX_LEVEL])
			last = int(entry[0])
			_check(Dex.MOVES.has(str(entry[1])), "%s: el ataque %s esta en la tabla" % [sid, entry[1]])
		_check(int(ls[0][0]) == 1, "%s sabe algo desde el nivel 1" % sid)


func _test_known_values() -> void:
	# Valores que conozco de los juegos (comprobacion cruzada con los datos descargados)
	var s: Dictionary = Dex.SPECIES
	_check(s["bulbasaur"]["base"] == {"hp": 45, "atk": 49, "def": 49, "spa": 65, "spd": 65, "spe": 45}, "Bulbasaur base")
	_check(s["charmander"]["base"] == {"hp": 39, "atk": 52, "def": 43, "spa": 60, "spd": 50, "spe": 65}, "Charmander base")
	_check(s["squirtle"]["base"] == {"hp": 44, "atk": 48, "def": 65, "spa": 50, "spd": 64, "spe": 43}, "Squirtle base")
	_check(s["turtwig"]["base"] == {"hp": 55, "atk": 68, "def": 64, "spa": 45, "spd": 55, "spe": 31}, "Turtwig base")
	_check(s["chimchar"]["base"] == {"hp": 44, "atk": 58, "def": 44, "spa": 58, "spd": 44, "spe": 61}, "Chimchar base")
	_check(s["piplup"]["base"] == {"hp": 53, "atk": 51, "def": 53, "spa": 61, "spd": 56, "spe": 40}, "Piplup base")
	_check(s["starly"]["base"] == {"hp": 40, "atk": 55, "def": 30, "spa": 30, "spd": 30, "spe": 60}, "Starly base")
	_check(s["bidoof"]["base"] == {"hp": 59, "atk": 45, "def": 40, "spa": 35, "spd": 40, "spe": 31}, "Bidoof base")
	_check(s["bulbasaur"]["types"] == ["grass", "poison"], "Bulbasaur es planta/veneno")
	_check(s["starly"]["types"] == ["normal", "flying"], "Starly es normal/volador")
	var dex_numbers := {"bulbasaur": 1, "charmander": 4, "squirtle": 7, "chikorita": 152, "cyndaquil": 155, "totodile": 158,
		"treecko": 252, "torchic": 255, "mudkip": 258, "turtwig": 387, "chimchar": 390, "piplup": 393, "starly": 396, "bidoof": 399}
	for k in dex_numbers:
		_check(int(s[k]["dex"]) == int(dex_numbers[k]), "numero de Pokedex de %s" % k)
	# tipos de los iniciales: planta, fuego, agua en cada region
	var kinds := {"grass": ["bulbasaur", "chikorita", "treecko", "turtwig"], "fire": ["charmander", "cyndaquil", "torchic", "chimchar"],
		"water": ["squirtle", "totodile", "mudkip", "piplup"]}
	for kind in kinds:
		for sid in kinds[kind]:
			_check(str(s[sid]["types"][0]) == kind, "%s es de tipo %s" % [sid, kind])


func _test_moves() -> void:
	for mid in Dex.MOVES:
		var m: Dictionary = Dex.MOVES[mid]
		for k in ["name", "type", "category", "power", "acc", "prio", "target", "pp", "stat", "implemented"]:
			_check(m.has(k), "el ataque %s tiene %s" % [mid, k])
		_check(Dex.TYPES.has(str(m["type"])), "%s: tipo valido" % mid)
		_check(["physical", "special", "status"].has(str(m["category"])), "%s: categoria valida" % mid)
		if str(m["category"]) == "status":
			_check(int(m["power"]) == 0, "%s: un ataque de estado no tiene potencia" % mid)
		_check(bool(m["implemented"]), "%s: el motor lo resuelve" % mid)
	var t: Dictionary = Dex.MOVES["tackle"]
	_check(str(t["name"]) == "Placaje" and int(t["power"]) == 40 and str(t["category"]) == "physical", "Placaje: nombre, potencia, categoria")
	var g: Dictionary = Dex.MOVES["growl"]
	_check(str(g["name"]) == "Gruñido" and g["stat"] == [["atk", -1]] and str(g["target"]) == "all_foes", "Gruñido baja el Ataque de todos los rivales")
	var tw: Dictionary = Dex.MOVES["tail_whip"]
	_check(tw["stat"] == [["def", -1]] and str(tw["name"]) == "Agitacola", "Agitacola baja la Defensa")
	var wd: Dictionary = Dex.MOVES["withdraw"]
	_check(wd["stat"] == [["def", 1]] and str(wd["target"]) == "self", "Refugio sube la Defensa del usuario")
	_check(int(Dex.MOVES["quick_attack"]["prio"]) == 1, "Ataque Rápido tiene prioridad +1")
	_check(int(Dex.MOVES["water_gun"]["power"]) == 40 and str(Dex.MOVES["water_gun"]["category"]) == "special", "Pistola Agua es especial")
