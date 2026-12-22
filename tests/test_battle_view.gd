extends Node
## Prueba de humo de la pantalla de combate (BattleView) con el motor real: iniciales contra Starly.
## Reproduce el fallo del primer turno bloqueado: en el turno 1 debe haber temporizador y los botones deben responder.
## Se ejecuta como ESCENA (la vista usa el autoload Game, que no existe con "-s"):
##   godot --headless --path . res://tests/test_battle_view.tscn

const EngineScript = preload("res://scripts/battle/battle_engine.gd")

var _fails := 0
var _checks := 0
var _done := false


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _ready() -> void:
	# Si algo se queda esperando, la prueba falla en vez de colgarse.
	get_tree().create_timer(60.0).timeout.connect(_watchdog)
	_run()


func _watchdog() -> void:
	if _done:
		return
	print("FALLO: la prueba no termino en 60 segundos")
	get_tree().quit(1)


func _run() -> void:
	var e = EngineScript.new()
	e.setup(11, [{"species": "turtwig", "level": 5}, {"species": "piplup", "level": 5}],
		[{"species": "starly", "level": 2}, {"species": "starly", "level": 2}], {"protect_players": true})
	var state: Array = e.public_state()
	var my_moves: int = (state[0]["moves"] as Array).size()
	_check(my_moves >= 2, "el inicial tiene al menos 2 movimientos (%d)" % my_moves)
	var info := {"mons": state, "peers": {0: 1, 1: 2}, "deadline": 45.0}

	var view := BattleView.new()
	view.setup(info, 0)
	add_child(view)
	await get_tree().process_frame
	await get_tree().process_frame

	# --- turno 1 (el que se bloqueaba)
	_check(not view._busy, "turno 1: la vista NO debe empezar ocupada")
	_check(view._counting, "turno 1: el temporizador debe estar contando")
	_check(view._moves_grid.get_child_count() == my_moves, "turno 1: un boton por movimiento (hay %d, esperaba %d)" % [view._moves_grid.get_child_count(), my_moves])
	view._on_move_pressed(0)                       # movimiento de un objetivo -> pide rival
	_check(view._pending_slot == 0, "turno 1: al pulsar un ataque se guarda el movimiento")
	_check(view._target_box.get_child_count() >= 3, "turno 1: aparecen los botones de objetivo (%d)" % view._target_box.get_child_count())
	view._submit(0, 2)
	_check(view._chosen, "turno 1: la eleccion queda enviada")

	# --- respuesta del servidor y turno 2
	var events: Array = e.resolve_turn({0: {"slot": 0, "target": 2}, 1: {"slot": 0, "target": 3}, 2: e.ai_action(2), 3: e.ai_action(3)})
	var info2 := {"events": events, "hps": e.hp_list(), "turn": e.turn,
		"over": e.over, "result": e.result, "deadline": 45.0}
	view.on_update(info2)
	await get_tree().create_timer(float(events.size()) * 0.9 + 1.5).timeout
	if not e.over:
		_check(not view._busy, "turno 2: terminada la reproduccion no esta ocupada")
		_check(view._counting, "turno 2: el temporizador cuenta")
		_check(view._turn == 2, "turno 2: el numero de turno avanza (es %d)" % view._turn)
		_check(view._moves_grid.get_child_count() == my_moves, "turno 2: un boton por movimiento (hay %d)" % view._moves_grid.get_child_count())
	else:
		_check(view._over, "la vista sabe que el combate termino")

	_done = true
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
