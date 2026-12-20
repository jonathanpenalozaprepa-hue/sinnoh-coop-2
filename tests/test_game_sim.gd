extends Node
## Prueba de integracion del servidor con el juego REAL (autoloads Net y Game): puertas entre mapas,
## cada jugador en su mapa, bloqueo por NPC, carteles y dialogos, guardado del mapa.
## Se ejecuta como ESCENA (los autoloads no existen con "-s"):
##   godot --headless --path . res://tests/test_game_sim.tscn
## Abre un servidor ENet local en el puerto 7777 (solo un anfitrion, sin companero).

var _fails := 0
var _checks := 0
var _dialogs: Array = []


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _ready() -> void:
	await get_tree().process_frame
	await _run()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _wait_idle() -> void:
	# espera a que el jugador 1 termine de moverse
	for i in 200:
		await get_tree().physics_frame
		var p: Dictionary = Game._players[1]
		if not bool(p["moving"]) and p["input"] == Vector2i.ZERO:
			return


func _walk(dir: Vector2i, steps: int) -> void:
	Game._apply_input(1, dir)
	await get_tree().create_timer(Game.STEP_TIME * steps - 0.08).timeout
	Game._apply_input(1, Vector2i.ZERO)
	await _wait_idle()


func _teleport(map_id: String, tile: Vector2i, facing: Vector2i) -> void:
	var p: Dictionary = Game._players[1]
	p["map"] = map_id
	p["tile"] = tile
	p["from"] = tile
	p["to"] = tile
	p["pos"] = Vector2(tile * Game.TILE)
	p["moving"] = false
	p["facing"] = facing


func _run() -> void:
	Game.dialog_received.connect(func(speaker, text, face, idx): _dialogs.append([speaker, text, face, idx]))
	var w: Dictionary = WorldSave.new_world("Sim")
	Game.pending_world = w
	Net.host()
	for i in 10:
		await get_tree().physics_frame
	_check(Game._players.has(1), "el anfitrion aparece en el mundo")
	var p: Dictionary = Game._players[1]
	_check(str(p["map"]) == "pueblo", "empieza en el pueblo")
	var snap: Dictionary = Game._build_snapshot()
	_check((snap[1] as Array).size() == 6 and int((snap[1] as Array)[5]) == 0, "la instantanea lleva el indice de mapa")

	# --- entrar a la casa roja caminando hacia la puerta (D en 7,7; el inicio es 7,9)
	var village: MapDef = MapData.get_map("pueblo")
	_check(village.spawn_for(0) == Vector2i(7, 9), "inicio del anfitrion en 7,9")
	await _walk(Vector2i.UP, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "casa_roja", "al pisar la puerta entra a la casa roja (mapa=%s)" % str(p["map"]))
	var room: MapDef = MapData.get_map("casa_roja")
	_check(p["tile"] == Vector2i(5, 7), "aparece dentro, frente a la salida (%s)" % str(p["tile"]))
	_check(p["facing"] == Vector2i.UP, "mira hacia dentro")
	_check(int((Game._build_snapshot()[1] as Array)[5]) == 1, "la instantanea indica el mapa 1")

	# --- hablar con la mama: esta en (9,6)
	_teleport("casa_roja", Vector2i(8, 6), Vector2i.RIGHT)
	_dialogs.clear()
	Game.request_interact()
	await get_tree().process_frame
	_check(_dialogs.size() == 1, "A frente a un NPC abre un dialogo")
	if _dialogs.size() == 1:
		var d: Array = _dialogs[0]
		_check(str(d[0]) == "Mamá" and int(d[3]) == 0, "habla Mama")
		_check(d[2] == Vector2i.LEFT, "el NPC se gira hacia el jugador")
		_check(not str(d[1]).contains("{"), "los marcadores {..} se reemplazan: %s" % str(d[1]).left(60))
	_dialogs.clear()
	_teleport("casa_roja", Vector2i(8, 5), Vector2i.LEFT)
	Game.request_interact()
	await get_tree().process_frame
	_check(_dialogs.is_empty(), "A frente a nada no abre dialogo")

	# --- el texto lleva tildes y enie
	_check(not str(d_all(room)).contains("anos "), "los dialogos usan la enie")

	# --- el NPC bloquea el paso
	_teleport("casa_roja", Vector2i(8, 6), Vector2i.RIGHT)
	await _walk(Vector2i.RIGHT, 2)
	p = Game._players[1]
	_check(p["tile"] == Vector2i(8, 6), "no se puede atravesar a un NPC (%s)" % str(p["tile"]))

	# --- salir por la puerta de abajo
	_teleport("casa_roja", Vector2i(5, 7), Vector2i.DOWN)
	await _walk(Vector2i.DOWN, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "pueblo", "al pisar la salida vuelve al pueblo (mapa=%s)" % str(p["map"]))
	_check(p["tile"] == Vector2i(7, 9), "sale frente a la puerta (%s)" % str(p["tile"]))

	# --- cartel
	_teleport("pueblo", Vector2i(8, 9), Vector2i.RIGHT)   # el cartel de la casa roja esta en 9,9
	_dialogs.clear()
	Game.request_interact()
	await get_tree().process_frame
	_check(_dialogs.size() == 1 and str(_dialogs[0][1]).begins_with("Casa de "), "A frente a un cartel lo lee")
	_check(_dialogs.size() == 1 and str(_dialogs[0][0]) == "", "un cartel no tiene hablante")

	# --- cada jugador en su mapa: el companero simulado (id 2) en el pueblo, el anfitrion dentro
	Game._players[2] = {
		"map": "pueblo", "tile": Vector2i(7, 9), "from": Vector2i(7, 9), "to": Vector2i(7, 9), "t": 0.0,
		"moving": false, "facing": Vector2i.DOWN, "input": Vector2i.ZERO, "pos": Vector2(7 * 32, 9 * 32),
		"name": "Companero", "color": 1, "slot": 1,
	}
	Game._slot_of_peer[2] = 1
	_check(Game._tile_taken(Vector2i(7, 9), 1, "pueblo"), "el companero ocupa su casilla en el pueblo")
	_check(not Game._tile_taken(Vector2i(7, 9), 1, "casa_roja"), "no ocupa casillas de otros mapas")
	# si el companero esta justo donde caeria el anfitrion al salir, se usa una casilla vecina
	_teleport("casa_roja", Vector2i(5, 7), Vector2i.DOWN)
	await _walk(Vector2i.DOWN, 2)
	p = Game._players[1]
	_check(str(p["map"]) == "pueblo" and p["tile"] != Vector2i(7, 9), "con la salida ocupada se usa una casilla cercana (%s)" % str(p["tile"]))
	Game._players.erase(2)
	Game._slot_of_peer.erase(2)

	# --- eleccion de chico/chica: solo una vez, se guarda y viaja en el reparto
	_check(WorldSave.slot_body(Game._world, 0) == -1, "al empezar no hay aspecto elegido")
	Game.choose_body(1)
	_check(WorldSave.slot_body(Game._world, 0) == 1, "se guarda el aspecto elegido (chica)")
	Game.choose_body(0)
	_check(WorldSave.slot_body(Game._world, 0) == 1, "no se puede cambiar una vez elegido")
	Game.choose_body(7)
	_check(WorldSave.slot_body(Game._world, 0) == 1, "un valor invalido se ignora")
	_check(int((Game.roster[1] as Dictionary).get("body", -9)) == 1, "el reparto lleva el aspecto")

	# --- guardado del mapa y la posicion
	_teleport("laboratorio", MapData.get_map("laboratorio").spawn_for(0), Vector2i.UP)
	Game._save_player_position(1)
	var saved_map := WorldSave.slot_map(Game._world, 0)
	_check(saved_map == "laboratorio", "el mundo guarda el mapa del jugador (%s)" % saved_map)
	_check(Game._save_now(), "se guarda en disco")
	var wid := str(Game._world["world_id"])
	var res: Dictionary = SaveStore.load_world(wid)
	_check(bool(res["ok"]) and WorldSave.slot_map(res["world"], 0) == "laboratorio", "al recargar sigue en el laboratorio")
	SaveStore.delete_world(wid)
	Net.leave("")


func d_all(m: MapDef) -> String:
	var out := ""
	for n in m.npcs:
		out += str((n as Dictionary)["text"]) + "\n"
	return out
