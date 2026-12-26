extends Node
## Duelo entre los dos jugadores, con el servidor real y un companero simulado (id 2).
##   godot --headless --path . res://tests/test_duel.tscn

var _fails := 0
var _checks := 0
var _guest: Array = []
var _offer: Array = []


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func(): get_tree().quit(2))
	await get_tree().process_frame
	await _run()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _place(id: int, tile: Vector2i) -> void:
	var p: Dictionary = Game._players[id]
	p["map"] = "casa_roja"
	p["tile"] = tile
	p["from"] = tile
	p["to"] = tile
	p["pos"] = Vector2(tile * Game.TILE)
	p["moving"] = false
	p["input"] = Vector2i.ZERO


func _last(method: String) -> Dictionary:
	for i in range(_guest.size() - 1, -1, -1):
		if str(_guest[i][0]) == method:
			return _guest[i][1][0]
	return {}


## Juega el duelo mandando elecciones como lo haria cada cliente (el invitado en su propia perspectiva).
func _play(doubles: bool, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	Game.request_duel(doubles)
	Game._server_duel_answer(2, true)
	var session: Variant = Game._session_of_peer(1)
	_check(session != null and session.pvp, "empieza el duelo")
	if session == null:
		return
	var engine: BattleEngine = session.engine
	var turns := 0
	while not engine.over and turns < 300:
		turns += 1
		for side in 2:
			for n in 2:
				if engine.over or Game._session_of_peer(1) == null:
					break
				var idx := -1
				for i in [side * 2, side * 2 + 1]:
					if engine.needs_choice(i) and not session.choices.has(i):
						idx = i
						break
				if idx < 0:
					break
				var options: Array = []
				for k in engine.bench_alive(idx):
					if engine.valid_action(idx, BattleEngine.SWITCH, k):
						options.append([BattleEngine.SWITCH, k])
				if engine.waiting_replace().is_empty():
					if rng.randi_range(0, 4) > 0:
						options = []
					for s in engine.usable_slots(idx):
						var target := -1
						for f in engine.alive_of_team(1 - side):
							target = int(f)
						if side == 1:
							target = Game._flip(target)
						options.append([s, target])
					if engine.usable_slots(idx).is_empty():
						options.append([BattleEngine.STRUGGLE, Game._flip(int(engine.alive_of_team(1 - side)[0])) if side == 1 else int(engine.alive_of_team(1 - side)[0])])
				var before: int = session.choices.size()
				var turn_before := engine.turn
				var waiting_before := engine.waiting_replace()
				var act: Array = options[rng.randi_range(0, options.size() - 1)]
				if side == 0:
					Game.submit_battle_choice(act[0], act[1])
				else:
					Game._server_receive_choice(2, act[0], act[1])
				if session.choices.size() == before and engine.turn == turn_before and engine.waiting_replace() == waiting_before and not engine.over:
					# rechazada por repetir el relevo del otro puesto: se prueba otra
					if act[0] != BattleEngine.SWITCH:
						_check(false, "eleccion rechazada %s" % str(act))
						return
	_check(engine.over, "el duelo termina (%d turnos)" % turns)
	_check(Game._session_of_peer(1) == null, "se cierra la sesion")
	var last := _last("_c_battle_update")
	var mine := "win" if engine.result == "lose" else ("lose" if engine.result == "win" else "draw")
	_check(bool(last["over"]) and str(last["result"]) == mine, "el invitado ve su resultado")


func _run() -> void:
	Game.duel_offer.connect(func(p, d): _offer = [p, d])
	Game._net_sink = func(peer: int, method: String, args: Array) -> void:
		if peer == 2:
			_guest.append([method, args])
	Game.pending_world = WorldSave.new_world("Duelo")
	Net.host()
	for i in 10:
		await get_tree().physics_frame
	Game._server_add_player(2, 1)
	_place(1, Vector2i(5, 6))
	_place(2, Vector2i(6, 6))
	WorldSave.add_to_team(Game._world, 0, "kadabra", 20, {"item": "oran_berry", "hp": 3})
	WorldSave.add_to_team(Game._world, 1, "onix", 20)
	Game.request_duel(true)
	_check(Game._duel.is_empty(), "con menos de 6 no hay duelo")
	for s in ["starly", "shinx", "zubat", "abra"]:
		WorldSave.add_to_team(Game._world, 0, s, 18)
	Game.request_duel(false)
	_check(Game._duel.is_empty(), "con 5 tampoco")
	WorldSave.add_to_team(Game._world, 0, "ponyta", 18)
	for s in ["machop", "geodude", "budew", "shellos", "buizel"]:
		WorldSave.add_to_team(Game._world, 1, s, 18)
	var before := JSON.stringify([Game._world["slots"][0]["team"], Game._world["slots"][1]["team"], WorldSave.money(Game._world, 0), Game._world["stats"]])

	Game._server_duel(2, false)
	_check(_offer.size() == 2 and _offer[1] == false, "el anfitrion recibe el reto")
	Game.answer_duel(false)
	_check(Game._session_of_peer(1) == null and Game._duel.is_empty(), "se puede rechazar")
	Game.request_duel(false)
	Game.answer_duel(true)
	_check(Game._session_of_peer(1) == null, "el que reta no puede aceptar por el otro")
	Game._server_duel_answer(2, true)
	var start := _last("_c_battle_start")
	_check(str(start["mons"][0]["species"]) == "onix" and str(start["mons"][2]["species"]) == "kadabra", "el invitado se ve como bando propio")
	_check(int(start["mons"][2]["hp"]) == int(start["mons"][2]["max_hp"]), "empiezan curados")
	Game.submit_battle_choice(BattleEngine.RUN, -1)
	_check(Game._session_of_peer(1) == null and str(_last("_c_battle_update")["result"]) == "win", "rendirse hace ganar al otro")

	for n in 6:
		_play(n % 2 == 1, 100 + n)

	Game.request_duel(true)
	Game._server_duel_answer(2, true)
	Game._on_peer_disconnected(2)
	_check(Game._session_of_peer(1) == null and Game._sessions.is_empty(), "desconexion cancela el duelo")
	var after := JSON.stringify([Game._world["slots"][0]["team"], Game._world["slots"][1]["team"], WorldSave.money(Game._world, 0), Game._world["stats"]])
	_check(before == after, "el duelo no cambia equipos, dinero ni marcador")
