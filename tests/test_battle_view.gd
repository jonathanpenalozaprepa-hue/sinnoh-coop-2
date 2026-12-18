extends SceneTree
## Prueba de humo de la pantalla de combate. Reproduce el fallo del primer turno bloqueado:
## en el turno 1 debia haber temporizador y los botones debian responder.
## Ejecutar:  godot --headless --path . -s tests/test_battle_view.gd

const EngineScript = preload("res://scripts/battle/battle_engine.gd")

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _run() -> void:
	var e = EngineScript.new()
	e.setup(11, [{"species": "brasin", "level": 12}, {"species": "gotan", "level": 12}],
		[{"species": "folin", "level": 11}, {"species": "roncho", "level": 12}])
	var info := {"mons": e.public_state(), "peers": {0: 1, 1: 2}, "deadline": 45.0}

	var view := BattleView.new()
	view.setup(info, 0)
	root.add_child(view)
	await process_frame
	await process_frame

	# --- turno 1 (el que se bloqueaba)
	_check(not view._busy, "turno 1: la vista NO debe empezar ocupada")
	_check(view._counting, "turno 1: el temporizador debe estar contando")
	_check(view._moves_grid.get_child_count() == 4, "turno 1: hay 4 botones de movimiento (hay %d)" % view._moves_grid.get_child_count())
	view._on_move_pressed(0)                       # movimiento de un objetivo -> pide rival
	_check(view._pending_slot == 0, "turno 1: al pulsar un ataque se guarda el movimiento")
	_check(view._target_box.get_child_count() >= 3, "turno 1: aparecen los botones de objetivo (%d)" % view._target_box.get_child_count())
	view._submit(0, 2)
	_check(view._chosen, "turno 1: la eleccion queda enviada")

	# --- respuesta del servidor y turno 2
	var events: Array = e.resolve_turn({0: {"slot": 0, "target": 2}, 1: {"slot": 0, "target": 3}})
	var info2 := {"events": events, "hps": e.hp_list(), "turn": e.turn,
		"over": e.over, "result": e.result, "deadline": 45.0}
	view.on_update(info2)
	await create_timer(float(events.size()) * 0.9 + 1.2).timeout
	if not e.over:
		_check(not view._busy, "turno 2: terminada la reproduccion no esta ocupada")
		_check(view._counting, "turno 2: el temporizador cuenta")
		_check(view._turn == 2, "turno 2: el numero de turno avanza (es %d)" % view._turn)
		_check(view._moves_grid.get_child_count() == 4, "turno 2: 4 botones de movimiento (hay %d)" % view._moves_grid.get_child_count())

	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
