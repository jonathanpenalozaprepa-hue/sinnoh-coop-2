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
signal player_menu(partner: String)                     # pulse A mirando a mi companero
signal follow_changed                                   # alguien empezo o dejo de seguir
signal notice(text: String)
signal shop_open
signal pc_open
signal duel_offer(partner: String, doubles: bool)            # el companero me reta
signal trade_updated(state: Dictionary)                      # intercambio con el companero; {} = cerrar

const TILE := MapData.TILE
const STEP_TIME := 0.20           # segundos por casilla
const RUN_STEP_TIME := 0.14        # con las zapatillas para correr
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
var follower := 0                  # replicado: peer que va detras de su companero (0 = nadie)

## Lo fija el menu (pantalla de mundos) justo antes de llamar a Net.host().
var pending_world: Dictionary = {}

# --- Estado solo del servidor ---
var _players: Dictionary = {}
var _snap_accum := 0.0
## Un combate en curso. Sin seguirse, cada jugador puede tener el suyo a la vez.
class Session:
	var engine: BattleEngine
	var peers: Dictionary = {}     # puesto en el campo (0/1) -> peer_id
	var choices: Dictionary = {}   # puesto -> {"slot", "target"}
	var deadline_ms := 0
	var paused := false
	var pause_end_ms := 0
	var story := false
	var trainer := ""
	var pvp := false              # duelo: choices va por combatiente (0..3)
	var xp_goal := 0              # nivel que deben alcanzar al vencer a todos los rivales (0: formula normal)
	var grown: Dictionary = {}    # "hueco:indice" -> subio de nivel (para evolucionar al terminar)

var _sessions: Array = []
var _duel: Dictionary = {}      # reto pendiente: {"from": peer, "doubles": bool}
var _trade: Dictionary = {}     # intercambio abierto: peer -> {"index": int, "ok": bool}
var _ignored: Dictionary = {}    # "hueco:entrenador" -> no reta hasta salir de su vista (tras perder)
# Atajos al primer combate (pruebas y escenas de la historia).
var _battle: BattleEngine:
	get: return null if _sessions.is_empty() else (_sessions[0] as Session).engine
var _battle_peers: Dictionary:
	get: return {} if _sessions.is_empty() else (_sessions[0] as Session).peers
var _choices: Dictionary:
	get: return {} if _sessions.is_empty() else (_sessions[0] as Session).choices
var _battle_paused: bool:
	get: return not _sessions.is_empty() and (_sessions[0] as Session).paused
var _story_battle: bool:
	get: return not _sessions.is_empty() and (_sessions[0] as Session).story
var _grace_steps := 0
var _encounter_rng := RandomNumberGenerator.new()
var _world: Dictionary = {}         # mundo guardado (solo el servidor lo tiene)
var _slot_of_peer: Dictionary = {}  # peer_id -> hueco (0 anfitrion, 1 invitado)
var _pending_hello: Dictionary = {} # peer_id -> limite (ms) para identificarse
var _autosave_accum := 0.0
var _dirty := false
var _director := StoryDirector.new()   # solo el servidor: ejecuta las escenas de la historia
const VERSION := "v0.33"
const CLOCK_SYNC_SEC := 5.0

var clock := DayClock.START           # minutos del juego; lo manda el anfitrion
var _clock_wait := 0.0
const RESEND_SEC := 2.0

var _last_say: Dictionary = {}           # ultimo dialogo de escena enviado (para repetirlo si no llego)
var _resend_wait := RESEND_SEC
var _twin_losses := 0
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
		clock = float(_world.get("clock", DayClock.START))
		_clock_wait = 0.0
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
	_sessions = []
	_trade = {}
	_duel = {}
	_ignored = {}
	follower = 0
	_grace_steps = 0
	in_battle = false
	my_combatant = -1
	world_name = ""
	world_stats = {}
	_world = {}
	_slot_of_peer = {}
	_pending_hello = {}
	_autosave_accum = 0.0
	_dirty = false
	_director = StoryDirector.new()
	_twin_losses = 0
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
	var session := _session_of_peer(id)
	_cancel_trade("Intercambio cancelado.")
	_duel = {}
	if session != null and session.pvp:      # un duelo no se reanuda
		_sessions.erase(session)
		_send_session_except(session, id, "_c_battle_abort", ["Se perdió la conexión. Duelo cancelado."])
		session = null
	_set_follower(0)
	_server_remove_player(id)
	_gate_sent.erase(id)
	_director.interrupt()      # si hay una escena (salvo un combate, que se pausa solo) queda en pausa
	_story_broadcast()
	if _director.paused:
		_send_all("_c_scene_reset", [])
	if session != null:
		# No se cancela el combate: espera a que el companero vuelva con el mismo personaje.
		session.paused = true
		session.pause_end_ms = Time.get_ticks_msec() + int(PAUSE_SECONDS * 1000.0)
		_send_session(session, "_c_battle_pause", ["Tu compañero perdió la conexión.\nEsperando a que vuelva…", PAUSE_SECONDS])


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
	_send(id, "_c_follow", [follower])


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


func _session_of_peer(peer: int) -> Session:
	for x in _sessions:
		if (x as Session).peers.values().has(peer):
			return x
	return null


## Manda un RPC a los jugadores de un combate que sigan conectados.
func _send_session(x: Session, method: String, args: Array) -> void:
	for k in x.peers:
		if _players.has(x.peers[k]):
			_send(int(x.peers[k]), method, args)


func _server_broadcast_roster() -> void:
	if not _world.is_empty():
		WorldSave.ensure_traits(_world)
	_clock_wait = 0.0             # el que acaba de entrar recibe la hora enseguida
	var r := {}
	var slots: Array = _world["slots"]
	for id in _players:
		var p: Dictionary = _players[id]
		var slot := int(p["slot"])
		r[id] = {"name": p["name"], "color": slot, "slot": slot, "team": (slots[slot] as Dictionary)["team"],
			"body": int((slots[slot] as Dictionary).get("body", -1)), "taken": (slots[slot] as Dictionary).get("taken", []),
			"steps": int((slots[slot] as Dictionary).get("steps", 0)), "boxes": (slots[slot] as Dictionary).get("boxes", []), "balls": WorldSave.balls(_world, slot),
			"badge": WorldSave.has_beaten(_world, slot, "gym_roco"), "money": WorldSave.money(_world, slot),
			"bag": (slots[slot] as Dictionary).get("bag", {}), "keys": (slots[slot] as Dictionary).get("keys", []),
			"seen": (slots[slot] as Dictionary).get("seen", []), "caught": (slots[slot] as Dictionary).get("caught", [])}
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
	var session: Session = null
	for x in _sessions:
		if (x as Session).peers.has(slot):
			session = x
	if session == null:
		# Si el cliente creia seguir en un combate que ya termino, se le avisa.
		_send(peer, "_c_battle_abort", ["El combate termino mientras no estabas."])
		return
	session.peers[slot] = peer
	session.paused = false
	session.deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 3.0) * 1000.0)
	_send(peer, "_c_battle_start", [{
		"mons": session.engine.public_state(),
		"peers": session.peers,
		"deadline": TURN_SECONDS,
		"turn": session.engine.turn,
		"locked": session.choices.keys(),
		"resume": true,
		"wild": session.engine.wild,
		"balls": _usable_balls(session),
		"trainer": _trainer_intro(session.trainer),
	}])
	_send_session(session, "_c_battle_resume", [{"deadline": TURN_SECONDS}])
	if _all_choices_in(session):
		_resolve_battle_turn(session)


## El reloj solo corre dentro de una partida. Si la app queda en segundo plano no se acumula el tiempo.
func _process(delta: float) -> void:
	if not Net.active:
		return
	clock = DayClock.advance(clock, minf(delta, 0.5))
	if not multiplayer.is_server() or _world.is_empty():
		return
	_world["clock"] = clock
	_clock_wait -= delta
	if _clock_wait <= 0.0:
		_clock_wait = CLOCK_SYNC_SEC
		_dirty = true
		_send_all("_c_clock", [clock])


@rpc("authority", "call_remote", "reliable")
func _c_clock(minutes: float) -> void:
	if not multiplayer.is_server():
		clock = fposmod(minutes, DayClock.DAY)


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var now := Time.get_ticks_msec()
	for id in _pending_hello.keys():
		if now >= int(_pending_hello[id]):
			_pending_hello.erase(id)
			_kick(id)
	for id in _players:
		if _session_of_peer(id) == null:
			_server_step_player(id, delta)
	for x in _sessions.duplicate():
		var session: Session = x
		if session.paused:
			if now >= session.pause_end_ms:
				_abort_session(session, "Tu compañero no volvió a tiempo. El combate se cancelo (no cuenta como derrota).")
		elif now >= session.deadline_ms:
			_battle_timeout(session)
	if _sessions.is_empty():
		_story_tick(delta)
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
		var t: float = p["t"] + delta / (RUN_STEP_TIME if p.get("fast", false) else STEP_TIME)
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
		_count_step(id)
		if id != follower:
			if not _check_trainers(id):
				_check_encounter(dest, str(p["map"]), id)
			if _session_of_peer(id) == null and _check_door(id, p):
				carry = 0.0
				_follow_door(p)
	if id == follower:
		return            # solo se mueve cuando se mueve a quien sigue
	var dir: Vector2i = Vector2i.ZERO if _director.is_locked() else p["input"]
	if dir == Vector2i.ZERO:
		return
	p["facing"] = dir
	var here: Vector2i = p["tile"]
	var target := here + dir
	var map_id := str(p["map"])
	var here_map := MapData.get_map(map_id)
	# A quien me sigue no lo cuento como obstaculo: se aparta al avanzar yo.
	var skip: int = follower if follower != 0 and follower != id else id
	var open := here_map.is_walkable(target, _ctx()) or WorldSave.rock_broken(_world, int(_slot_of_peer[id]), map_id, target)
	if open and not _tile_taken(target, id, map_id, skip):
		_start_step(p, target, carry, bool(p.get("run", false)))
		if follower != 0 and follower != id and _players.has(follower) and _session_of_peer(follower) == null:
			_follow_step(_players[follower], p, here, carry)


func _start_step(p: Dictionary, target: Vector2i, carry: float, fast: bool) -> void:
	p["fast"] = fast
	var here: Vector2i = p["tile"]
	p["from"] = here
	p["to"] = target
	p["t"] = carry
	p["moving"] = true
	p["pos"] = Vector2(here * TILE).lerp(Vector2(target * TILE), carry)


## El seguidor ocupa la casilla que el otro acaba de dejar.
func _follow_step(f: Dictionary, leader: Dictionary, goal: Vector2i, carry: float) -> void:
	if f["moving"]:
		f["tile"] = f["to"]
		f["moving"] = false
	var at: Vector2i = f["tile"]
	var diff: Vector2i = goal - at
	if str(f["map"]) != str(leader["map"]) or absi(diff.x) + absi(diff.y) != 1:
		_place_player(f, str(leader["map"]), goal, leader["facing"])
		return
	f["facing"] = diff
	_start_step(f, goal, carry, bool(leader.get("fast", false)))


func _place_player(p: Dictionary, map_id: String, tile: Vector2i, facing: Vector2i) -> void:
	p["map"] = map_id
	p["tile"] = tile
	p["from"] = tile
	p["to"] = tile
	p["t"] = 0.0
	p["moving"] = false
	p["pos"] = Vector2(tile * TILE)
	p["facing"] = facing
	_dirty = true


## El otro cruzo una puerta: el seguidor entra con el.
func _follow_door(leader: Dictionary) -> void:
	if follower == 0 or not _players.has(follower) or _players[follower] == leader or _session_of_peer(follower) != null:
		return
	var map_id := str(leader["map"])
	var back: Vector2i = (leader["tile"] as Vector2i) - (leader["facing"] as Vector2i)
	var m := MapData.get_map(map_id)
	var spot: Vector2i = back if m.is_walkable(back, _ctx()) and m.door_at(back).is_empty() else leader["tile"]
	_place_player(_players[follower], map_id, spot, leader["facing"])


# ---------------------------------------------------------------- seguir (servidor)

func request_follow(on: bool) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_follow(1, on)
	else:
		_s_follow.rpc_id(1, on)


func _partner_of(peer: int) -> int:
	for id in _players:
		if id != peer:
			return int(id)
	return 0


func _server_follow(peer: int, on: bool) -> void:
	if not _trade.is_empty():
		return
	if not _players.has(peer):
		return
	if not on:
		if follower == peer:
			_set_follower(0)
		return
	var other := _partner_of(peer)
	if other == 0 or follower != 0 or _director.is_locked() or _session_of_peer(peer) != null or _session_of_peer(other) != null:
		return
	var p: Dictionary = _players[peer]
	var q: Dictionary = _players[other]
	var diff: Vector2i = (q["tile"] as Vector2i) - (p["tile"] as Vector2i)
	if str(p["map"]) != str(q["map"]) or absi(diff.x) + absi(diff.y) != 1:
		_send(peer, "_c_notice", ["Acércate a tu compañero para seguirlo."])
		return
	_set_follower(peer)


func _set_follower(peer: int) -> void:
	if follower == peer:
		return
	follower = peer
	if Net.active and multiplayer.is_server():
		_send_all("_c_follow", [peer])
		follow_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _s_follow(on: bool) -> void:
	if multiplayer.is_server():
		_server_follow(multiplayer.get_remote_sender_id(), on)


@rpc("authority", "call_remote", "reliable")
func _c_follow(peer: int) -> void:
	follower = peer
	follow_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _c_player_menu(partner: String) -> void:
	player_menu.emit(partner.left(40))


@rpc("authority", "call_remote", "reliable")
func _c_notice(text: String) -> void:
	notice.emit(text.left(120))


## Puerta: al terminar un paso sobre una casilla de puerta, el jugador pasa a otro mapa.
## Cada jugador tiene su propio mapa: uno puede estar dentro de una casa y el otro fuera.
## Devuelve true si cambio de mapa.
func _check_door(id: int, p: Dictionary) -> bool:
	var m := MapData.get_map(str(p["map"]))
	var door: Dictionary = m.door_at(p["tile"])
	if door.is_empty():
		return false
	if int(door.get("blocked_until", -1)) >= _director.step:
		return false
	var needed := _route_lock(str(p["map"]), str(door["map"]))
	if _director.step < needed:
		_send(id, "_c_notice", [StoryData.objective_for(_director.step)])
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


func _route_lock(from: String, to: String) -> int:
	if from == "pueblo_arena" and to == "ruta_202":
		return StoryData.CATCH
	if from == "ciudad_jubileo" and to == "ruta_203":
		return StoryData.RIVALS
	return 0


## La casilla pedida o una vecina libre (por si el companero ya esta justo ahi). (-1, -1) si no hay.
func _free_tile_near(map_id: String, tile: Vector2i, ignore_id: int) -> Vector2i:
	var m := MapData.get_map(map_id)
	var options: Array = [tile, tile + Vector2i.UP, tile + Vector2i.DOWN, tile + Vector2i.LEFT, tile + Vector2i.RIGHT]
	for o in options:
		var c: Vector2i = o
		if m.is_walkable(c, _ctx()) and m.door_at(c).is_empty() and not _tile_taken(c, ignore_id, map_id):
			return c
	return Vector2i(-1, -1)


func _tile_taken(tile: Vector2i, ignore_id: int, map_id: String, also: int = 0) -> bool:
	for id in _players:
		if id == ignore_id or id == also:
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
	if not _trade.is_empty():
		return
	if not _players.has(id):
		return
	# Validacion: solo se aceptan direcciones cardinales o cero.
	var valid := [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	if not valid.has(dir):
		return
	var p: Dictionary = _players[id]
	p["input"] = Vector2i.ZERO if (_session_of_peer(id) != null or _director.is_locked()) else dir


# ---------------------------------------------------------------- combate (servidor)

func _check_encounter(dest: Vector2i, map_id: String, peer: int = 0) -> void:
	if _players.size() < 2 or _world.is_empty() or _director.is_locked():
		return
	var solo: int = 0 if follower != 0 else peer
	if (solo == 0 and not _sessions.is_empty()) or (solo != 0 and _session_of_peer(solo) != null):
		return
	var m := MapData.get_map(map_id)
	if not m.wild_tile(dest) or m.encounters.is_empty():
		return
	for slot in ([int(_slot_of_peer[solo])] if solo != 0 else [0, 1]):
		if not WorldSave.has_team(_world, slot):
			return      # sin Pokemon no hay combates
	if _grace_steps > 0:
		_grace_steps -= 1
		return
	if _encounter_rng.randf() < ENCOUNTER_CHANCE * (0.5 if m.theme == "cueva" else 1.0):
		_start_battle(map_id, solo, true)


## Combate salvaje. `solo` = peer que combate solo (1 contra 1); 0 = los dos (2 contra 2).
## Sin tabla de encuentros, Starly nivel 2 a 4.
func _start_battle(map_id: String = "", solo: int = 0, repel_check: bool = false) -> void:
	if _players.size() < 2 or _world.is_empty() or _director.is_locked():
		return
	var peers := _peers_for(0 if follower != 0 else solo)
	if peers.is_empty():
		return
	if map_id == "":
		map_id = str((_players[peers.values()[0]] as Dictionary)["map"])
	var m := MapData.get_map(map_id)
	var enemies: Array = []
	for n in peers.size():
		var e := m.pick_encounter(_encounter_rng.randf(), _encounter_rng.randf(), DayClock.stage(clock))
		if e.is_empty():
			e = {"species": "starly", "level": _encounter_rng.randi_range(2, 4)}
		enemies.append(_with_item(e))
	if repel_check and _repelled(peers, enemies):
		return
	_begin_battle(peers, enemies, true, false)


## Combate contra un entrenador del mapa. Individual salvo que un jugador siga al otro.
func _start_trainer_battle(peer: int, id: String) -> bool:
	var team := TrainerData.team_of(id)
	if _world.is_empty() or _director.is_locked() or team.is_empty():
		return false
	var data := TrainerData.get_trainer(id)
	var double: bool = data.get("double", false)
	if double:
		var other := _partner_of(peer)
		if other == 0 or str((_players[other] as Dictionary)["map"]) != str((_players[peer] as Dictionary)["map"]):
			_send(peer, "_c_notice", ["El gimnasio se combate entre los dos: trae a tu compañero."])
			return false
	if id == "gym_roco" and _director.step < StoryData.GYM:
		_send(peer, "_c_notice", ["El líder no está. Dicen que bajó a la mina."])
		return false
	if id == "gym_roco" and not _gym_cleared():
		_send(peer, "_c_notice", ["Primero venzan a los tres entrenadores del gimnasio."])
		return false
	var peers := _peers_for(0 if double or follower != 0 else peer)
	if peers.is_empty():
		return false
	_begin_battle(peers, team, false, false, false, id)
	return true


## Ya no le queda nada que pelear a nadie de los que combatirian.
func _trainer_done(peer: int, id: String) -> bool:
	var both: bool = follower != 0 or bool(TrainerData.get_trainer(id).get("double", false))
	for p in (_players.keys() if both else [peer]):
		if not WorldSave.has_beaten(_world, int(_slot_of_peer[p]), id):
			return false
	return true


func _gym_cleared() -> bool:
	for id in ["gym_1", "gym_2", "gym_3"]:
		for slot in 2:
			if not WorldSave.has_beaten(_world, slot, id):
				return false
	return true


func _sees(m: MapDef, npc: Dictionary, target: Vector2i) -> bool:
	var at: Vector2i = npc["tile"]
	for n in int(npc["sight"]):
		at += npc["facing"] as Vector2i
		if at == target:
			return true
		if not m.is_walkable(at, _ctx()):
			return false
	return false


## El jugador acaba de dar un paso: algun entrenador lo ve?
func _check_trainers(peer: int) -> bool:
	if _world.is_empty() or _director.is_locked() or _session_of_peer(peer) != null:
		return false
	var p: Dictionary = _players[peer]
	var m := MapData.get_map(str(p["map"]))
	var slot := int(_slot_of_peer.get(peer, 0))
	for npc in m.npcs:
		if not (npc as Dictionary).has("trainer"):
			continue
		var id := str(npc["trainer"])
		var key := "%d:%s" % [slot, id]
		if not _sees(m, npc, p["tile"]):
			_ignored.erase(key)
		elif not _ignored.has(key) and not _trainer_done(peer, id):
			if _start_trainer_battle(peer, id):
				return true
			_ignored[key] = true      # no repetir el aviso en cada paso
	return false


## {puesto: peer} de quienes combaten, o {} si alguno no puede.
func _peers_for(solo: int) -> Dictionary:
	var out := {}
	var ids: Array = [solo] if solo != 0 else _players.keys()
	for id in ids:
		if not _players.has(id) or _session_of_peer(id) != null or not WorldSave.has_team(_world, int(_slot_of_peer[id])):
			return {}
		out[int(_slot_of_peer[id])] = id
	if solo == 0 and out.size() < 2:
		return {}
	return out


## Crea el combate y avisa a quienes participan. `story`: combate de la historia.
func _begin_battle(peers: Dictionary, enemies: Array, wild: bool, story: bool, protect: bool = false, trainer: String = "") -> void:
	_cancel_trade("Intercambio cancelado.")
	var session := Session.new()
	session.peers = peers
	session.story = story
	session.trainer = trainer
	session.engine = BattleEngine.new()
	var team: Array = [[], []]
	for slot in peers:
		team[slot] = WorldSave.team_specs(_world, int(slot))
		var p: Dictionary = _players[peers[slot]]
		p["input"] = Vector2i.ZERO
		if p["moving"]:
			_place_player(p, str(p["map"]), p["to"], p["facing"])
	var potions: Array = [{}, {}]
	var room: Array = [false, false]
	var here := MapData.get_map(str((_players[peers.values()[0]] as Dictionary)["map"]))
	for slot in peers:
		for id in BattleEngine.ITEM_IDS:
			potions[slot][id] = WorldSave.item_count(_world, int(slot), id)
		room[slot] = WorldSave.has_room(_world, int(slot))
		for e in enemies:
			WorldSave.add_to_list(_world, int(slot), "seen", str(e["species"]))
	session.engine.setup(_encounter_rng.randi(), team, enemies, {"items": potions, "room": room, "dark": DayClock.stage(clock) == 2 or here.theme == "cueva", "protect_players": protect, "wild": wild,
		"enemy_active": peers.size(), "smart": trainer != "", "balls": [WorldSave.balls(_world, 0), WorldSave.balls(_world, 1)]})
	session.deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 3.0) * 1000.0)
	_sessions.append(session)
	_send_session(session, "_c_battle_start", [{
		"mons": session.engine.public_state(),
		"peers": peers,
		"deadline": TURN_SECONDS,
		"wild": wild,
		"balls": _usable_balls(session),
		"trainer": _trainer_intro(trainer),
	}])


func _trainer_intro(id: String) -> String:
	var t := TrainerData.get_trainer(id)
	return "" if t.is_empty() else "%s: %s" % [str(t["name"]), str(t["intro"])]


## Balls que puede lanzar cada puesto (0 si su equipo ya esta lleno).
func _usable_balls(session: Session) -> Array:
	var out: Array = []
	for i in 2:
		out.append(int(session.engine.balls[i]) if WorldSave.has_room(_world, i) else 0)
	return out


func _server_receive_choice(peer: int, slot: int, target: int) -> void:
	var session := _session_of_peer(peer)
	if session == null or session.engine.over:
		return
	if session.pvp:
		_duel_choice(session, peer, slot, target)
		return
	var idx := int(session.peers.find_key(peer))
	if session.choices.has(idx) or not session.engine.needs_choice(idx):
		return
	if not session.engine.valid_action(idx, slot, target):
		return
	if slot == BattleEngine.BALL and int(_usable_balls(session)[idx]) <= 0:
		return
	session.choices[idx] = {"slot": slot, "target": target}
	_send_session(session, "_c_battle_locked", [idx])
	# Con el companero desconectado la eleccion queda guardada, pero el turno no se resuelve hasta que vuelva.
	if _all_choices_in(session) and not session.paused:
		_resolve_battle_turn(session)


func _all_choices_in(session: Session) -> bool:
	if session.pvp:
		for i in 4:
			if session.engine.needs_choice(i) and not session.choices.has(i):
				return false
		return true
	for k in session.peers:
		if session.engine.needs_choice(int(k)) and not session.choices.has(int(k)):
			return false
	return true


func _battle_timeout(session: Session) -> void:
	if session.pvp:
		for i in 4:
			if session.engine.needs_choice(i) and not session.choices.has(i):
				session.choices[i] = session.engine.ai_action(i)
		_resolve_duel_turn(session)
		return
	for k in session.peers:
		var idx := int(k)
		if session.engine.needs_choice(idx) and not session.choices.has(idx):
			session.choices[idx] = session.engine.ai_action(idx)
	_resolve_battle_turn(session)


func _resolve_battle_turn(session: Session) -> void:
	var engine := session.engine
	engine.on_defeat = _on_foe_down.bind(session)
	var events: Array = engine.resolve_turn(session.choices)
	engine.on_defeat = Callable()
	session.choices = {}
	var is_over: bool = engine.over
	for i in session.peers:
		WorldSave.set_balls(_world, int(i), int(engine.balls[i]))
	_write_back(session)
	for c in engine.captured:
		WorldSave.add_to_list(_world, int(c["owner"]), "caught", str(c["species"]))
		var box := WorldSave.add_caught(_world, int(c["owner"]), str(c["species"]), int(c["level"]), c)
		if box > 0:
			events.append({"t": "msg", "text": "%s fue enviado al PC (caja %d)." % [BattleData.species_name(str(c["species"])), box]})
		_dirty = true
	engine.captured = []
	if is_over and str(engine.result) == "win":
		_reward_battle(session, events)
	if is_over:
		_finish_growth(session, events, str(engine.result) == "win")
	var info := {
		"balls": _usable_balls(session),
		"events": events,
		"hps": engine.hp_list(),
		"states": engine.states(),
		"turn": engine.turn,
		"over": is_over,
		"result": engine.result,
		"deadline": TURN_SECONDS,
	}
	session.deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 2.0 + events.size() * EVENT_SECONDS) * 1000.0)
	# Si nadie tiene nada que elegir (cargas, rachas, sin Pokemon), el turno sigue al terminar los mensajes.
	if not is_over and _all_choices_in(session):
		session.deadline_ms = Time.get_ticks_msec() + int((1.0 + events.size() * EVENT_SECONDS) * 1000.0)
	_send_session(session, "_c_battle_update", [info])
	if is_over:
		var won := str(engine.result) == "win"
		if str(engine.result) != "flee":
			WorldSave.record_battle(_world, won, session.peers.keys())
		_sessions.erase(session)
		_after_battle(session, won)
		if session.trainer != "":
			for k in session.peers:
				if won:
					WorldSave.set_beaten(_world, int(k), session.trainer)
				else:
					_ignored["%d:%s" % [int(k), session.trainer]] = true
		_grace_steps = GRACE_STEPS
		_dirty = true
		_save_now()
		_server_broadcast_roster()
		if session.story:
			if not won:
				_twin_losses += 1
			_director.battle_ended(won)     # la escena sigue cuando los dos cierren la pantalla del combate


## La experiencia de cada jugador se reparte entre sus Pokemon que combatieron y siguen en pie.
func _write_back(session: Session) -> void:
	var engine := session.engine
	for slot in session.peers:
		for id in BattleEngine.ITEM_IDS:
			var used := WorldSave.item_count(_world, int(slot), id) - int((engine.items[slot] as Dictionary).get(id, 0))
			if used > 0:
				WorldSave.add_item(_world, int(slot), id, -used)
		var team: Array = WorldSave.slot_data(_world, int(slot))["team"]
		for m in [engine.mons[int(slot)]] + engine.bench[int(slot)]:
			var k := int(m.get("idx", -1))
			if k < 0 or k >= team.size():
				continue
			var saved: Dictionary = team[k]
			saved.erase("hp")
			saved.erase("status")
			saved.erase("item")
			if engine.final_item(m) != "":
				saved["item"] = engine.final_item(m)
			saved.erase("pp")
			var spent := {}
			for id in saved.get("moves", []):
				var top := WorldSave.max_pp(saved, str(id))
				var left := int((m["pp"] as Dictionary).get(id, top))
				if left < top:
					spent[id] = left
			if not spent.is_empty():
				saved["pp"] = spent
			if int(m["hp"]) < int(m["max_hp"]):
				saved["hp"] = int(m["hp"])
			if str(m["status"]) != "" and int(m["hp"]) > 0:
				saved["status"] = str(m["status"])
	_dirty = true


## Premios, y quien se quedo sin Pokemon vuelve curado a su ultimo Centro Pokemon (o a casa).
func _after_battle(session: Session, won: bool) -> void:
	for k in session.peers:
		var slot := int(k)
		var peer := int(session.peers[k])
		if session.story:
			WorldSave.heal_team(_world, slot)
			continue
		if won and session.trainer != "":
			var top := 0
			for e in TrainerData.team_of(session.trainer):
				top = maxi(top, int(e["level"]))
			WorldSave.add_money(_world, slot, top * 40)
		if WorldSave.team_down(_world, slot) and _players.has(peer):
			WorldSave.heal_team(_world, slot)
			WorldSave.add_money(_world, slot, -WorldSave.money(_world, slot) / 10)
			var data := WorldSave.slot_data(_world, slot)
			var home: String = "casa_roja" if slot == 0 else "casa_azul"
			var map_id := str(data.get("respawn", home))
			var t: Array = data.get("respawn_tile", [5, 6])
			_set_follower(0)
			_place_player(_players[peer], map_id, _free_tile_near(map_id, Vector2i(int(t[0]), int(t[1])), peer), Vector2i.UP)
			_send(peer, "_c_notice", ["Tus Pokémon se debilitaron. Volviste y ya están curados."])
	if session.trainer == "gym_roco" and won and _director.step == StoryData.GYM:
		_director.step = StoryData.BADGE
		WorldSave.set_story_step(_world, StoryData.BADGE)
		_story_broadcast()


## La experiencia se reparte en el momento en que cae (o se atrapa) cada rival, entre los Pokemon de
## cada jugador que combatieron y siguen en pie.
func _on_foe_down(foe: Dictionary, session: Session) -> void:
	var engine := session.engine
	var total := int((BattleData.SPECIES[str(foe["species"])] as Dictionary)["exp"]) * int(foe["level"]) / 7
	if session.trainer != "":
		total = total * 3 / 2
	if session.xp_goal > 0:
		var from := StoryData.STARTER_LEVEL
		total = maxi(total, (session.xp_goal * session.xp_goal * session.xp_goal - from * from * from + 1) / 2)
	for i in session.peers:
		var fought := engine.participants(int(i))
		for k in fought:
			_battle_xp(session, int(i), int(k), maxi(1, total / fought.size()))
		# Repartir Exp: quien lo lleva se queda con la mitad.
		var team: Array = WorldSave.slot_data(_world, int(i))["team"]
		for k in team.size():
			var holder: Dictionary = team[k]
			if str(holder.get("item", "")) == "exp_share" and int(holder.get("hp", 1)) > 0 and not fought.has(k):
				_battle_xp(session, int(i), k, maxi(1, total / 2))


func _battle_xp(session: Session, slot: int, index: int, amount: int) -> void:
	var mon: Dictionary = WorldSave.slot_data(_world, slot)["team"][index]
	var level := int(mon["level"])
	var texts := WorldSave.grant_xp(_world, slot, amount, index, DayClock.stage(clock) == 2, true)
	if texts.is_empty():
		return
	var key := "%d:%d" % [slot, index]
	session.grown[key] = bool(session.grown.get(key, false)) or int(mon["level"]) > level
	for text in texts:
		session.engine._msg("%s: %s" % [str((_world["slots"][slot] as Dictionary)["name"]), text])
	if int(mon["level"]) > level:
		session.engine.level_up(slot, index, int(mon["level"]), mon.get("moves", []))


func _finish_growth(session: Session, events: Array, won: bool) -> void:
	for key in session.grown:
		var slot := int((key as String).get_slice(":", 0))
		var index := int((key as String).get_slice(":", 1))
		for text in WorldSave.after_battle_growth(_world, slot, index, bool(session.grown[key]), won, DayClock.stage(clock) == 2):
			events.append({"t": "msg", "text": "%s: %s" % [str((_world["slots"][slot] as Dictionary)["name"]), text]})
	session.grown = {}


## Hasta que Serbal entrega la Pokedex no hay forma de conseguir Poke Balls.
func _has_pokedex(slot: int) -> bool:
	return (WorldSave.slot_data(_world, slot).get("keys", []) as Array).has("pokedex")


func _reward_battle(session: Session, events: Array) -> void:
	if session.trainer == "gym_roco":
		events.append({"t": "msg", "text": "¡Reciben la Medalla Lignito!"})
	for i in session.peers:
		for k in session.engine.participants(int(i)):
			var mon: Dictionary = WorldSave.slot_data(_world, int(i))["team"][int(k)]
			if BattleData.ability_of(str(mon["species"]), int(mon.get("ab", 0))) == "pickup" and _encounter_rng.randi_range(1, 10) == 1:
				var found: String = ["potion", "antidote", "repel", "escape_rope", "ball"][_encounter_rng.randi_range(0, 4)]
				WorldSave.add_item(_world, int(i), found, 1)
				events.append({"t": "msg", "text": "%s encontró %s." % [BattleData.species_name(str(mon["species"])), ItemData.item_name(found)]})
		if session.engine.wild and _has_pokedex(int(i)) and WorldSave.balls(_world, i) < WorldSave.MIN_BALLS:
			WorldSave.set_balls(_world, i, WorldSave.balls(_world, i) + 1)


func request_set_lead(index: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_set_lead(1, index)
	else:
		_s_set_lead.rpc_id(1, index)


func _server_set_lead(peer: int, index: int) -> void:
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null or _director.is_locked():
		return
	if WorldSave.set_lead(_world, int((_players[peer] as Dictionary)["slot"]), index):
		_dirty = true
		_save_now()
		_server_broadcast_roster()


@rpc("any_peer", "call_remote", "reliable")
func _s_set_lead(index: int) -> void:
	if multiplayer.is_server():
		_server_set_lead(multiplayer.get_remote_sender_id(), index)


func _abort_battle(reason: String) -> void:
	if not _sessions.is_empty():
		_abort_session(_sessions[0], reason)


func _abort_session(session: Session, reason: String) -> void:
	_sessions.erase(session)
	_finish_growth(session, [], false)
	for k in session.peers:
		if session.trainer != "":
			_ignored["%d:%s" % [int(k), session.trainer]] = true
	_grace_steps = GRACE_STEPS
	_send_session(session, "_c_battle_abort", [reason])
	if session.story:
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
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null or _director.is_locked():
		return
	var p: Dictionary = _players[peer]
	if p["moving"]:
		return
	var m := MapData.get_map(str(p["map"]))
	var here: Vector2i = p["tile"]
	var facing: Vector2i = p["facing"]
	var target := here + facing
	var names := _dialog_names(peer)
	var other := _partner_of(peer)
	if other != 0 and str((_players[other] as Dictionary)["map"]) == str(p["map"]) and (_players[other] as Dictionary)["tile"] == target:
		if follower == 0 and _session_of_peer(other) == null:
			_send(peer, "_c_player_menu", [str((_players[other] as Dictionary)["name"])])
		return
	if m.signs.has(target):
		_send_dialog(peer, "", MapDef.fill_text(str(m.signs[target]), names), Vector2i.ZERO, -1)
		return
	var ni := m.npc_index_at(target, _ctx())
	if ni < 0 and m.tile_at(target) == "C":
		ni = m.npc_index_at(target + facing, _ctx())      # atender a traves del mostrador
	if ni >= 0:
		var n: Dictionary = m.npcs[ni]
		if n.has("trainer") and not _trainer_done(peer, str(n["trainer"])) and _start_trainer_battle(peer, str(n["trainer"])):
			return
		var slot := int(_slot_of_peer[peer])
		if _try_trade(peer, m.id, str(n["name"]), -facing, ni) or _try_gift(peer, m.id, str(n["name"]), -facing, ni):
			return
		if str(n["name"]).begins_with("Enfermera") or str(n["name"]) == "Mamá" or str(n["name"]) == "Papá":
			_server_heal(peer, m.id)
			_send_dialog(peer, str(n["name"]), "¡Listo! Tus Pokémon están como nuevos.", -facing, ni)
			return
		if str(n["sprite"]) == "pc":
			_send(peer, "_c_pc_open", [])
			return
		if str(n["name"]) == "Felicidad" and m.id == "tv_jubileo":
			_lottery(peer, -facing, ni)
			return
		if str(n["name"]) == "Dependiente":
			_send(peer, "_c_shop_open", [])
			return
		var text := m.npc_text(ni, _director.step)
		if _director.step == StoryData.POKETCH and m.id == "ciudad_jubileo" and StoryData.COUPON_NPCS.has(str(n["name"])):
			WorldSave.add_to_list(_world, slot, "coupons", str(n["name"]))
			_dirty = true
			text = "Toma tu cupón.\nLlevas %d de %d." % [(WorldSave.slot_data(_world, slot)["coupons"] as Array).size(), StoryData.COUPON_NPCS.size()]
		if text != "":
			_send_dialog(peer, str(n["name"]), MapDef.fill_text(text, _dialog_names(peer)), -facing, ni)
		return
	if _try_rock(peer, m.id, target):
		return
	if not _try_pickup(peer, m.id, target):
		_try_pickup(peer, m.id, here)


func _server_heal(peer: int, map_id: String) -> void:
	var slot := int(_slot_of_peer[peer])
	var p: Dictionary = _players[peer]
	var data := WorldSave.slot_data(_world, slot)
	WorldSave.heal_team(_world, slot)
	data["respawn"] = map_id
	data["respawn_tile"] = [(p["tile"] as Vector2i).x, (p["tile"] as Vector2i).y]
	_dirty = true
	_server_broadcast_roster()


# ---------------------------------------------------------------- correr, ataques y PC

func request_run(on: bool) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_run(1, on)
	else:
		_s_run.rpc_id(1, on)


func _server_run(peer: int, on: bool) -> void:
	if _players.has(peer):
		_players[peer]["run"] = on


func request_learn(index: int, move: String, forget: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_learn(1, index, move, forget)
	else:
		_s_learn.rpc_id(1, index, move, forget)


func _server_learn(peer: int, index: int, move: String, forget: int) -> void:
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null:
		return
	if WorldSave.learn_move(_world, int(_slot_of_peer[peer]), index, move, forget):
		_dirty = true
		_save_now()
		_server_broadcast_roster()


## deposit: a = posicion en el equipo, b = caja. Si no: a = caja, b = posicion en la caja.
func request_pc(deposit: bool, a: int, b: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_pc(1, deposit, a, b)
	else:
		_s_pc.rpc_id(1, deposit, a, b)


func _server_pc(peer: int, deposit: bool, a: int, b: int) -> void:
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null or _director.is_locked():
		return
	if not str((_players[peer] as Dictionary)["map"]).begins_with("centro"):
		return
	var slot := int(_slot_of_peer[peer])
	var ok := WorldSave.deposit(_world, slot, a, b) if deposit else WorldSave.withdraw(_world, slot, a, b)
	if not ok:
		_send(peer, "_c_notice", ["No se puede dejar." if deposit else "No se puede sacar."])
		return
	_dirty = true
	_save_now()
	_server_broadcast_roster()


@rpc("any_peer", "call_remote", "reliable")
func _s_run(on: bool) -> void:
	if multiplayer.is_server():
		_server_run(multiplayer.get_remote_sender_id(), on)


@rpc("any_peer", "call_remote", "reliable")
func _s_learn(index: int, move: String, forget: int) -> void:
	if multiplayer.is_server():
		_server_learn(multiplayer.get_remote_sender_id(), index, move.left(30), forget)


@rpc("any_peer", "call_remote", "reliable")
func _s_pc(deposit: bool, a: int, b: int) -> void:
	if multiplayer.is_server():
		_server_pc(multiplayer.get_remote_sender_id(), deposit, a, b)


@rpc("authority", "call_remote", "reliable")
func _c_pc_open() -> void:
	pc_open.emit()


# ---------------------------------------------------------------- objetos

func _with_item(e: Dictionary) -> Dictionary:
	var out := e.duplicate()
	var id := ItemData.wild_item(str(e["species"]), _encounter_rng.randi_range(0, 99))
	if id != "":
		out["item"] = id
	return out


## El Repelente evita el combate si todos los salvajes son mas flojos que el Pokemon al frente.
func _repelled(peers: Dictionary, enemies: Array) -> bool:
	for slot in peers:
		if int(WorldSave.slot_data(_world, int(slot)).get("repel", 0)) <= 0:
			continue
		var lead := int(WorldSave.lead_spec(_world, int(slot)).get("level", 0))
		if enemies.all(func(e): return int((e as Dictionary)["level"]) < lead):
			return true
	return false


func _count_step(peer: int) -> void:
	if _world.is_empty() or not _slot_of_peer.has(peer):
		return
	var data := WorldSave.slot_data(_world, int(_slot_of_peer[peer]))
	data["steps"] = int(data.get("steps", 0)) + 1
	if int(data["steps"]) % 64 == 0:
		for m in data["team"]:
			WorldSave.add_friendship(m, 1)
	if int(data.get("repel", 0)) > 0:
		data["repel"] = int(data["repel"]) - 1
		if int(data["repel"]) == 0:
			_send(peer, "_c_notice", ["El efecto del Repelente se acabó."])


func _take(slot: int, id: String) -> void:
	WorldSave.add_to_list(_world, slot, "taken", id)
	_dirty = true
	_save_now()
	_server_broadcast_roster()


## Golpe Roca fuera de combate: hace falta la Medalla Lignito y un Pokemon del equipo que lo sepa.
func _try_rock(peer: int, map_id: String, tile: Vector2i) -> bool:
	var slot := int(_slot_of_peer[peer])
	if not WorldSave.is_rock(map_id, tile) or WorldSave.rock_broken(_world, slot, map_id, tile):
		return false
	var user := ""
	for m in WorldSave.slot_data(_world, slot)["team"]:
		if (m.get("moves", []) as Array).has("rock_smash"):
			user = BattleData.species_name(str(m["species"]))
			break
	if user == "":
		_send_dialog(peer, "", "Una roca agrietada.\nUn Pokémon con Golpe Roca podría romperla.", Vector2i.ZERO, -1)
	elif not WorldSave.has_beaten(_world, slot, "gym_roco"):
		_send_dialog(peer, "", "Necesitas la Medalla Lignito para usar Golpe Roca fuera de combate.", Vector2i.ZERO, -1)
	else:
		for s in 2:
			WorldSave.add_to_list(_world, s, "taken", WorldSave.rock_id(map_id, tile))
		_dirty = true
		_save_now()
		_server_broadcast_roster()
		_send_dialog(peer, "", "¡%s usó Golpe Roca!" % user, Vector2i.ZERO, -1)
	return true


func _try_pickup(peer: int, map_id: String, tile: Vector2i) -> bool:
	var g := WorldItems.ground_at(map_id, tile)
	var slot := int(_slot_of_peer[peer])
	if g.is_empty() or WorldSave.taken(_world, slot, str(g["id"])):
		return false
	var item := str(g["item"])
	WorldSave.add_item(_world, slot, item, 1)
	_take(slot, str(g["id"]))
	_send_dialog(peer, "", "¡Encontraste %s!" % ItemData.item_name(item), Vector2i.ZERO, -1)
	return true


func _try_gift(peer: int, map_id: String, npc: String, face: Vector2i, ni: int) -> bool:
	var g := WorldItems.gift_of(map_id, npc)
	var slot := int(_slot_of_peer[peer])
	if g.is_empty() or WorldSave.taken(_world, slot, str(g["id"])) or _director.step < int(g.get("step", 0)):
		return false
	if g.has("needs") and WorldSave.has_species_in_team(_world, slot, str(g["needs"])) < 0:
		_send_dialog(peer, npc, str(g["no"]), face, ni)
		return true
	var got := ""
	if g.has("key"):
		WorldSave.add_to_list(_world, slot, "keys", str(g["key"]))
		got = str(ItemData.KEY_ITEMS[g["key"]])
	else:
		WorldSave.add_item(_world, slot, str(g["item"]), 1)
		got = ItemData.item_name(str(g["item"]))
	_take(slot, str(g["id"]))
	_send_dialog(peer, npc, "%s\nRecibiste %s." % [str(g["text"]), got], face, ni)
	return true


## Loteria: se compara el numero de entrenador con el del dia. Un premio por dia (fecha del anfitrion).
func _lottery(peer: int, face: Vector2i, ni: int) -> void:
	var slot := int(_slot_of_peer[peer])
	var today := Time.get_date_string_from_system()
	var flag := "loto_" + today
	if WorldSave.taken(_world, slot, flag):
		_send_dialog(peer, "Felicidad", "Ya ganaste un premio hoy.\n¡Vuelve mañana!", face, ni)
		return
	var mine := WorldSave.trainer_id(_world, slot)
	var number := WorldSave.lottery_number(_world, today)
	var hits := WorldSave.lottery_matches(mine, number)
	var pages := "¡Lotería Pokémon!\nEl número de hoy es %05d.\nTu número de entrenador es %05d." % [number, mine]
	if hits == 0:
		pages += "\nNo coincide ninguna cifra. ¡Suerte mañana!"
	else:
		var prize: String = WorldSave.LOTTERY_PRIZES[hits]
		WorldSave.add_item(_world, slot, prize, 1)
		_take(slot, flag)
		pages += "\n¡Coinciden %d cifras!\nGanaste: %s." % [hits, ItemData.item_name(prize)]
	_send_dialog(peer, "Felicidad", pages, face, ni)


## La primera vez propone el cambio; hablando otra vez se hace.
func _try_trade(peer: int, map_id: String, npc: String, face: Vector2i, ni: int) -> bool:
	var t: Dictionary = WorldItems.TRADE
	var slot := int(_slot_of_peer[peer])
	if map_id != str(t["map"]) or npc != str(t["npc"]) or WorldSave.taken(_world, slot, str(t["id"])):
		return false
	var index := WorldSave.has_species_in_team(_world, slot, str(t["give"]))
	if index < 0:
		_send_dialog(peer, npc, "Busco un Machop. Te cambiaría a mi Abra, Kazza.", face, ni)
		return true
	if not WorldSave.taken(_world, slot, "ask_kazza"):
		_take(slot, "ask_kazza")
		_send_dialog(peer, npc, "¿Me cambias tu Machop por mi Abra, Kazza?\nHáblame otra vez si aceptas.", face, ni)
		return true
	var team: Array = WorldSave.slot_data(_world, slot)["team"]
	var old: Dictionary = team[index]
	if old.has("item"):
		WorldSave.take_item(_world, slot, index)
	team[index] = {"species": str(t["get"]), "level": int(old["level"]), "nick": str(t["nick"]), "item": str(t["item"])}
	WorldSave.add_to_list(_world, slot, "seen", str(t["get"]))
	WorldSave.add_to_list(_world, slot, "caught", str(t["get"]))
	_take(slot, str(t["id"]))
	_send_dialog(peer, npc, "¡Trato hecho! Cuida bien a Kazza.", face, ni)
	return true


# ---------------------------------------------------------------- duelo entre jugadores

func request_duel(doubles: bool) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_duel(1, doubles)
	else:
		_s_duel.rpc_id(1, doubles)


func answer_duel(accept: bool) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_duel_answer(1, accept)
	else:
		_s_duel_answer.rpc_id(1, accept)


## "" si pueden luchar ahora; si no, el motivo.
func _duel_block(a: int, b: int) -> String:
	if not _trade.is_empty() or follower != 0 or _director.is_locked() \
			or _session_of_peer(a) != null or _session_of_peer(b) != null:
		return "Ahora no se puede."
	var p: Dictionary = _players[a]
	var q: Dictionary = _players[b]
	var diff: Vector2i = (q["tile"] as Vector2i) - (p["tile"] as Vector2i)
	if str(p["map"]) != str(q["map"]) or absi(diff.x) + absi(diff.y) != 1 or p["moving"] or q["moving"]:
		return "Acérquense y quédense quietos."
	for id in [a, b]:
		if WorldSave.team_size(_world, int(_slot_of_peer[id])) < WorldSave.MAX_TEAM:
			return "Cada jugador necesita 6 Pokémon en su equipo."
	return ""


func _server_duel(peer: int, doubles: bool) -> void:
	if _world.is_empty() or not _players.has(peer):
		return
	var other := _partner_of(peer)
	if other == 0:
		return
	var why := _duel_block(peer, other)
	if why != "":
		_send(peer, "_c_notice", [why])
		return
	_duel = {"from": peer, "doubles": doubles}
	_send(peer, "_c_notice", ["Reto enviado."])
	_send(other, "_c_duel_offer", [str((_players[peer] as Dictionary)["name"]), doubles])


func _server_duel_answer(peer: int, accept: bool) -> void:
	if _duel.is_empty() or not _players.has(peer) or int(_duel["from"]) == peer:
		return
	var from := int(_duel["from"])
	var doubles := bool(_duel["doubles"])
	_duel = {}
	if not _players.has(from):
		return
	if not accept:
		_send(from, "_c_notice", ["Tu compañero no aceptó el reto."])
		return
	var why := _duel_block(from, peer)
	if why != "":
		_send(from, "_c_notice", [why])
		_send(peer, "_c_notice", [why])
		return
	_begin_duel(doubles)


## Los equipos se copian curados: un duelo no cambia PS, objetos, experiencia ni dinero.
func _begin_duel(doubles: bool) -> void:
	var session := Session.new()
	session.pvp = true
	var teams: Array = [[], []]
	var names: Array = ["", ""]
	for id in _players:
		var slot := int(_slot_of_peer[id])
		var p: Dictionary = _players[id]
		session.peers[slot] = id
		teams[slot] = WorldSave.team_specs(_world, slot)
		names[slot] = str(p["name"])
		p["input"] = Vector2i.ZERO
	session.engine = BattleEngine.new()
	session.engine.setup_pvp(_encounter_rng.randi(), teams, doubles, names)
	session.deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 3.0) * 1000.0)
	_sessions.append(session)
	for slot in session.peers:
		var mons := session.engine.public_state()
		if int(slot) == 1:
			mons = _flip_list(mons)
		_send(int(session.peers[slot]), "_c_battle_start", [{"mons": mons, "peers": session.peers, "deadline": TURN_SECONDS,
			"wild": false, "pvp": true, "balls": [0, 0],
			"trainer": "¡Duelo %s contra %s!" % ["doble" if doubles else "individual", str(names[1 - int(slot)])]}])


## Cada jugador se ve como el bando 0: para el invitado se cambian los puestos 0<->2 y 1<->3.
func _flip(i: int) -> int:
	return i if i < 0 else (i + 2) % 4


func _flip_list(list: Array) -> Array:
	return [list[2], list[3], list[0], list[1]]


func _duel_choice(session: Session, peer: int, slot: int, target: int) -> void:
	var side := int(session.peers.find_key(peer))
	var engine := session.engine
	if slot == BattleEngine.RUN:        # rendirse
		_end_duel(session, 1 - side)
		return
	var idx := -1
	for i in [side * 2, side * 2 + 1]:
		if engine.needs_choice(i) and not session.choices.has(i):
			idx = i
			break
	if idx < 0:
		return
	if side == 1 and slot != BattleEngine.SWITCH:
		target = _flip(target)
	if not engine.valid_action(idx, slot, target) or slot == BattleEngine.ITEM or slot == BattleEngine.BALL:
		return
	var mate: Dictionary = session.choices.get(idx ^ 1, {})
	if slot == BattleEngine.SWITCH and int(mate.get("slot", 0)) == BattleEngine.SWITCH and int(mate["target"]) == target:
		return     # los dos puestos no pueden sacar al mismo
	session.choices[idx] = {"slot": slot, "target": target}
	var other := int(session.peers[1 - side])
	_send(other, "_c_battle_locked", [idx if side == 1 else _flip(idx)])
	if _all_choices_in(session):
		_resolve_duel_turn(session)


func _resolve_duel_turn(session: Session) -> void:
	var engine := session.engine
	var events: Array = engine.resolve_turn(session.choices)
	session.choices = {}
	if engine.over:
		_sessions.erase(session)
	session.deadline_ms = Time.get_ticks_msec() + int((TURN_SECONDS + 2.0 + events.size() * EVENT_SECONDS) * 1000.0)
	if not engine.over and _all_choices_in(session):
		session.deadline_ms = Time.get_ticks_msec() + int((1.0 + events.size() * EVENT_SECONDS) * 1000.0)
	for side in session.peers:
		_send_duel_update(session, int(side), events, engine.result)


func _send_duel_update(session: Session, side: int, events: Array, result: String) -> void:
	var engine := session.engine
	var shown: Array = events.duplicate(true)
	var hps := engine.hp_list()
	var states := engine.states()
	if side == 1:
		hps = _flip_list(hps)
		states = _flip_list(states)
		for ev in shown:
			for key in ["slot", "user", "target"]:
				if (ev as Dictionary).has(key):
					ev[key] = _flip(int(ev[key]))
		if result == "win":
			result = "lose"
		elif result == "lose":
			result = "win"
	_send(int(session.peers[side]), "_c_battle_update", [{"balls": [0, 0], "events": shown, "hps": hps, "states": states,
		"turn": engine.turn, "over": engine.over, "result": result, "deadline": TURN_SECONDS}])


func _end_duel(session: Session, winner: int) -> void:
	_sessions.erase(session)
	session.engine.over = true
	session.engine.result = "win" if winner == 0 else "lose"
	var events: Array = [{"t": "msg", "text": "%s se rindió." % str(session.engine.owners[1 - winner])}]
	for side in session.peers:
		_send_duel_update(session, int(side), events, session.engine.result)


func _send_session_except(x: Session, skip: int, method: String, args: Array) -> void:
	for id in x.peers.values():
		if int(id) != skip:
			_send(int(id), method, args)


@rpc("any_peer", "call_remote", "reliable")
func _s_duel(doubles: bool) -> void:
	if multiplayer.is_server():
		_server_duel(multiplayer.get_remote_sender_id(), doubles)


@rpc("any_peer", "call_remote", "reliable")
func _s_duel_answer(accept: bool) -> void:
	if multiplayer.is_server():
		_server_duel_answer(multiplayer.get_remote_sender_id(), accept)


@rpc("authority", "call_remote", "reliable")
func _c_duel_offer(partner: String, doubles: bool) -> void:
	duel_offer.emit(partner.left(40), doubles)


# ---------------------------------------------------------------- intercambio entre jugadores

func request_trade() -> void:
	_trade_send("open", -1)


func offer_trade(index: int) -> void:
	_trade_send("offer", index)


func accept_trade() -> void:
	_trade_send("accept", -1)


func cancel_trade() -> void:
	_trade_send("cancel", -1)


func _trade_send(action: String, index: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_trade(1, action, index)
	else:
		_s_trade.rpc_id(1, action, index)


func _server_trade(peer: int, action: String, index: int) -> void:
	if _world.is_empty() or not _players.has(peer):
		return
	if action == "open":
		_trade_open(peer)
		return
	if not _trade.has(peer):
		return
	if action == "cancel":
		_cancel_trade("Intercambio cancelado.")
		return
	var other := _partner_of(peer)
	if not _trade.has(other):
		return
	if action == "offer":
		if index < 0 or index >= WorldSave.team_size(_world, int(_slot_of_peer[peer])):
			return
		_trade[peer]["index"] = index
		_trade[peer]["ok"] = false
		_trade[other]["ok"] = false      # si cambia la oferta hay que volver a aceptar
		_trade_broadcast()
	elif action == "accept":
		if int(_trade[peer]["index"]) < 0 or int(_trade[other]["index"]) < 0:
			return
		_trade[peer]["ok"] = true
		if not bool(_trade[other]["ok"]):
			_trade_broadcast()
			return
		var got := WorldSave.swap_mons(_world, int(_slot_of_peer[peer]), int(_trade[peer]["index"]),
			int(_slot_of_peer[other]), int(_trade[other]["index"]))
		if got.is_empty():
			_cancel_trade("No se puede: alguien quedaría sin Pokémon en pie.")
			return
		_trade = {}
		_dirty = true
		_save_now()
		_server_broadcast_roster()
		_send(peer, "_c_trade", [{}])
		_send(other, "_c_trade", [{}])
		_send_dialog(peer, "", "\n".join(PackedStringArray(got[0])), Vector2i.ZERO, -1)
		_send_dialog(other, "", "\n".join(PackedStringArray(got[1])), Vector2i.ZERO, -1)


func _trade_open(peer: int) -> void:
	var other := _partner_of(peer)
	if not _trade.is_empty() or other == 0 or follower != 0 or _director.is_locked() \
			or _session_of_peer(peer) != null or _session_of_peer(other) != null:
		return
	var p: Dictionary = _players[peer]
	var q: Dictionary = _players[other]
	var diff: Vector2i = (q["tile"] as Vector2i) - (p["tile"] as Vector2i)
	if str(p["map"]) != str(q["map"]) or absi(diff.x) + absi(diff.y) != 1 or p["moving"] or q["moving"]:
		_send(peer, "_c_notice", ["Acércate a tu compañero y quédense quietos."])
		return
	for id in [peer, other]:
		if WorldSave.team_size(_world, int(_slot_of_peer[id])) == 0:
			_send(peer, "_c_notice", ["Los dos necesitan un Pokémon."])
			return
	p["input"] = Vector2i.ZERO
	q["input"] = Vector2i.ZERO
	_trade = {peer: {"index": -1, "ok": false}, other: {"index": -1, "ok": false}}
	_trade_broadcast()


func _trade_broadcast() -> void:
	for id in _trade:
		var other := _partner_of(int(id))
		var theirs := {}
		var i := int(_trade[other]["index"])
		if i >= 0:
			theirs = (WorldSave.slot_data(_world, int(_slot_of_peer[other]))["team"] as Array)[i]
		_send(int(id), "_c_trade", [{"partner": str((_players[other] as Dictionary)["name"]), "mine": int(_trade[id]["index"]),
			"theirs": theirs, "ok": bool(_trade[id]["ok"]), "their_ok": bool(_trade[other]["ok"])}])


func _cancel_trade(reason: String) -> void:
	if _trade.is_empty():
		return
	var peers: Array = _trade.keys()
	_trade = {}
	for id in peers:
		if _players.has(id):
			_send(int(id), "_c_trade", [{}])
			_send(int(id), "_c_notice", [reason])


@rpc("any_peer", "call_remote", "reliable")
func _s_trade(action: String, index: int) -> void:
	if multiplayer.is_server():
		_server_trade(multiplayer.get_remote_sender_id(), action, index)


@rpc("authority", "call_remote", "reliable")
func _c_trade(state: Dictionary) -> void:
	trade_updated.emit(state)


## Acciones de la mochila fuera de combate: "give", "take", "sell", "field".
func request_item(action: String, id: String, index: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_item(1, action, id, index)
	else:
		_s_item.rpc_id(1, action, id, index)


func _server_item(peer: int, action: String, id: String, index: int) -> void:
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null or _director.is_locked():
		return
	var slot := int(_slot_of_peer[peer])
	var p: Dictionary = _players[peer]
	var ok := false
	match action:
		"give":
			ok = WorldSave.give_item(_world, slot, index, id)
		"take":
			ok = WorldSave.take_item(_world, slot, index)
		"sell":
			ok = str(p["map"]).begins_with("tienda") and WorldSave.sell_item(_world, slot, id)
		"ppup":       # index = posicion + 10 * ataque
			ok = index >= 0 and WorldSave.use_pp_up(_world, slot, index % 10, index / 10)
			if ok:
				_send(peer, "_c_notice", ["Subieron los PP máximos."])
		"teach":      # index = posicion + 10 * (ataque olvidado + 1)
			ok = index >= 0 and WorldSave.teach(_world, slot, index % 10, id, index / 10 - 1)
			if ok:
				_send(peer, "_c_notice", ["¡Aprendió %s!" % str(DexData.MOVES[DexData.MACHINES[id]]["name"])])
		"field":
			ok = _use_field(peer, slot, id)
			if not ok:
				return
	if not ok:
		_send(peer, "_c_notice", ["No se puede."])
		return
	_dirty = true
	_save_now()
	_server_broadcast_roster()


func _use_field(peer: int, slot: int, id: String) -> bool:
	var p: Dictionary = _players[peer]
	var data := WorldSave.slot_data(_world, slot)
	var d := ItemData.info(id)
	if d.has("repel") and WorldSave.item_count(_world, slot, id) > 0:
		if int(data.get("repel", 0)) > 0:
			_send(peer, "_c_notice", ["Ya hay un Repelente activo."])
			return false
		data["repel"] = int(d["repel"])
		WorldSave.add_item(_world, slot, id, -1)
		_send(peer, "_c_notice", ["Usaste %s." % ItemData.item_name(id)])
		return true
	if d.has("escape") and WorldSave.item_count(_world, slot, id) > 0:
		var out: String = WorldItems.CAVE_EXITS.get(str(p["map"]), "")
		if out == "" or p["moving"]:
			_send(peer, "_c_notice", ["Aquí no sirve."])
			return false
		var m := MapData.get_map(out)
		for t in MapData.get_map(str(p["map"])).doors.values() + _doors_into(out):
			if str((t as Dictionary)["map"]) == out:
				var dest := _free_tile_near(out, t["tile"], peer)
				if dest.x >= 0:
					_set_follower(0)
					_place_player(p, m.id, dest, Vector2i.DOWN)
					WorldSave.add_item(_world, slot, id, -1)
					_send(peer, "_c_notice", ["Saliste de la cueva."])
					return true
		return false
	if id == "old_rod" and (data.get("keys", []) as Array).has("old_rod"):
		_fish(peer)
		return true
	return false


## Puertas de las cuevas que dan a ese mapa (para la Cuerda Huida desde los pisos de abajo).
func _doors_into(map_id: String) -> Array:
	var out: Array = []
	for cave in WorldItems.CAVE_EXITS:
		for door in MapData.get_map(str(cave)).doors.values():
			if str((door as Dictionary)["map"]) == map_id:
				out.append(door)
	return out


func _fish(peer: int) -> void:
	var p: Dictionary = _players[peer]
	var m := MapData.get_map(str(p["map"]))
	if p["moving"] or m.tile_at((p["tile"] as Vector2i) + (p["facing"] as Vector2i)) != "~":
		_send(peer, "_c_notice", ["Mira hacia el agua para pescar."])
		return
	var solo: int = 0 if follower != 0 else peer
	var peers := _peers_for(solo)
	if _players.size() < 2 or peers.is_empty():
		_send(peer, "_c_notice", ["Ahora no puedes pescar."])
		return
	if _encounter_rng.randf() < 0.25:
		_send(peer, "_c_notice", ["No picó nada..."])
		return
	var enemies: Array = []
	for n in peers.size():
		enemies.append(_with_item({"species": "magikarp", "level": _encounter_rng.randi_range(3, 10)}))
	_send(peer, "_c_notice", ["¡Picó!"])
	_begin_battle(peers, enemies, true, false)


@rpc("any_peer", "call_remote", "reliable")
func _s_item(action: String, id: String, index: int) -> void:
	if multiplayer.is_server():
		_server_item(multiplayer.get_remote_sender_id(), action.left(10), id.left(30), index)


func request_buy(item: String) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_buy(1, item)
	else:
		_s_buy.rpc_id(1, item)


func request_use_item(item: String, index: int) -> void:
	if not Net.active:
		return
	if multiplayer.is_server():
		_server_use_item(1, item, index)
	else:
		_s_use_item.rpc_id(1, item, index)


func _server_buy(peer: int, item: String) -> void:
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null:
		return
	var map_id := str((_players[peer] as Dictionary)["map"])
	if not map_id.begins_with("tienda"):
		return
	var slot := int(_slot_of_peer[peer])
	if not ItemData.shop_stock(map_id, WorldSave.has_beaten(_world, slot, "gym_roco")).has(item):
		return
	if ItemData.info(item).has("ball") and not _has_pokedex(slot):
		_send(peer, "_c_notice", ["Aún no puedes comprar Poké Balls."])
		return
	var price := int(ItemData.ITEMS[item]["price"])
	if WorldSave.money(_world, slot) < price or WorldSave.item_count(_world, slot, item) >= 99:
		_send(peer, "_c_notice", ["No te alcanza."])
		return
	WorldSave.add_money(_world, slot, -price)
	WorldSave.add_item(_world, slot, item, 1)
	_dirty = true
	_server_broadcast_roster()
	_send(peer, "_c_notice", ["Compraste %s." % ItemData.item_name(item)])


func _server_use_item(peer: int, item: String, index: int) -> void:
	if not _trade.is_empty():
		return
	if _world.is_empty() or not _players.has(peer) or _session_of_peer(peer) != null:
		return
	var text := WorldSave.use_item(_world, int(_slot_of_peer[peer]), item, index)
	if text != "":
		_dirty = true
		_server_broadcast_roster()
	_send(peer, "_c_notice", [text if text != "" else "No tendría efecto."])


@rpc("any_peer", "call_remote", "reliable")
func _s_buy(item: String) -> void:
	if multiplayer.is_server():
		_server_buy(multiplayer.get_remote_sender_id(), item.left(20))


@rpc("any_peer", "call_remote", "reliable")
func _s_use_item(item: String, index: int) -> void:
	if multiplayer.is_server():
		_server_use_item(multiplayer.get_remote_sender_id(), item.left(20), index)


@rpc("authority", "call_remote", "reliable")
func _c_shop_open() -> void:
	shop_open.emit()


func _send_dialog(peer: int, speaker: String, text: String, face: Vector2i, npc_index: int) -> void:
	if peer == multiplayer.get_unique_id():
		dialog_received.emit(speaker, text, face, npc_index)
	else:
		_send(peer, "_c_dialog", [speaker, text, face, npc_index])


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
		# Mundos que ya habian ganado la medalla antes de existir este capitulo.
		if _director.step == StoryData.GYM and WorldSave.has_beaten(_world, 0, "gym_roco") and WorldSave.has_beaten(_world, 1, "gym_roco"):
			_director.step = StoryData.BADGE
			WorldSave.set_story_step(_world, StoryData.BADGE)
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
	if scene_name == "poketch":
		for slot in 2:
			if (WorldSave.slot_data(_world, slot).get("coupons", []) as Array).size() < StoryData.COUPON_NPCS.size():
				return false
	var map_id := ""
	for id in _players:
		var p: Dictionary = _players[id]
		if id == follower:
			p = _players[_partner_of(follower)]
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
	if not cmds.is_empty():
		_cancel_trade("Intercambio cancelado.")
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
			"gift":
				_story_gift(cmd["gift"])
			"battle":
				_story_battle_start(str(cmd["kind"]))
			"step":
				WorldSave.set_story_step(_world, int(cmd["step"]))
				_dirty = true
				_save_now()      # el paso es lo unico que se guarda de la historia: aqui se fija el progreso
	_story_broadcast()


func _story_gift(gift: Dictionary) -> void:
	for slot in 2:
		for id in gift["items"]:
			WorldSave.add_item(_world, slot, str(id), int(gift["items"][id]))
		if int(gift["balls"]) > 0:
			WorldSave.add_item(_world, slot, "ball", int(gift["balls"]))
		if int(gift["money"]) > 0:
			WorldSave.add_money(_world, slot, int(gift["money"]))
		for k in gift["keys"]:
			WorldSave.add_to_list(_world, slot, "keys", str(k))
		for k in gift["take"]:
			(WorldSave.slot_data(_world, slot).get("keys", []) as Array).erase(k)
	_dirty = true
	_server_broadcast_roster()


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


## Combate de la historia: siempre 2 contra 2.
func _story_battle_start(kind: String) -> void:
	var peers := _peers_for(0)
	if peers.is_empty():
		# No deberia pasar (la escena entrega los iniciales antes). Se da por ganado para no dejar la historia atascada.
		push_warning("Combate de la historia sin condiciones: se omite.")
		_director.battle_ended(true)
		var a: Array = _director.battle_closed(0)
		var b: Array = _director.battle_closed(1)
		_story_exec(a + b)
		return
	for slot in 2:
		WorldSave.heal_team(_world, slot)
	if kind == "galaxia":
		# Platino: un Stunky y un Glameow de nivel 11.
		var grunts: Array = [{"species": "stunky", "level": 11}, {"species": "glameow", "level": 11}]
		_begin_battle(peers, grunts, false, true, _twin_losses > 0)
		return
	if kind == "rivales":
		var four: Array = []
		var seconds := ["starly", "budew"]
		var who := ["dante", "dalia"]
		for i in 2:
			var species := str(_director.twins.get(who[i], ""))
			if not BattleData.has_species(species):
				species = "bidoof"
			four.append({"species": species, "level": 11, "owner": i})
			four.append({"species": seconds[i], "level": 10, "owner": i})
		_begin_battle(peers, four, false, true, _twin_losses > 0)
		return
	if kind == "gemelos":
		var rivals: Array = []
		var names := ["dante", "dalia"]
		for i in 2:
			var species := str(_director.twins.get(names[i], ""))
			if not BattleData.has_species(species):
				species = "starly"
			rivals.append({"species": species,
				"level": StoryData.STARTER_LEVEL})
		# El primer intento se puede perder; si lo pierden, en la revancha ya no.
		_begin_battle(peers, rivals, false, true, _twin_losses > 0)
		return
	var starly := {"species": "starly", "level": StoryData.STARLY_LEVEL}
	_begin_battle(peers, [starly.duplicate(), starly.duplicate()], false, true, true)
	if not _sessions.is_empty():
		(_sessions.back() as Session).xp_goal = StoryData.STARTER_LEVEL + 1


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


@rpc("authority", "call_remote", "reliable")
func _c_battle_start(info: Dictionary) -> void:
	in_battle = true
	my_combatant = -1
	var me := multiplayer.get_unique_id()
	var peers: Dictionary = info["peers"]
	for k in peers:
		if int(peers[k]) == me:
			my_combatant = 0 if bool(info.get("pvp", false)) else int(k)
	battle_started.emit(info)


@rpc("authority", "call_remote", "reliable")
func _c_battle_update(info: Dictionary) -> void:
	if bool(info["over"]):
		in_battle = false
	battle_updated.emit(info)


@rpc("authority", "call_remote", "reliable")
func _c_battle_locked(idx: int) -> void:
	battle_locked.emit(idx)


@rpc("authority", "call_remote", "reliable")
func _c_battle_abort(reason: String) -> void:
	in_battle = false
	battle_aborted.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _c_battle_pause(message: String, seconds: float) -> void:
	battle_paused.emit(message, seconds)


@rpc("authority", "call_remote", "reliable")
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
