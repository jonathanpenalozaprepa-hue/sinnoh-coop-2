extends Node
## Autoload "Game". Estado del mundo compartido.
## Todas las RPC viven aqui para que la ruta (/root/Game) sea identica en todos los dispositivos.
##
## Servidor (el anfitrion en H0): simula, valida las entradas y emite instantaneas.
## Clientes: envian solo su INTENCION (direccion) y pintan lo que dice el servidor.

signal roster_changed
signal snapshot_received(snap: Dictionary)

const TILE := MapData.TILE
const STEP_TIME := 0.20           # segundos por casilla
const SNAPSHOT_HZ := 20.0

# --- Estado replicado (todos los dispositivos) ---
var roster: Dictionary = {}        # peer_id -> {"name": String, "color": int}
var last_snapshot: Dictionary = {} # peer_id -> [x, y, face_x, face_y, moving]

# --- Estado solo del servidor ---
var _players: Dictionary = {}
var _snap_accum := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.session_started.connect(_on_session_started)
	Net.session_ended.connect(_on_session_ended)
	Net.session_failed.connect(_on_session_failed)


# ---------------------------------------------------------------- API para la vista

func send_input(dir: Vector2i) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_apply_input(1, dir)
	else:
		_s_input.rpc_id(1, dir)


func partner_connected() -> bool:
	return roster.size() >= 2


# ---------------------------------------------------------------- sesion

func _on_session_started(is_host: bool) -> void:
	_reset()
	if is_host:
		_server_add_player(1)


func _on_session_ended(_reason: String) -> void:
	_reset()


func _on_session_failed(_reason: String) -> void:
	_reset()


func _reset() -> void:
	_players.clear()
	roster = {}
	last_snapshot = {}
	_snap_accum = 0.0


func _on_peer_connected(id: int) -> void:
	if Net.active and multiplayer.is_server():
		_server_add_player(id)


func _on_peer_disconnected(id: int) -> void:
	if Net.active and multiplayer.is_server() and _players.has(id):
		_players.erase(id)
		_server_broadcast_roster()


# ---------------------------------------------------------------- servidor

func _server_add_player(id: int) -> void:
	var spawn := _free_spawn()
	_players[id] = {
		"tile": spawn,
		"from": spawn,
		"to": spawn,
		"t": 0.0,
		"moving": false,
		"facing": Vector2i.DOWN,
		"input": Vector2i.ZERO,
		"pos": Vector2(spawn * TILE),
		"name": "Anfitrion" if id == 1 else "Invitado",
		"color": 0 if id == 1 else 1,
	}
	_server_broadcast_roster()


func _free_spawn() -> Vector2i:
	for s in MapData.SPAWNS:
		if not _tile_taken(s, -1):
			return s
	return MapData.SPAWNS[0]


func _server_broadcast_roster() -> void:
	var r := {}
	for id in _players:
		var p: Dictionary = _players[id]
		r[id] = {"name": p["name"], "color": p["color"]}
	_c_roster.rpc(r)


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	for id in _players:
		_server_step_player(id, delta)
	_snap_accum += delta
	if _snap_accum >= 1.0 / SNAPSHOT_HZ:
		_snap_accum = 0.0
		_c_snapshot.rpc(_build_snapshot())


func _server_step_player(id: int, delta: float) -> void:
	var p: Dictionary = _players[id]
	var carry := 0.0
	if p["moving"]:
		var t: float = p["t"] + delta / STEP_TIME
		if t < 1.0:
			p["t"] = t
			var a: Vector2i = p["from"]
			var b: Vector2i = p["to"]
			p["pos"] = Vector2(a * TILE).lerp(Vector2(b * TILE), t)
			return
		carry = minf(t - 1.0, 0.99)
		var dest: Vector2i = p["to"]
		p["tile"] = dest
		p["moving"] = false
		p["pos"] = Vector2(dest * TILE)
	var dir: Vector2i = p["input"]
	if dir == Vector2i.ZERO:
		return
	p["facing"] = dir
	var here: Vector2i = p["tile"]
	var target := here + dir
	if MapData.is_walkable(target) and not _tile_taken(target, id):
		p["from"] = here
		p["to"] = target
		p["t"] = carry
		p["moving"] = true
		p["pos"] = Vector2(here * TILE).lerp(Vector2(target * TILE), carry)


func _tile_taken(tile: Vector2i, ignore_id: int) -> bool:
	for id in _players:
		if id == ignore_id:
			continue
		var p: Dictionary = _players[id]
		if p["tile"] == tile:
			return true
		if p["moving"] and p["to"] == tile:
			return true
	return false


func _build_snapshot() -> Dictionary:
	var snap := {}
	for id in _players:
		var p: Dictionary = _players[id]
		var pos: Vector2 = p["pos"]
		var f: Vector2i = p["facing"]
		snap[id] = [pos.x, pos.y, f.x, f.y, p["moving"]]
	return snap


func _apply_input(id: int, dir: Vector2i) -> void:
	if not _players.has(id):
		return
	# Validacion: solo se aceptan direcciones cardinales o cero.
	var valid := [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if not valid.has(dir):
		return
	var p: Dictionary = _players[id]
	p["input"] = dir


# ---------------------------------------------------------------- RPC

@rpc("any_peer", "call_remote", "reliable")
func _s_input(dir: Vector2i) -> void:
	if not multiplayer.is_server():
		return
	_apply_input(multiplayer.get_remote_sender_id(), dir)


@rpc("authority", "call_local", "reliable")
func _c_roster(data: Dictionary) -> void:
	roster = data
	roster_changed.emit()


@rpc("authority", "call_local", "unreliable_ordered")
func _c_snapshot(snap: Dictionary) -> void:
	last_snapshot = snap
	snapshot_received.emit(snap)
