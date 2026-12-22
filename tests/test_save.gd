extends SceneTree
## Pruebas del guardado: datos del mundo, reparacion, huecos de jugador, codigo de exportacion,
## lectura/escritura en disco con copia de seguridad e identidad del jugador.
## Ejecutar:  godot --headless --path . -s tests/test_save.gd
## Termina con codigo 0 si todo pasa y 1 si algo falla.

const WS = preload("res://scripts/save/world_save.gd")
const Store = preload("res://scripts/save/save_store.gd")
const Ident = preload("res://scripts/save/player_identity.gd")

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_test_new_world()
	_test_sanitize_rejects()
	_test_sanitize_repairs()
	_test_slots()
	_test_positions()
	_test_stats()
	_test_codec()
	_test_store()
	_test_identity()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _test_new_world() -> void:
	var w: Dictionary = WS.new_world("  Mi aventura  ")
	_check(str(w["name"]) == "Mi aventura", "el nombre se recorta")
	_check(WS.valid_id(str(w["world_id"])), "el id generado es valido")
	_check((w["slots"] as Array).size() == 2, "dos huecos")
	_check(WS.new_world("")["name"] == "Mi mundo", "nombre vacio -> nombre por defecto")
	_check(WS.new_world("x".repeat(60))["name"].length() <= WS.MAX_NAME, "nombre largo se corta")
	_check(WS.new_id() != WS.new_id(), "ids distintos")
	var r: Dictionary = WS.sanitize(w)
	_check(bool(r["ok"]), "un mundo nuevo es valido")
	_check(JSON.stringify(r["world"]) == JSON.stringify(w), "sanitize no altera un mundo valido")


func _test_sanitize_rejects() -> void:
	_check(not bool(WS.sanitize("hola")["ok"]), "texto no es un mundo")
	_check(not bool(WS.sanitize(null)["ok"]), "null no es un mundo")
	var w: Dictionary = WS.new_world("a")
	var bad := w.duplicate(true)
	bad["format"] = 99
	_check(not bool(WS.sanitize(bad)["ok"]), "formato desconocido se rechaza")
	bad = w.duplicate(true)
	bad["world_id"] = "../../etc"
	_check(not bool(WS.sanitize(bad)["ok"]), "id con ruta se rechaza (seguridad)")
	bad = w.duplicate(true)
	bad["slots"] = [{}]
	_check(not bool(WS.sanitize(bad)["ok"]), "un solo hueco se rechaza")


func _test_sanitize_repairs() -> void:
	var w: Dictionary = WS.new_world("a")
	var slot0: Dictionary = (w["slots"] as Array)[0]
	slot0["team"] = [
		{"species": "no_existe", "level": 5},
		{"species": "chimchar", "level": 9999, "nick": "Cenizo"},
		{"species": "piplup", "level": -4},
	]
	slot0["tile"] = [3.0, "x"]
	slot0["facing"] = [1, 1]
	slot0["wins"] = -7
	(w["stats"] as Dictionary)["battles"] = -3
	var r: Dictionary = WS.sanitize(w)
	_check(bool(r["ok"]), "se repara en vez de rechazar")
	var s0: Dictionary = (r["world"]["slots"] as Array)[0]
	var team: Array = s0["team"]
	_check(team.size() == 2, "la especie desconocida se descarta (%d)" % team.size())
	_check(int(team[0]["level"]) == 100, "nivel > 100 se limita")
	_check(str(team[0]["nick"]) == "Cenizo", "el mote se conserva")
	_check(int(team[1]["level"]) == 1, "nivel < 1 se sube a 1")
	_check(int(s0["wins"]) == 0, "contador negativo -> 0")
	_check(int(r["world"]["stats"]["battles"]) == 0, "estadistica negativa -> 0")
	_check((s0["facing"] as Array) == [0, 1], "direccion diagonal -> abajo")
	_check((s0["tile"] as Array).size() == 2, "casilla invalida se sustituye")
	slot0["team"] = []
	r = WS.sanitize(w)
	_check(((r["world"]["slots"] as Array)[0]["team"] as Array).is_empty(), "equipo vacio se queda vacio (los iniciales los da la historia)")
	slot0["team"] = [{"species": "chimchar", "level": 5}, {"species": "chimchar", "level": 5}, {"species": "chimchar", "level": 5},
		{"species": "chimchar", "level": 5}, {"species": "chimchar", "level": 5}, {"species": "chimchar", "level": 5},
		{"species": "chimchar", "level": 5}]
	r = WS.sanitize(w)
	_check(((r["world"]["slots"] as Array)[0]["team"] as Array).size() == WS.MAX_TEAM, "equipo maximo de 6")


func _test_slots() -> void:
	var w: Dictionary = WS.new_world("a")
	WS.claim_host_slot(w, "aaaa1111", "Ana")
	_check(WS.claim_guest_slot(w, "bbbb2222", "Beto") == 1, "el primero en unirse ocupa el hueco 1")
	_check(WS.claim_guest_slot(w, "bbbb2222", "Beto") == 1, "el mismo jugador recupera su hueco")
	_check(WS.claim_guest_slot(w, "cccc3333", "Cris") == -1, "un tercero es rechazado")
	_check(WS.claim_guest_slot(w, "aaaa1111", "Ana") == -1, "el anfitrion no puede ser tambien invitado")
	WS.release_guest_slot(w)
	_check(WS.claim_guest_slot(w, "cccc3333", "Cris") == 1, "tras liberar, otro puede entrar")
	var g: Dictionary = (w["slots"] as Array)[1]
	_check(str(g["name"]) == "Cris", "el invitado nuevo toma su nombre")
	# si el anfitrion cambia de dispositivo y era el invitado, el hueco se libera
	var w2: Dictionary = WS.new_world("b")
	WS.claim_guest_slot(w2, "dddd4444", "Dani")
	WS.claim_host_slot(w2, "dddd4444", "Dani")
	_check(str(((w2["slots"] as Array)[1] as Dictionary)["player_id"]) == "", "claim_host libera el hueco 1 si era el mismo")


func _test_positions() -> void:
	var w: Dictionary = WS.new_world("a")
	var village: MapDef = MapData.get_map("pueblo")
	var sp0: Vector2i = village.spawn_for(0)
	_check(WS.slot_map(w, 0) == "casa_roja" and WS.slot_map(w, 1) == "casa_azul", "un mundo nuevo empieza cada jugador en su casa")
	WS.set_slot_position(w, 1, "pueblo", Vector2i(12, 10), Vector2i.LEFT)   # (12,10) es camino
	_check(WS.slot_tile(w, 1) == Vector2i(12, 10), "casilla guardada transitable se respeta")
	_check(WS.slot_facing(w, 1) == Vector2i.LEFT, "direccion guardada")
	WS.set_slot_position(w, 0, "pueblo", Vector2i(0, 0), Vector2i.UP)   # (0,0) es bosque: no transitable
	_check(WS.slot_tile(w, 0) == sp0, "casilla no transitable -> punto de inicio")
	WS.set_slot_position(w, 0, "pueblo", sp0, Vector2i.UP)
	_check(WS.slot_tile(w, 0, sp0) != sp0, "casilla ocupada por el companero se evita")
	# mapa interior guardado
	var room: MapDef = MapData.get_map("casa_roja")
	var inside: Vector2i = room.spawn_for(0)
	WS.set_slot_position(w, 0, "casa_roja", inside, Vector2i.UP)
	_check(WS.slot_map(w, 0) == "casa_roja" and WS.slot_tile(w, 0) == inside, "se guarda y recupera el mapa interior")
	# mapa desconocido -> pueblo
	WS.set_slot_position(w, 0, "no_existe", inside, Vector2i.UP)
	_check(WS.slot_map(w, 0) == "pueblo", "un mapa desconocido vuelve al pueblo")
	# sanitize: mundo antiguo sin campo "map" -> pueblo; mapa raro -> pueblo
	var old: Dictionary = WS.new_world("viejo")
	for sl in (old["slots"] as Array):
		(sl as Dictionary).erase("map")
	var res: Dictionary = WS.sanitize(JSON.parse_string(JSON.stringify(old)))
	_check(bool(res["ok"]) and WS.slot_map(res["world"], 0) == "pueblo", "un guardado sin mapa se abre en el pueblo")
	((old["slots"] as Array)[1] as Dictionary)["map"] = "../../etc"
	res = WS.sanitize(JSON.parse_string(JSON.stringify(old)))
	_check(WS.slot_map(res["world"], 1) == "pueblo", "un nombre de mapa invalido se corrige")


func _test_stats() -> void:
	var w: Dictionary = WS.new_world("a")
	WS.record_battle(w, true)
	WS.record_battle(w, true)
	WS.record_battle(w, false)
	var st: Dictionary = w["stats"]
	_check(int(st["battles"]) == 3 and int(st["wins"]) == 2 and int(st["losses"]) == 1, "contadores globales")
	var s1: Dictionary = (w["slots"] as Array)[1]
	_check(int(s1["battles"]) == 3 and int(s1["wins"]) == 2, "contadores por jugador")
	_check(WS.lead_spec(w, 0).is_empty() and not WS.has_team(w, 0), "un mundo nuevo no tiene Pokemon")
	_check(WS.give_starters(w, ["chimchar", "piplup"], {"dante": "piplup", "dalia": "turtwig"}), "se entregan los iniciales")
	var lead: Dictionary = WS.lead_spec(w, 0)
	_check(str(lead["species"]) == "chimchar" and int(lead["level"]) == 5, "primer Pokemon del hueco 0")
	_check(str(WS.lead_spec(w, 1)["species"]) == "piplup" and WS.has_team(w, 1), "primer Pokemon del hueco 1")
	_check(not WS.give_starters(w, ["chimchar", "chimchar"], {}), "no se pueden repetir iniciales")
	_check(not WS.give_starters(w, ["starly", "piplup"], {}), "starly no es un inicial")
	_check(str((WS.story(w)["twins"] as Dictionary)["dante"]) == "piplup", "se guardan los iniciales de los gemelos")
	WS.set_story_step(w, 3)
	_check(WS.story_step(w) == 3, "el paso de la historia se guarda")
	WS.set_story_step(w, 99)
	_check(WS.story_step(w) == StoryData.LAST_STEP, "el paso se limita al ultimo")


func _test_codec() -> void:
	var w: Dictionary = WS.new_world("Mundo de prueba")
	WS.claim_host_slot(w, "aaaa1111", "Ana")
	WS.claim_guest_slot(w, "bbbb2222", "Beto")
	WS.set_slot_position(w, 0, "casa_azul", Vector2i(5, 7), Vector2i.RIGHT)
	WS.record_battle(w, true)
	var code: String = WS.export_code(w)
	_check(code.begins_with("SCW1."), "prefijo del codigo")
	_check(code.length() < 4000, "el codigo es copiable (%d caracteres)" % code.length())
	var r: Dictionary = WS.import_code(code)
	_check(bool(r["ok"]), "el codigo se importa: %s" % str(r["error"]))
	var iw: Dictionary = r["world"]
	_check(str(iw["name"]) == "Mundo de prueba", "nombre conservado")
	_check(int(iw["stats"]["wins"]) == 1, "contadores conservados")
	_check(str(((iw["slots"] as Array)[0] as Dictionary)["player_id"]) == "", "al importar nadie es duenio de un hueco")
	_check(((iw["slots"] as Array)[0] as Dictionary)["tile"] == [5, 7], "posicion conservada")
	_check(str(((iw["slots"] as Array)[0] as Dictionary)["map"]) == "casa_azul", "mapa conservado")
	# tolera saltos de linea y espacios que anaden los chats
	var wrapped := code.substr(0, 40) + "\n  " + code.substr(40, 40) + "\r\n" + code.substr(80)
	_check(bool(WS.import_code(wrapped)["ok"]), "tolera saltos de linea")
	# codigos danados
	_check(not bool(WS.import_code("hola")["ok"]), "texto cualquiera")
	_check(not bool(WS.import_code("")["ok"]), "vacio")
	_check(not bool(WS.import_code(code.left(code.length() - 30))["ok"]), "codigo cortado")
	var idx := code.length() - 20
	var flipped := code.left(idx) + ("A" if code[idx] != "A" else "B") + code.substr(idx + 1)
	_check(not bool(WS.import_code(flipped)["ok"]), "codigo modificado")
	_check(not bool(WS.import_code(code.replace("SCW1", "XXXX"))["ok"]), "prefijo equivocado")


func _test_store() -> void:
	Store.dir = "user://worlds_test"
	for f in DirAccess.get_files_at(Store.dir):
		DirAccess.remove_absolute("%s/%s" % [Store.dir, f])
	_check(Store.list_worlds().is_empty(), "directorio de prueba vacio")
	var w: Dictionary = WS.new_world("Disco")
	var wid := str(w["world_id"])
	_check(Store.save_world(w), "guardar")
	_check(Store.exists(wid), "el archivo existe")
	_check(not FileAccess.file_exists(Store.path_of(wid) + ".tmp"), "no queda archivo temporal")
	var r: Dictionary = Store.load_world(wid)
	_check(bool(r["ok"]) and str(r["world"]["name"]) == "Disco", "cargar")
	var rev1 := int(r["world"]["revision"])
	_check(Store.save_world(r["world"]), "guardar otra vez")
	_check(FileAccess.file_exists(Store.path_of(wid) + ".bak"), "se crea la copia de seguridad")
	_check(int(Store.load_world(wid)["world"]["revision"]) == rev1 + 1, "la revision sube")
	# archivo principal danado -> se recupera la copia
	var f := FileAccess.open(Store.path_of(wid), FileAccess.WRITE)
	f.store_string("{ esto no es json")
	f.close()
	var rec: Dictionary = Store.load_world(wid)
	_check(bool(rec["ok"]) and bool(rec["recovered"]), "se recupera la copia .bak")
	# lista
	var w2: Dictionary = WS.new_world("Otro")
	Store.save_world(w2)
	_check(Store.list_worlds().size() == 2, "la lista trae 2 mundos")
	# id invalido no toca el disco
	_check(not bool(Store.load_world("../x")["ok"]), "id invalido al cargar")
	var evil: Dictionary = WS.new_world("x")
	evil["world_id"] = "../fuera"
	_check(not Store.save_world(evil), "id invalido al guardar")
	# importar un mundo cuyo id ya existe crea copia
	var imp: Dictionary = Store.store_imported(w2)
	_check(bool(imp["ok"]) and str(imp["world"]["world_id"]) != str(w2["world_id"]), "importar duplicado -> id nuevo")
	_check(Store.list_worlds().size() == 3, "ahora hay 3 mundos")
	# borrar
	Store.delete_world(wid)
	_check(not Store.exists(wid) and not FileAccess.file_exists(Store.path_of(wid) + ".bak"), "borrar quita archivo y copia")
	for fname in DirAccess.get_files_at(Store.dir):
		DirAccess.remove_absolute("%s/%s" % [Store.dir, fname])
	DirAccess.remove_absolute(Store.dir)


func _test_identity() -> void:
	Ident.path = "user://identity_test.cfg"
	if FileAccess.file_exists(Ident.path):
		DirAccess.remove_absolute(Ident.path)
	Ident._cached_id = ""
	var a: String = Ident.get_id()
	_check(WS.valid_id(a), "identidad valida: %s" % a)
	Ident._cached_id = ""
	_check(Ident.get_id() == a, "la identidad persiste entre arranques")
	Ident.save_name("  Luna  ")
	_check(Ident.saved_name() == "Luna", "el nombre se guarda")
	DirAccess.remove_absolute(Ident.path)
