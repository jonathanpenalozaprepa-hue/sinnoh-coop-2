extends Node
## Autoload "Net". Capa fina sobre ENet (UDP).
## Solo crea/une/cierra la sesion y avisa de los cambios. No contiene logica de juego.

signal session_started(is_host: bool)
signal session_failed(reason: String)
signal session_ended(reason: String)
signal reconnecting(attempt: int, max_attempts: int)   # el invitado perdio la conexion y esta reintentando
signal reconnected                                      # el reintento tuvo exito (el mundo sigue abierto)

const DEFAULT_PORT := 7777
# 1 invitado + 1 hueco extra para su reconexion mientras el servidor aun no detecta la caida de la conexion vieja.
# Game rechaza (en el saludo) a cualquiera que no sea el companero de este mundo.
const MAX_CLIENTS := 2
const JOIN_TIMEOUT_SEC := 8.0
const RETRY_EVERY_SEC := 3.0
const MAX_RETRIES := 30           # unos 90 s

var active := false               # true cuando hay una sesion establecida
var is_host := false
var _joining := false
var _reconnecting := false
var _retry_token := 0
var last_address := ""
var last_port := DEFAULT_PORT


func _ready() -> void:
	multiplayer.peer_connected.connect(_relax_timeout)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int = DEFAULT_PORT) -> void:
	_close_peer()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		session_failed.emit("No se pudo abrir el puerto %d (codigo %d). ¿Hay otra partida abierta en este dispositivo?" % [port, err])
		return
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = true
	session_started.emit(true)


func join(address: String, port: int = DEFAULT_PORT) -> void:
	address = address.strip_edges()
	if address.is_empty():
		session_failed.emit("Escribe la IP del anfitrion.")
		return
	_close_peer()
	_reconnecting = false
	last_address = address
	last_port = port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		session_failed.emit("No se pudo iniciar la conexion (codigo %d). Revisa la IP." % err)
		return
	multiplayer.multiplayer_peer = peer
	_joining = true
	get_tree().create_timer(JOIN_TIMEOUT_SEC).timeout.connect(_on_join_timeout.bind(peer))


func leave(reason: String = "") -> void:
	_reconnecting = false
	_retry_token += 1
	_close_peer()
	session_ended.emit(reason)


func local_ips() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


## Da mas margen a ENet antes de dar por perdido al otro dispositivo (pantalla que se apaga, VPN, etc.).
func _relax_timeout(id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var pp := mp.get_peer(id)
	if pp != null:
		pp.set_timeout(32, 15000, 60000)


func _close_peer() -> void:
	var p := multiplayer.multiplayer_peer
	if p != null and not (p is OfflineMultiplayerPeer):
		p.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	is_host = false
	_joining = false


func _fail(reason: String) -> void:
	_close_peer()
	session_failed.emit(reason)


func _on_join_timeout(peer: ENetMultiplayerPeer) -> void:
	if _joining and multiplayer.multiplayer_peer == peer:
		_fail("Tiempo de espera agotado. Comprueba la IP, que ambos esten en la misma Wi-Fi y que el anfitrion ya haya creado la partida.")


func _on_connected_to_server() -> void:
	_joining = false
	active = true
	is_host = false
	if _reconnecting:
		_reconnecting = false
		_retry_token += 1
		reconnected.emit()
	else:
		session_started.emit(false)


func _on_connection_failed() -> void:
	if _reconnecting:
		return   # el temporizador de reintentos se encarga
	_fail.call_deferred("No se pudo conectar con el anfitrion.")


func _on_server_disconnected() -> void:
	if is_host or last_address.is_empty():
		leave.call_deferred("Se perdio la conexion con el anfitrion.")
		return
	_start_reconnect.call_deferred()


## El invitado no abandona el mundo al perder la señal: reintenta durante ~90 s.
func _start_reconnect() -> void:
	if _reconnecting:
		return
	_reconnecting = true
	active = false
	_retry_token += 1
	_try_reconnect(0, _retry_token)


func _try_reconnect(attempt: int, token: int) -> void:
	if not _reconnecting or token != _retry_token:
		return
	if attempt >= MAX_RETRIES:
		leave("No se pudo volver con el anfitrion. Tu progreso esta guardado en su dispositivo.")
		return
	var p := multiplayer.multiplayer_peer
	if p != null and not (p is OfflineMultiplayerPeer):
		p.close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(last_address, last_port)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		_joining = true
	reconnecting.emit(attempt + 1, MAX_RETRIES)
	get_tree().create_timer(RETRY_EVERY_SEC).timeout.connect(_try_reconnect.bind(attempt + 1, token))
