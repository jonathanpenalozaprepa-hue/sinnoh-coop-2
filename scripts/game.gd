extends Node
## Autoload "Game". Estado del mundo compartido.
## Todas las RPC viven aqui para que la ruta (/root/Game) sea identica en todos los dispositivos.
##
## Servidor (el anfitrion en H0): simula, valida las entradas y emite instantaneas.
## Clientes: envian solo su INTENCION (direccion) y pintan lo que dice el servidor.

signal roster_changed
signal snapshot_received(snap: Dictionary)
signal battle_started(info: Dictionary)
signal battle_updated(info: Dictionary)
signal battle_locked(idx: int)
signal battle_aborted(reason: String)

const TILE := MapData.TILE
const STEP_TIME := 0.20           # segundos por casilla
const SNAPSHOT_HZ := 20.0
const ENCOUNTER_CHANCE := 0.10    # probabilidad por casilla de hierba alta pisada
const GRACE_STEPS := 4            # casillas de hierba sin encuentro tras un combate
const TURN_SECONDS := 45.0        # tiempo para elegir; al agotarse el servidor elige por ti
const EVENT_SECONDS := 0.9        # debe coincidir con BattleView.EVENT_SECONDS
const PLAYER_TEAM := [
	{"species": "brasin", "level": 12},
	{"species": "gotan", "level": 12},
]

# --- Estado replicado (todos los dispositivos) ---
var roster: Dictionary = {}        # peer_id -> {"name": String, "color": int}
var last_snapshot: Dictionary = {} # peer_id -> [x, y, face_x, face_y, moving]
var in_battle := false             # replicado: hay un combate en curso
var my_combatant := -1             # replicado: indice de mi criatura en el combate (0 = anfitrion, 1 = invitado)

# --- Estado solo del servidor ---
var _players: Dictionary = {}
var _snap_accum := 0.0
var _battle: BattleEngine = null
var _battle_peers: Dictionary = {} # indice de combatiente (0/1) -> peer_id
var _choices: Dictionary = {}      # indice de combatiente -> {"slot", "target"}
var _battle_deadline_ms := 0
var _grace_steps := 0
var _encounter_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_encounter_rng.randomize()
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


## Eleccion del jugador local en el combate. El servidor la valida.
func submit_battle_choice(slot: int, target: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_receive_choice(1, slot, target)
	else:
		_s_battle_choice.rpc_id(1, slot, target)


## Boton de prueba: pide al servidor iniciar un combate ahora mismo.
func request_test_battle() -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_start_battle()
	else:
		_s_request_test_battle.rpc_id(1)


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
	_battle = null
	_battle_peers = {}
	_choices = {}
	_grace_steps = 0
	in_battle = false
	my_combatant = -1


func _on_peer_connected(id: int) -> void:
	if Net.active and multiplayer.is_server():
		_server_add_player(id)


func _on_peer_disconnected(id: int) -> void:
	if Net.active and multiplayer.is_server() and _players.has(id):
		if _battle != null:
			_abort_battle("Tu companero se desconecto. El combate se cancelo.")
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
	if _battle == null:
		for id in _players:
			_server_step_player(id, delta)
	elif Time.get_ticks_msec() >= _battle_deadline_ms:
		_battle_timeout()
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
		_check_encounter(dest)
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
	p["input"] = Vector2i.ZERO if _battle != null else dir


# ---------------------------------------------------------------- combate (servidor)

func _check_encounter(dest: Vector2i) -> void:
	if _battle != null or _players.size() < 2:
		return
	if MapData.tile_at(dest) != ",":
		return
	if _grace_steps > 0:
		_grace_steps -= 1
		return
	if _encounter_rng.randf() < ENCOUNTER_CHANCE:
		_start_battle()


func _start_battle() -> void:
	if _battle != null or _players.size() < 2:
		return
	var ids: Array = _players.keys()
	ids.sort()
	_battle_peers = {0: ids[0], 1: ids[1]}
	var pool: Array = BattleData.species_ids()
	var enemies: Array = []
	for n in 2:
		enemies.append({
			"species": pool[_encounter_rng.randi_range(0, pool.size() - 1)],
			"level": _encounter_rng.randi_range(10, 13),
		})
	_battle = BattleEngine.new()
	_battle.setup(_encounter_rng.randi(), PLAYER_TEAM, enemies)
	_choices = {}
	for id in _players:
		var p: Dictionary = _players[id]
		p["input"] = Vector2i.ZERO
	_battle_deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 3.0) * 1000.0)
	_c_battle_start.rpc({
		"mons": _battle.public_state(),
		"peers": _battle_peers,
		"deadline": TURN_SECONDS,
	})


func _server_receive_choice(peer: int, slot: int, target: int) -> void:
	if _battle == null or _battle.over:
		return
	var idx := -1
	for k in _battle_peers:
		if int(_battle_peers[k]) == peer:
			idx = int(k)
	if idx < 0 or _choices.has(idx):
		return
	if not _battle.valid_action(idx, slot, target):
		return
	_choices[idx] = {"slot": slot, "target": target}
	_c_battle_locked.rpc(idx)
	if _all_choices_in():
		_resolve_battle_turn()


func _all_choices_in() -> bool:
	for k in _battle_peers:
		var idx := int(k)
		if _battle.hp_of(idx) > 0 and not _choices.has(idx):
			return false
	return true


func _battle_timeout() -> void:
	for k in _battle_peers:
		var idx := int(k)
		if _battle.hp_of(idx) > 0 and not _choices.has(idx):
			_choices[idx] = _battle.ai_action(idx)
	_resolve_battle_turn()


func _resolve_battle_turn() -> void:
	var events: Array = _battle.resolve_turn(_choices)
	_choices = {}
	var is_over: bool = _battle.over
	var info := {
		"events": events,
		"hps": _battle.hp_list(),
		"turn": _battle.turn,
		"over": is_over,
		"result": _battle.result,
		"deadline": TURN_SECONDS,
	}
	_battle_deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 2.0 + events.size() * EVENT_SECONDS) * 1000.0)
	_c_battle_update.rpc(info)
	if is_over:
		_battle = null
		_battle_peers = {}
		_grace_steps = GRACE_STEPS


func _abort_battle(reason: String) -> void:
	_battle = null
	_battle_peers = {}
	_choices = {}
	_grace_steps = GRACE_STEPS
	_c_battle_abort.rpc(reason)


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


@rpc("any_peer", "call_remote", "reliable")
func _s_battle_choice(slot: int, target: int) -> void:
	if not multiplayer.is_server():
		return
	_server_receive_choice(multiplayer.get_remote_sender_id(), slot, target)


@rpc("any_peer", "call_remote", "reliable")
func _s_request_test_battle() -> void:
	if not multiplayer.is_server():
		return
	_start_battle()


@rpc("authority", "call_local", "reliable")
func _c_battle_start(info: Dictionary) -> void:
	in_battle = true
	my_combatant = -1
	var me := multiplayer.get_unique_id()
	var peers: Dictionary = info["peers"]
	for k in peers:
		if int(peers[k]) == me:
			my_combatant = int(k)
	battle_started.emit(info)


@rpc("authority", "call_local", "reliable")
func _c_battle_update(info: Dictionary) -> void:
	if bool(info["over"]):
		in_battle = false
	battle_updated.emit(info)


@rpc("authority", "call_local", "reliable")
func _c_battle_locked(idx: int) -> void:
	battle_locked.emit(idx)


@rpc("authority", "call_local", "reliable")
func _c_battle_abort(reason: String) -> void:
	in_battle = false
	battle_aborted.emit(reason)
