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
signal battle_paused(message: String, seconds: float)   # el companero se cayo: el combate espera
signal battle_resumed(info: Dictionary)                 # el companero volvio
signal saved(ok: bool)                                  # el anfitrion guardo la partida
signal dialog_received(speaker: String, text: String, face: Vector2i, npc_index: int)   # leer un cartel o hablar con un NPC
signal story_changed                                    # cambio el paso, las marcas o el estado de la escena
signal scene_say(seq: int, speaker: String, text: String)   # dialogo de una escena: hay que confirmarlo al cerrarlo
signal scene_fx(fx_name: String, text: String, sec: float)  # efecto de una escena (temblor, destello, titulo, fundido)
signal scene_pick_open(picks: Array)                    # abrir la pantalla de eleccion de inicial
signal scene_pick_state(picks: Array)                   # alguien eligio
signal scene_pick_close
signal scene_pick_denied(reason: String)
signal scene_reset                                      # cerrar dialogos y pantallas de la escena (pausa o reanudacion)
signal gate_wait_changed(waiting: bool)                 # estoy en una zona esperando al companero

const TILE := MapData.TILE
const STEP_TIME := 0.20           # segundos por casilla
const SNAPSHOT_HZ := 20.0
const ENCOUNTER_CHANCE := 0.10    # probabilidad por casilla de hierba alta pisada
const GRACE_STEPS := 4            # casillas de hierba sin encuentro tras un combate
const TURN_SECONDS := 45.0        # tiempo para elegir; al agotarse el servidor elige por ti
const EVENT_SECONDS := 0.9        # debe coincidir con BattleView.EVENT_SECONDS
const SAVE_EVERY_SEC := 30.0      # autoguardado (solo si algo cambio)
const PAUSE_SECONDS := 60.0       # cuanto espera un combate a que el companero vuelva
const HELLO_TIMEOUT_MS := 6000    # quien se conecta y no se identifica en este tiempo es expulsado
const RESUME_RETRY_SEC := 0.5     # cada cuanto se intenta reanudar una escena pausada

# --- Estado replicado (todos los dispositivos) ---
var roster: Dictionary = {}        # peer_id -> {"name": String, "color": int}
var last_snapshot: Dictionary = {} # peer_id -> [x, y, face_x, face_y, moving]
var in_battle := false             # replicado: hay un combate en curso
var my_combatant := -1             # replicado: indice de mi criatura en el combate (0 = anfitrion, 1 = invitado)
var world_name := ""               # replicado: nombre del mundo
var world_stats: Dictionary = {}   # replicado: {"battles", "wins", "losses"}
var story_step := 0                # replicado: paso de la historia (StoryData)
var story_flags: Dictionary = {}   # replicado: marcas visuales de la escena (aves, maletin...)
var scene_active := false          # replicado: hay una escena en marcha (los controles estan bloqueados)
var scene_paused := false          # replicado: la escena esta en pausa porque el companero se cayo
var story_picks: Array = ["", ""]  # replicado: iniciales elegidos en la pantalla de eleccion
var gate_waiting := false          # solo mio: estoy en una zona de la historia esperando al companero

## Lo fija el menu (pantalla de mundos) justo antes de llamar a Net.host().
var pending_world: Dictionary = {}

# --- Estado solo del servidor ---
var _players: Dictionary = {}
var _snap_accum := 0.0
var _battle: BattleEngine = null
var _battle_peers: Dictionary = {} # indice de combatiente (0/1) -> peer_id
var _choices: Dictionary = {}      # indice de combatiente -> {"slot", "target"}
var _battle_deadline_ms := 0
var _grace_steps := 0
var _encounter_rng := RandomNumberGenerator.new()
var _world: Dictionary = {}         # mundo guardado (solo el servidor lo tiene)
var _slot_of_peer: Dictionary = {}  # peer_id -> hueco (0 anfitrion, 1 invitado)
var _pending_hello: Dictionary = {} # peer_id -> limite (ms) para identificarse
var _battle_paused := false
var _pause_end_ms := 0
var _autosave_accum := 0.0
var _dirty := false
var _director := StoryDirector.new()   # solo el servidor: ejecuta las escenas de la historia
const VERSION := "v0.8.1"
const RESEND_SEC := 2.0

var _last_say: Dictionary = {}           # ultimo dialogo de escena enviado (para repetirlo si no llego)
var _resend_wait := RESEND_SEC
var _story_battle := false             # el combate en curso es de la historia
var _gate_sent: Dictionary = {}        # peer -> ultimo estado "esperando" enviado
var _resume_wait := 0.0
## Solo para pruebas: si es valido, recibe (peer, metodo, argumentos) en vez de enviar por la red a los companeros.
var _net_sink: Callable = Callable()


func _ready() -> void:
	_encounter_rng.randomize()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.session_started.connect(_on_session_started)
	Net.session_ended.connect(_on_session_ended)
	Net.session_failed.connect(_on_session_failed)
	Net.reconnected.connect(_send_hello)


func _notification(what: int) -> void:
	# Android puede cerrar la app en segundo plano sin avisar: se guarda en cuanto pasa a segundo plano.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not _world.is_empty():
			_save_now()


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


## Mi hueco en el mundo (0 = anfitrion, 1 = invitado); -1 si aun no me han asignado uno.
func my_slot() -> int:
	var me := multiplayer.get_unique_id()
	if roster.has(me):
		return int((roster[me] as Dictionary).get("slot", -1))
	return -1


## Elegir el aspecto del protagonista (0 = chico, 1 = chica). Solo vale una vez; el servidor lo valida y lo guarda.
func choose_body(body: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_choose_body(1, body)
	else:
		_s_choose_body.rpc_id(1, body)


## Boton A: leer el cartel o hablar con el personaje que tengo delante. El servidor decide.
func request_interact() -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_interact(1)
	else:
		_s_interact.rpc_id(1)


## Guardado manual (solo el anfitrion guarda; en el invitado no hace nada).
func request_save() -> void:
	if Net.active and multiplayer.is_server() and not _world.is_empty():
		_save_now()


## Boton de prueba: pide al servidor iniciar un combate ahora mismo.
func request_test_battle() -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_start_battle()
	else:
		_s_request_test_battle.rpc_id(1)


## Los dos jugadores ya tienen al menos un Pokemon (hasta entonces no hay combates).
func has_teams() -> bool:
	if roster.size() < 2:
		return false
	for id in roster:
		if ((roster[id] as Dictionary).get("team", []) as Array).is_empty():
			return false
	return true


## Cerre el dialogo `seq` de una escena: el servidor espera a que los dos lo cierren.
func scene_ack(seq: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_scene_ack(1, seq)
	else:
		_s_scene_ack.rpc_id(1, seq)


## Elijo mi Pokemon inicial en la pantalla de eleccion. El servidor decide si vale.
func submit_pick(species: String) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_pick(1, species)
	else:
		_s_pick.rpc_id(1, species)


## Cerre la pantalla del combate. Una escena de la historia espera a que los dos la cierren.
func notify_battle_closed() -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_battle_closed(1)
	else:
		_s_battle_closed.rpc_id(1)


# ---------------------------------------------------------------- sesion

func _on_session_started(is_host: bool) -> void:
	_reset()
	if is_host:
		_world = pending_world
		pending_world = {}
		if _world.is_empty():
			_world = WorldSave.new_world("Mi mundo")
		WorldSave.claim_host_slot(_world, PlayerIdentity.get_id(), PlayerIdentity.saved_name())
		_director.load_state(WorldSave.story(_world))
		_server_add_player(1, 0)
		_save_now()
	else:
		_send_hello()


func _on_session_ended(_reason: String) -> void:
	if not _world.is_empty():
		_save_now()
	_reset()


## El invitado se identifica ante el servidor (tambien tras reconectar).
func _send_hello() -> void:
	if not Net.active or multiplayer.is_server():
		return
	_s_hello.rpc_id(1, PlayerIdentity.get_id(), PlayerIdentity.saved_name())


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
	world_name = ""
	world_stats = {}
	_world = {}
	_slot_of_peer = {}
	_pending_hello = {}
	_battle_paused = false
	_autosave_accum = 0.0
	_dirty = false
	_director = StoryDirector.new()
	_story_battle = false
	_last_say = {}
	_resend_wait = RESEND_SEC
	_gate_sent = {}
	_resume_wait = 0.0
	story_step = 0
	story_flags = {}
	scene_active = false
	scene_paused = false
	story_picks = ["", ""]
	gate_waiting = false


func _on_peer_connected(id: int) -> void:
	if Net.active and multiplayer.is_server():
		# Aun no es jugador: debe identificarse con _s_hello antes de aparecer en el mundo.
		_pending_hello[id] = Time.get_ticks_msec() + HELLO_TIMEOUT_MS


func _on_peer_disconnected(id: int) -> void:
	_pending_hello.erase(id)
	if not (Net.active and multiplayer.is_server()) or not _players.has(id):
		return
	var idx := _battle_idx_of_peer(id)
	_server_remove_player(id)
	_gate_sent.erase(id)
	_director.interrupt()      # si hay una escena (salvo un combate, que se pausa solo) queda en pausa
	_story_broadcast()
	if _director.paused:
		_send_all("_c_scene_reset", [])
	if _battle != null and not _battle.over and idx >= 0:
		# No se cancela el combate: espera a que el companero vuelva con el mismo personaje.
		_battle_paused = true
		_pause_end_ms = Time.get_ticks_msec() + int(PAUSE_SECONDS * 1000.0)
		_c_battle_pause.rpc("Tu compañero perdió la conexión.\nEsperando a que vuelva…", PAUSE_SECONDS)


# ---------------------------------------------------------------- servidor

func _server_add_player(id: int, slot: int) -> void:
	var map_id := WorldSave.slot_map(_world, slot)
	var avoid := Vector2i(-1, -1)
	for other in _players:
		var op: Dictionary = _players[other]
		if other != id and str(op["map"]) == map_id:
			avoid = op["tile"]
	var spawn := WorldSave.slot_tile(_world, slot, avoid)
	var slot_data: Dictionary = (_world["slots"] as Array)[slot]
	_players[id] = {
		"map": map_id,
		"tile": spawn,
		"from": spawn,
		"to": spawn,
		"t": 0.0,
		"moving": false,
		"facing": WorldSave.slot_facing(_world, slot),
		"input": Vector2i.ZERO,
		"pos": Vector2(spawn * TILE),
		"name": str(slot_data["name"]),
		"color": slot,
		"slot": slot,
	}
	_slot_of_peer[id] = slot
	_dirty = true
	_server_broadcast_roster()
	_story_broadcast()


## Quita al jugador del mundo y guarda donde se quedo (su hueco sigue siendo suyo).
func _server_remove_player(id: int) -> void:
	_save_player_position(id)
	_players.erase(id)
	_slot_of_peer.erase(id)
	_server_broadcast_roster()
	_save_now()


func _save_player_position(id: int) -> void:
	if not _players.has(id) or _world.is_empty():
		return
	var p: Dictionary = _players[id]
	WorldSave.set_slot_position(_world, int(p["slot"]), str(p["map"]), p["tile"], p["facing"])


func _save_now() -> bool:
	if _world.is_empty():
		return false
	for id in _players:
		_save_player_position(id)
	var ok := SaveStore.save_world(_world)
	_dirty = not ok
	saved.emit(ok)
	return ok


func _battle_idx_of_peer(peer: int) -> int:
	for k in _battle_peers:
		if int(_battle_peers[k]) == peer:
			return int(k)
	return -1


func _server_broadcast_roster() -> void:
	var r := {}
	var slots: Array = _world["slots"]
	for id in _players:
		var p: Dictionary = _players[id]
		var slot := int(p["slot"])
		r[id] = {"name": p["name"], "color": slot, "slot": slot, "team": (slots[slot] as Dictionary)["team"],
			"body": int((slots[slot] as Dictionary).get("body", -1))}
	_c_roster.rpc(r, str(_world.get("name", "")), _world.get("stats", {}))


func _server_refuse(peer: int, message: String) -> void:
	_c_join_refused.rpc_id(peer, message)
	get_tree().create_timer(0.6).timeout.connect(_kick.bind(peer))


func _kick(peer: int) -> void:
	var mp := multiplayer.multiplayer_peer
	if mp != null and not (mp is OfflineMultiplayerPeer) and multiplayer.get_peers().has(peer):
		mp.disconnect_peer(peer)


## El invitado se identifica. Aqui se decide si entra, con que personaje, y si retoma un combate.
func _server_hello(peer: int, player_id: String, player_name: String) -> void:
	_pending_hello.erase(peer)
	if _players.has(peer) or _world.is_empty():
		return
	var pid := player_id.to_lower()
	if not WorldSave.valid_id(pid):
		_server_refuse(peer, "Identificador de jugador no válido.")
		return
	var slot := WorldSave.claim_guest_slot(_world, pid, player_name)
	if slot < 0:
		_server_refuse(peer, "Este mundo ya tiene otro compañero. El anfitrión puede liberar su lugar desde la pantalla de Mundos.")
		return
	# Si el mismo jugador aun figura conectado por una conexion vieja (aun no detectada como caida), se reemplaza.
	for other in _slot_of_peer.keys():
		if int(_slot_of_peer[other]) == slot and other != peer:
			_save_player_position(other)
			_players.erase(other)
			_slot_of_peer.erase(other)
			_gate_sent.erase(other)
			_director.interrupt()    # lo que el jugador viejo no llego a confirmar se repite desde el ultimo punto
			_kick(other)
	_server_add_player(peer, slot)
	_save_now()
	_server_resume_battle_for(peer, slot)


func _server_resume_battle_for(peer: int, slot: int) -> void:
	if _battle == null or _battle.over:
		# Si el cliente creia seguir en un combate que ya termino, se le avisa.
		_c_battle_abort.rpc_id(peer, "El combate termino mientras no estabas.")
		return
	if not _battle_peers.has(slot):
		return
	_battle_peers[slot] = peer
	_battle_paused = false
	_battle_deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 3.0) * 1000.0)
	_c_battle_start.rpc_id(peer, {
		"mons": _battle.public_state(),
		"peers": _battle_peers,
		"deadline": TURN_SECONDS,
		"turn": _battle.turn,
		"locked": _choices.keys(),
		"resume": true,
	})
	_c_battle_resume.rpc({"deadline": TURN_SECONDS})
	if _all_choices_in():
		_resolve_battle_turn()


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var now := Time.get_ticks_msec()
	for id in _pending_hello.keys():
		if now >= int(_pending_hello[id]):
			_pending_hello.erase(id)
			_kick(id)
	if _battle == null:
		for id in _players:
			_server_step_player(id, delta)
		_story_tick(delta)
	elif _battle_paused:
		if now >= _pause_end_ms:
			_abort_battle("Tu compañero no volvió a tiempo. El combate se cancelo (no cuenta como derrota).")
	elif now >= _battle_deadline_ms:
		_battle_timeout()
	_autosave_accum += delta
	if _autosave_accum >= SAVE_EVERY_SEC:
		_autosave_accum = 0.0
		if _dirty:
			_save_now()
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
		_dirty = true
		_check_encounter(dest, str(p["map"]))
		if _battle == null and _check_door(id, p):
			carry = 0.0
	var dir: Vector2i = Vector2i.ZERO if _director.is_locked() else p["input"]
	if dir == Vector2i.ZERO:
		return
	p["facing"] = dir
	var here: Vector2i = p["tile"]
	var target := here + dir
	var map_id := str(p["map"])
	var here_map := MapData.get_map(map_id)
	if here_map.is_walkable(target, _ctx()) and not _tile_taken(target, id, map_id):
		p["from"] = here
		p["to"] = target
		p["t"] = carry
		p["moving"] = true
		p["pos"] = Vector2(here * TILE).lerp(Vector2(target * TILE), carry)


## Puerta: al terminar un paso sobre una casilla de puerta, el jugador pasa a otro mapa.
## Cada jugador tiene su propio mapa: uno puede estar dentro de una casa y el otro fuera.
## Devuelve true si cambio de mapa.
func _check_door(id: int, p: Dictionary) -> bool:
	var m := MapData.get_map(str(p["map"]))
	var door: Dictionary = m.door_at(p["tile"])
	if door.is_empty():
		return false
	if int(door.get("blocked_until", -1)) >= _director.step:
		return false          # puerta cerrada por la historia (p. ej. el laboratorio antes de la escena): aqui se espera
	var dest_id := str(door["map"])
	if not MapData.is_valid_id(dest_id):
		return false
	var want: Vector2i = door["tile"]
	var dest := _free_tile_near(dest_id, want, id)
	if dest.x < 0:
		return false          # no hay sitio libre al otro lado: la puerta no se abre por ahora
	var f: Vector2i = door["facing"]
	p["map"] = dest_id
	p["tile"] = dest
	p["from"] = dest
	p["to"] = dest
	p["t"] = 0.0
	p["moving"] = false
	p["pos"] = Vector2(dest * TILE)
	p["facing"] = f
	_dirty = true
	return true


## La casilla pedida o una vecina libre (por si el companero ya esta justo ahi). (-1, -1) si no hay.
func _free_tile_near(map_id: String, tile: Vector2i, ignore_id: int) -> Vector2i:
	var m := MapData.get_map(map_id)
	var options: Array = [tile, tile + Vector2i.UP, tile + Vector2i.DOWN, tile + Vector2i.LEFT, tile + Vector2i.RIGHT]
	for o in options:
		var c: Vector2i = o
		if m.is_walkable(c, _ctx()) and m.door_at(c).is_empty() and not _tile_taken(c, ignore_id, map_id):
			return c
	return Vector2i(-1, -1)


func _tile_taken(tile: Vector2i, ignore_id: int, map_id: String) -> bool:
	for id in _players:
		if id == ignore_id:
			continue
		var p: Dictionary = _players[id]
		if str(p["map"]) != map_id:
			continue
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
		snap[id] = [pos.x, pos.y, f.x, f.y, p["moving"], MapData.index_of(str(p["map"]))]
	return snap


func _apply_input(id: int, dir: Vector2i) -> void:
	if not _players.has(id):
		return
	# Validacion: solo se aceptan direcciones cardinales o cero.
	var valid := [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if not valid.has(dir):
		return
	var p: Dictionary = _players[id]
	p["input"] = Vector2i.ZERO if (_battle != null or _director.is_locked()) else dir


# ---------------------------------------------------------------- combate (servidor)

func _check_encounter(dest: Vector2i, map_id: String) -> void:
	if _battle != null or _players.size() < 2 or _world.is_empty() or _director.is_locked():
		return
	var m := MapData.get_map(map_id)
	if m.tile_at(dest) != "," or m.encounters.is_empty():
		return
	if not (WorldSave.has_team(_world, 0) and WorldSave.has_team(_world, 1)):
		return      # sin Pokemon no hay combates
	if _grace_steps > 0:
		_grace_steps -= 1
		return
	if _encounter_rng.randf() < ENCOUNTER_CHANCE:
		_start_battle(map_id)


## Combate salvaje de dos contra dos. Los rivales salen de la tabla de encuentros del mapa `map_id`
## (si no se indica, el del anfitrion); sin tabla, Starly nivel 2 a 4.
func _start_battle(map_id: String = "") -> void:
	if _battle != null or _players.size() < 2 or _world.is_empty() or _director.is_locked():
		return
	if not (WorldSave.has_team(_world, 0) and WorldSave.has_team(_world, 1)):
		return
	# El combatiente 0 es el hueco 0 (anfitrion) y el 1 el hueco 1 (invitado).
	_battle_peers = {}
	for id in _players:
		_battle_peers[int(_slot_of_peer[id])] = id
	if _battle_peers.size() < 2:
		_battle_peers = {}
		return
	if map_id == "":
		map_id = str((_players[_battle_peers[0]] as Dictionary)["map"])
	var m := MapData.get_map(map_id)
	var team: Array = [WorldSave.lead_spec(_world, 0), WorldSave.lead_spec(_world, 1)]
	var enemies: Array = []
	for n in 2:
		var e := m.pick_encounter(_encounter_rng.randf(), _encounter_rng.randf())
		if e.is_empty():
			e = {"species": "starly", "level": _encounter_rng.randi_range(2, 4)}
		enemies.append(e)
	_begin_battle(team, enemies, false)


## Crea el combate y avisa a los dos. `story`: combate de la historia (los jugadores no pueden perder).
## Antes hay que rellenar _battle_peers.
func _begin_battle(team: Array, enemies: Array, story: bool) -> void:
	_story_battle = story
	_battle = BattleEngine.new()
	_battle.setup(_encounter_rng.randi(), team, enemies, {"protect_players": story})
	_battle_paused = false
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
	var idx := _battle_idx_of_peer(peer)
	if idx < 0 or _choices.has(idx):
		return
	if not _battle.valid_action(idx, slot, target):
		return
	_choices[idx] = {"slot": slot, "target": target}
	_c_battle_locked.rpc(idx)
	# Con el companero desconectado la eleccion queda guardada, pero el turno no se resuelve hasta que vuelva.
	if _all_choices_in() and not _battle_paused:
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
		var won := str(_battle.result) == "win"
		var was_story := _story_battle
		WorldSave.record_battle(_world, won)
		_battle = null
		_battle_peers = {}
		_story_battle = false
		_grace_steps = GRACE_STEPS
		_dirty = true
		_save_now()
		_server_broadcast_roster()
		if was_story:
			_director.battle_ended(won)     # la escena sigue cuando los dos cierren la pantalla del combate


func _abort_battle(reason: String) -> void:
	var was_story := _story_battle
	_story_battle = false
	_battle_paused = false
	_battle = null
	_battle_peers = {}
	_choices = {}
	_grace_steps = GRACE_STEPS
	_c_battle_abort.rpc(reason)
	if was_story:
		_director.battle_aborted()      # la escena queda en pausa y repite el combate cuando vuelvan los dos
		_story_broadcast()
		_send_all("_c_scene_reset", [])


func _server_choose_body(peer: int, body: int) -> void:
	if _world.is_empty() or not _players.has(peer):
		return
	var slot := int((_players[peer] as Dictionary)["slot"])
	if WorldSave.set_slot_body(_world, slot, body):
		_dirty = true
		_save_now()
		_server_broadcast_roster()


# ---------------------------------------------------------------- interaccion (servidor)

func _dialog_names(peer: int) -> Dictionary:
	var slots: Array = _world["slots"]
	var mine := int(_slot_of_peer.get(peer, 0))
	return {
		"jugador": str((slots[mine] as Dictionary)["name"]),
		"companero": str((slots[1 - mine] as Dictionary)["name"]),
		"anfitrion": str((slots[0] as Dictionary)["name"]),
		"invitado": str((slots[1] as Dictionary)["name"]),
		"pick_host": _species_label(str(_director.picks[0])),
		"pick_guest": _species_label(str(_director.picks[1])),
		"twin_dante": _species_label(str(_director.twins.get("dante", ""))),
		"twin_dalia": _species_label(str(_director.twins.get("dalia", ""))),
	}


func _species_label(id: String) -> String:
	return BattleData.species_name(id) if BattleData.has_species(id) else "un Pokémon"


func _server_interact(peer: int) -> void:
	if _world.is_empty() or not _players.has(peer) or _battle != null or _director.is_locked():
		return
	var p: Dictionary = _players[peer]
	if p["moving"]:
		return
	var m := MapData.get_map(str(p["map"]))
	var here: Vector2i = p["tile"]
	var facing: Vector2i = p["facing"]
	var target := here + facing
	var names := _dialog_names(peer)
	if m.signs.has(target):
		_send_dialog(peer, "", MapDef.fill_text(str(m.signs[target]), names), Vector2i.ZERO, -1)
		return
	var ni := m.npc_index_at(target, _ctx())
	if ni >= 0:
		var n: Dictionary = m.npcs[ni]
		var text := m.npc_text(ni, _director.step)
		if text != "":
			_send_dialog(peer, str(n["name"]), MapDef.fill_text(text, _dialog_names(peer)), -facing, ni)


func _send_dialog(peer: int, speaker: String, text: String, face: Vector2i, npc_index: int) -> void:
	if peer == multiplayer.get_unique_id():
		dialog_received.emit(speaker, text, face, npc_index)
	else:
		_c_dialog.rpc_id(peer, speaker, text, face, npc_index)


# ---------------------------------------------------------------- historia (servidor)

## Contexto de la historia para los mapas: paso actual y marcas visibles.
func _ctx() -> Dictionary:
	return {"step": _director.step, "flags": _director.flags}


func _slots_present() -> Array:
	var out: Array = []
	for id in _players:
		out.append(int((_players[id] as Dictionary)["slot"]))
	out.sort()
	return out


func _both_present() -> bool:
	return _players.size() >= 2 and _slots_present() == [0, 1]


## Los dos ya eligieron chico o chica (las escenas no empiezan antes: cada uno estaria en una pantalla de eleccion).
func _bodies_chosen() -> bool:
	return WorldSave.slot_body(_world, 0) >= 0 and WorldSave.slot_body(_world, 1) >= 0


## Manda a los jugadores el estado de la historia: paso, marcas, si hay escena y si esta en pausa.
func _story_broadcast() -> void:
	if _world.is_empty() or not (Net.active and multiplayer.is_server()):
		return
	_send_all("_c_story_state", [_director.step, _director.flags.duplicate(), _director.is_locked(),
		_director.paused, _director.picks.duplicate()])


## Cada fotograma sin combate: temporizadores de la escena, reanudacion tras una pausa, inicio de escenas
## nuevas y aviso de "esperando a tu companero" en las zonas de espera.
func _story_tick(delta: float) -> void:
	if _world.is_empty():
		return
	var both := _both_present()
	if _director.running:
		if _director.paused:
			_resume_wait -= delta
			if _resume_wait <= 0.0:
				_resume_wait = RESUME_RETRY_SEC
				if both:
					_story_exec(_director.resume([0, 1]))
		else:
			_story_exec(_director.tick(delta))
			_story_resend(delta)
	elif both:
		_story_try_start()
	_gate_update()


func _story_try_start() -> void:
	var trig := StoryData.trigger_for(_director.step)
	var kind := str(trig.get("kind", "none"))
	if kind == "none" or not _bodies_chosen():
		return
	if kind == "gate" and not _gate_ready(str(trig["scene"])):
		return
	_story_exec(_director.start(str(trig["scene"]), [0, 1]))


## El jugador `p` esta sobre una casilla de la zona de espera de este paso (para la escena indicada).
func _on_gate(p: Dictionary, scene_name: String) -> bool:
	var z := MapData.get_map(str(p["map"])).zone_at(p["tile"], _director.step)
	return not z.is_empty() and str(z["event"]) == scene_name


## Los dos estan quietos sobre casillas de la zona, en el mismo mapa.
func _gate_ready(scene_name: String) -> bool:
	var map_id := ""
	for id in _players:
		var p: Dictionary = _players[id]
		if p["moving"] or not _on_gate(p, scene_name):
			return false
		if map_id == "":
			map_id = str(p["map"])
		elif map_id != str(p["map"]):
			return false
	return map_id != ""


## Avisa a cada jugador si esta esperando en una zona de la historia a que llegue su companero.
func _gate_update() -> void:
	var trig := StoryData.trigger_for(_director.step)
	var gate := str(trig.get("kind", "")) == "gate" and not _director.running
	for id in _players.keys():
		var p: Dictionary = _players[id]
		var waiting: bool = gate and not bool(p["moving"]) and _on_gate(p, str(trig["scene"]))
		if bool(_gate_sent.get(id, false)) != waiting:
			_gate_sent[id] = waiting
			_send(int(id), "_c_gate_wait", [waiting])


## Ejecuta las ordenes que devolvio el director.
func _story_exec(cmds: Array) -> void:
	if cmds.is_empty():
		return
	if _director.is_locked():
		for id in _players:      # la escena empieza con los controles quietos
			(_players[id] as Dictionary)["input"] = Vector2i.ZERO
	_story_broadcast()           # paso y marcas ya estan al dia en el director; se envian antes que lo demas
	for c in cmds:
		var cmd: Dictionary = c
		match str(cmd["cmd"]):
			"say":
				_story_say(cmd)
			"tp":
				_story_tp(cmd)
			"fx":
				_send_all("_c_scene_fx", [str(cmd["name"]), str(cmd["text"]), float(cmd["sec"])])
			"pick_open":
				_send_all("_c_pick_open", [cmd["picks"]])
			"pick_state":
				_send_all("_c_pick_state", [cmd["picks"]])
			"pick_close":
				_send_all("_c_pick_close", [])
			"give":
				if WorldSave.give_starters(_world, cmd["picks"], cmd["twins"]):
					_dirty = true
					_server_broadcast_roster()
			"battle":
				_story_battle_start(str(cmd["kind"]))
			"step":
				WorldSave.set_story_step(_world, int(cmd["step"]))
				_dirty = true
				_save_now()      # el paso es lo unico que se guarda de la historia: aqui se fija el progreso
	_story_broadcast()


## Si un dialogo o la eleccion no aparecio en algun telefono, se vuelve a mandar hasta que responda.
func _story_resend(delta: float) -> void:
	_resend_wait -= delta
	if _resend_wait > 0.0:
		return
	_resend_wait = RESEND_SEC
	if _director.wait_kind == "ack" and not _last_say.is_empty():
		_story_broadcast()
		_story_say(_last_say)
	elif _director.wait_kind == "pick":
		_story_broadcast()
		_send_all("_c_pick_open", [_director.picks.duplicate()])


func _story_say(cmd: Dictionary) -> void:
	_last_say = cmd
	_resend_wait = RESEND_SEC
	var whos: Array = cmd["who"]
	var texts: Array = cmd["texts"]
	for id in _players.keys():
		var slot := int((_players[id] as Dictionary)["slot"])
		if not _director.owes_ack(slot):
			continue
		var text := MapDef.fill_text(str(texts[slot]), _dialog_names(int(id)))
		_send(int(id), "_c_scene_say", [int(cmd["seq"]), str(whos[slot]), text])


## Teletransporta a cada jugador (con fundido) a la casilla de su hueco; si dos caen en la misma, la segunda se desplaza.
func _story_tp(cmd: Dictionary) -> void:
	var maps: Array = cmd["maps"]
	var tiles: Array = cmd["tiles"]
	var faces: Array = cmd["faces"]
	_send_all("_c_scene_fx", ["fade", "", float(cmd.get("sec", 0.7))])
	var reserved: Array = []
	for id in _players:
		var p: Dictionary = _players[id]
		var slot := int(p["slot"])
		var map_id := str(maps[slot])
		if not MapData.is_valid_id(map_id):
			continue
		var t: Array = tiles[slot]
		var dest := _scene_tile(map_id, Vector2i(int(t[0]), int(t[1])), reserved)
		reserved.append("%s:%d,%d" % [map_id, dest.x, dest.y])
		p["map"] = map_id
		p["tile"] = dest
		p["from"] = dest
		p["to"] = dest
		p["t"] = 0.0
		p["moving"] = false
		p["input"] = Vector2i.ZERO
		p["pos"] = Vector2(dest * TILE)
		p["facing"] = MapDef.facing_from_text(str(faces[slot]))
	_dirty = true


## La casilla pedida (o una vecina libre) para colocar a alguien durante una escena.
func _scene_tile(map_id: String, want: Vector2i, reserved: Array) -> Vector2i:
	var m := MapData.get_map(map_id)
	for o in [want, want + Vector2i.UP, want + Vector2i.DOWN, want + Vector2i.LEFT, want + Vector2i.RIGHT]:
		var c: Vector2i = o
		if m.is_walkable(c, _ctx()) and m.door_at(c).is_empty() and not reserved.has("%s:%d,%d" % [map_id, c.x, c.y]):
			return c
	return want


## Combate de la historia: los dos iniciales contra dos Starly nivel 2. Los jugadores no pueden perder.
func _story_battle_start(_kind: String) -> void:
	_battle_peers = {}
	for id in _players:
		_battle_peers[int(_slot_of_peer[id])] = id
	var team: Array = [WorldSave.lead_spec(_world, 0), WorldSave.lead_spec(_world, 1)]
	if _battle != null or _battle_peers.size() < 2 or (team[0] as Dictionary).is_empty() or (team[1] as Dictionary).is_empty():
		# No deberia pasar (la escena entrega los iniciales antes). Se da por ganado para no dejar la historia atascada.
		push_warning("Combate de la historia sin condiciones: se omite.")
		_battle_peers = {}
		_director.battle_ended(true)
		var a: Array = _director.battle_closed(0)
		var b: Array = _director.battle_closed(1)
		_story_exec(a + b)
		return
	var starly := {"species": "starly", "level": StoryData.STARLY_LEVEL}
	_begin_battle(team, [starly.duplicate(), starly.duplicate()], true)


func _server_scene_ack(peer: int, seq: int) -> void:
	if not _slot_of_peer.has(peer):
		return
	_story_exec(_director.ack(int(_slot_of_peer[peer]), seq))


func _server_pick(peer: int, species: String) -> void:
	if not _slot_of_peer.has(peer):
		return
	var res := _director.pick(int(_slot_of_peer[peer]), species)
	if bool(res["ok"]):
		_story_exec(res["cmds"])
	else:
		_send(peer, "_c_pick_denied", [str(res["reason"])])


func _server_battle_closed(peer: int) -> void:
	if not _slot_of_peer.has(peer):
		return
	_story_exec(_director.battle_closed(int(_slot_of_peer[peer])))


## Manda un RPC a un jugador. El anfitrion (yo) lo ejecuta directo; en pruebas `_net_sink` recibe lo de los demas.
func _send(peer: int, method: String, args: Array) -> void:
	if peer == multiplayer.get_unique_id():
		callv(method, args)
	elif _net_sink.is_valid():
		_net_sink.call(peer, method, args)
	else:
		callv("rpc_id", [peer, method] + args)


func _send_all(method: String, args: Array) -> void:
	for id in _players.keys():
		_send(int(id), method, args)


# ---------------------------------------------------------------- RPC

@rpc("any_peer", "call_remote", "reliable")
func _s_choose_body(body: int) -> void:
	if not multiplayer.is_server():
		return
	_server_choose_body(multiplayer.get_remote_sender_id(), body)


@rpc("any_peer", "call_remote", "reliable")
func _s_interact() -> void:
	if not multiplayer.is_server():
		return
	_server_interact(multiplayer.get_remote_sender_id())


@rpc("authority", "call_remote", "reliable")
func _c_dialog(speaker: String, text: String, face: Vector2i, npc_index: int) -> void:
	dialog_received.emit(speaker, text.left(1200), face, npc_index)


@rpc("any_peer", "call_remote", "reliable")
func _s_input(dir: Vector2i) -> void:
	if not multiplayer.is_server():
		return
	_apply_input(multiplayer.get_remote_sender_id(), dir)


@rpc("any_peer", "call_remote", "reliable")
func _s_hello(player_id: String, player_name: String) -> void:
	if not multiplayer.is_server():
		return
	_server_hello(multiplayer.get_remote_sender_id(), player_id.left(64), player_name.left(40))


@rpc("authority", "call_remote", "reliable")
func _c_join_refused(message: String) -> void:
	Net.leave(message)


@rpc("authority", "call_local", "reliable")
func _c_roster(data: Dictionary, wname: String, stats: Dictionary) -> void:
	roster = data
	world_name = wname
	world_stats = stats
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


@rpc("authority", "call_local", "reliable")
func _c_battle_pause(message: String, seconds: float) -> void:
	battle_paused.emit(message, seconds)


@rpc("authority", "call_local", "reliable")
func _c_battle_resume(info: Dictionary) -> void:
	battle_resumed.emit(info)


# --- historia: servidor -> jugadores

@rpc("authority", "call_remote", "reliable")
func _c_story_state(step: int, flags: Dictionary, active: bool, paused: bool, picks: Array) -> void:
	story_step = clampi(step, 0, StoryData.NEVER)
	story_flags = flags
	scene_active = active
	scene_paused = paused and active
	story_picks = picks if picks.size() == 2 else ["", ""]
	story_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _c_scene_say(seq: int, speaker: String, text: String) -> void:
	scene_say.emit(seq, speaker.left(60), text.left(1200))


@rpc("authority", "call_remote", "reliable")
func _c_scene_fx(fx_name: String, text: String, sec: float) -> void:
	scene_fx.emit(fx_name.left(16), text.left(200), clampf(sec, 0.0, 10.0))


@rpc("authority", "call_remote", "reliable")
func _c_pick_open(picks: Array) -> void:
	story_picks = picks if picks.size() == 2 else ["", ""]
	scene_pick_open.emit(story_picks)


@rpc("authority", "call_remote", "reliable")
func _c_pick_state(picks: Array) -> void:
	story_picks = picks if picks.size() == 2 else ["", ""]
	scene_pick_state.emit(story_picks)


@rpc("authority", "call_remote", "reliable")
func _c_pick_close() -> void:
	scene_pick_close.emit()


@rpc("authority", "call_remote", "reliable")
func _c_pick_denied(reason: String) -> void:
	scene_pick_denied.emit(reason.left(24))


@rpc("authority", "call_remote", "reliable")
func _c_scene_reset() -> void:
	scene_reset.emit()


@rpc("authority", "call_remote", "reliable")
func _c_gate_wait(waiting: bool) -> void:
	if gate_waiting != waiting:
		gate_waiting = waiting
		gate_wait_changed.emit(waiting)


# --- historia: jugadores -> servidor

@rpc("any_peer", "call_remote", "reliable")
func _s_scene_ack(seq: int) -> void:
	if not multiplayer.is_server():
		return
	_server_scene_ack(multiplayer.get_remote_sender_id(), seq)


@rpc("any_peer", "call_remote", "reliable")
func _s_pick(species: String) -> void:
	if not multiplayer.is_server():
		return
	_server_pick(multiplayer.get_remote_sender_id(), species.left(32))


@rpc("any_peer", "call_remote", "reliable")
func _s_battle_closed() -> void:
	if not multiplayer.is_server():
		return
	_server_battle_closed(multiplayer.get_remote_sender_id())
