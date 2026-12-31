extends Node
## Escena raiz. Alterna entre el menu y el mundo segun el estado de la sesion.

var _menu: Menu
var _world: World


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)   # evita que Android apague la pantalla (y pause la red) en plena partida
	Net.session_started.connect(_on_session_started)
	Net.session_failed.connect(_on_session_failed)
	Net.session_ended.connect(_on_session_ended)
	_show_menu("")


func _show_menu(message: String) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
	_world = null
	if not is_instance_valid(_menu):
		_menu = Menu.new()
		add_child(_menu)
	_menu.set_status(message)


func _on_session_started(_is_host: bool) -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null
	_world = World.new()
	add_child(_world)
	if Moderator.wanted:                  # MODERADOR
		_world.add_child(Moderator.new())  # MODERADOR


func _on_session_failed(reason: String) -> void:
	_show_menu(reason)


func _on_session_ended(reason: String) -> void:
	_show_menu(reason)
