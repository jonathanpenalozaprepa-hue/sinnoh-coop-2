extends Node
## Autoload `Sfx`: reproduce los efectos de sonido (res://assets/sfx/, generados por tools/gen_sfx.py).
## Solo es cosmetico: escucha lo que ya pasa en el cliente y no cambia nada del juego.

const DIR := "res://assets/sfx/"
const VOICES := 16
const BACK_WORDS := ["Atrás", "Cancelar", "Cerrar", "Salir", "Rechazar", "Volver"]
## Ataques con sonido propio segun su identificador (el primero que coincide); si no, el de su tipo.
const MOVE_KINDS := [
	["mv_boom", ["explosion", "self_destruct", "giga_impact", "hyper_beam", "eruption"]],
	["mv_shield", ["protect", "detect", "reflect", "light_screen", "safeguard", "substitute", "defense", "harden", "withdraw", "endure"]],
	["mv_sing", ["sing", "perish_song", "grass_whistle", "yawn", "hypnosis", "lucky_chant", "heal", "aromatherapy"]],
	["mv_roar", ["roar", "growl", "howl", "screech", "uproar", "hyper_voice", "leer", "snore", "metal_sound", "supersonic", "bug_buzz"]],
	["mv_powder", ["powder", "spore", "toxic_spikes", "sweet_scent", "cotton"]],
	["mv_drain", ["absorb", "drain", "leech", "dream_eater"]],
	["mv_punch", ["punch", "kick", "chop", "hammer_arm", "headbutt", "slam", "stomp", "tackle", "body_slam", "force_palm"]],
	["mv_slash", ["slash", "cut", "claw", "scratch", "x_scissor", "leaf_blade", "razor"]],
	["mv_bite", ["bite", "fang", "crunch"]],
	["mv_beam", ["beam", "flash_cannon", "solar", "zap_cannon", "sonic_boom", "dragon_pulse"]],
	["mv_wind", ["gust", "wind", "twister", "whirlwind", "defog", "air_cutter", "tailwind"]],
]

var played: Dictionary = {}          # id -> veces (para las pruebas)
var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_ms: Dictionary = {}

var _prev: Dictionary = {}           # resumen de mi ficha para notar subidas de nivel, objetos, dinero...
var _count := 0
var _later: Array = []               # sonidos que esperan a que se cierre el combate
var _in_view := false
var _level_heard := false
var _shop_until := 0
var _saved_ms := -45000

var _walked := 0.0
var _last_pos := Vector2.INF
var _bump_wait := 0.0
var _ambient_wait := 4.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)
	_connect_game()
	play("title", 1.0, -3.0, 0.35)


## Reproduce un sonido. `pitch` cambia el tono, `db` el volumen y `delay` lo retrasa (segundos).
func play(id: String, pitch: float = 1.0, db: float = 0.0, delay: float = 0.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(play.bind(id, pitch, db))
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(id, -1000)) < 45:
		return
	var stream := _stream(id)
	if stream == null:
		return
	_last_ms[id] = now
	played[id] = int(played.get(id, 0)) + 1
	var voice: AudioStreamPlayer = null
	for i in VOICES:
		var p := _players[(_next + i) % VOICES]
		if not p.playing:
			voice = p
			break
	if voice == null:
		voice = _players[_next]
	_next = (_next + 1) % VOICES
	voice.stream = stream
	voice.pitch_scale = clampf(pitch, 0.25, 4.0)
	voice.volume_db = db
	voice.play()


## Uno de `id1..idN`, con una pizca de variacion de tono.
func vary(id: String, count: int, db: float = 0.0) -> void:
	play("%s%d" % [id, randi_range(1, count)], randf_range(0.92, 1.08), db)


func cry(species: String, pitch: float = 1.0, db: float = 0.0, delay: float = 0.0) -> void:
	play("cry_" + species, pitch, db, delay)


func _stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := DIR + id + ".wav"
		_cache[id] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _cache[id]


# ---------------------------------------------------------------- botones

## Todos los botones del juego suenan al pulsarlos (menu, HUD, mochila, combate...).
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(_on_button.bind(node))


func _on_button(b: BaseButton) -> void:
	var title := _button_text(b)
	for word in BACK_WORDS:
		if title.begins_with(word):
			play("back")
			return
	if title == "Más" or title == "<" or title == ">" or title.begins_with("Caja"):
		play("page")
	elif title == "Aceptar" or title.begins_with("Jugar") or title.begins_with("Elegir") or title.begins_with("Crear"):
		play("confirm")
	elif title.begins_with("Borrar"):
		play("error", 1.3, -5.0)
	else:
		play("click" if randf() < 0.5 else "click2", randf_range(0.97, 1.03))


func _button_text(b: BaseButton) -> String:
	if b is Button and (b as Button).text != "":
		return (b as Button).text
	for l in b.find_children("*", "Label", true, false):
		return (l as Label).text
	return ""


# ---------------------------------------------------------------- avisos del juego

func _connect_game() -> void:
	Game.notice.connect(_on_notice)
	Game.shop_open.connect(func(): play("shop_bell"))
	Game.pc_open.connect(func(): play("pc_on"))
	Game.saved.connect(_on_saved)
	Game.duel_offer.connect(func(_p: String, _d: bool): play("challenge"))
	Game.trade_updated.connect(_on_trade)
	Game.follow_changed.connect(func():
		if Game.follower != 0:
			play("follow"))
	Game.player_menu.connect(func(_p: String): play("open"))
	Game.gate_wait_changed.connect(func(w: bool):
		if w:
			play("wait"))
	Game.battle_locked.connect(func(_i: int): play("locked"))
	Game.battle_paused.connect(func(_m: String, _s: float): play("pause"))
	Game.battle_resumed.connect(func(_i: Dictionary): play("reconnect"))
	Game.battle_aborted.connect(func(_r: String): play("lost"))
	Game.scene_fx.connect(_on_scene_fx)
	Game.scene_pick_open.connect(func(_p: Array): play("banner", 1.1))
	Game.scene_pick_state.connect(func(_p: Array): play("locked", 1.2))
	Game.scene_pick_denied.connect(func(_r: String): play("error"))
	Game.roster_changed.connect(_on_roster)
	Net.session_started.connect(func(_h: bool):
		_reset()
		play("welcome"))
	Net.session_failed.connect(func(_r: String): play("error"))
	Net.session_ended.connect(func(_r: String):
		_reset()
		play("leave"))
	Net.reconnecting.connect(func(_a: int, _m: int): play("lost"))
	Net.reconnected.connect(func(): play("reconnect"))


func _reset() -> void:
	_prev = {}
	_count = 0
	_later = []
	_last_pos = Vector2.INF


## El autoguardado es frecuente: la campanita suena como mucho cada 45 segundos.
func _on_saved(ok: bool) -> void:
	if not ok:
		play("error")
	elif Time.get_ticks_msec() - _saved_ms > 45000:
		_saved_ms = Time.get_ticks_msec()
		play("save", 1.0, -6.0)


func _on_notice(text: String) -> void:
	if text.begins_with("Compraste"):
		_shop_until = Time.get_ticks_msec() + 1500
		play("buy")
	elif text.begins_with("Usaste"):
		play("repel")
	elif text.begins_with("¡Picó"):
		play("cast")
		play("bite", 1.0, 0.0, 0.55)
	elif text.begins_with("No picó"):
		play("cast")
		play("no_bite", 1.0, 0.0, 0.55)
	elif text.begins_with("Saliste"):
		play("escape_rope")
	elif text.begins_with("¡Aprendió"):
		play("learn")
	elif text.begins_with("Subieron"):
		play("ppup")
	elif text.begins_with("Reto enviado"):
		play("challenge")
	elif text.begins_with("El efecto"):
		play("stat_down")
	elif text.begins_with("No ") or text.begins_with("Aquí no") or text.begins_with("Ya ") or text.begins_with("Mira ") \
			or text.begins_with("Ahora no") or text.begins_with("Acér"):
		play("error")
	elif text.contains("PS") or text.contains("recuper") or text.contains("cur") or text.contains("reviv"):
		play("potion")
	elif text.contains("nivel") or text.contains("Nv."):
		play("level_up")
	else:
		play("toast")


func _on_trade(state: Dictionary) -> void:
	if state.is_empty():
		play("close")
	elif int(state.get("mine", -1)) < 0 and (state.get("theirs", {}) as Dictionary).is_empty():
		play("trade_open")
	else:
		play("trade_offer")


func _on_scene_fx(fx_name: String, _text: String, _sec: float) -> void:
	match fx_name:
		"banner":
			play("banner")
		"flash":
			play("flash")
		"shake":
			play("rumble")
		"fade":
			play("fade")


## Sonidos segun lo que dice un cuadro de dialogo.
func dialog_opened(speaker: String, text: String) -> void:
	play("open", 1.15, -6.0)
	if text.contains("¡Trato hecho"):
		play("trade_done")
	elif text.begins_with("¡Encontraste"):
		play("pick_up")
		play("item_get", 1.0, 0.0, 0.15)
	elif text.contains("usó Golpe Roca"):
		play("rock_smash")
	elif text.contains("Lotería Pokémon"):
		play("lottery_roll")
		play("lottery_lose" if text.contains("No coincide") else "lottery_win", 1.0, 0.0, 1.35)
	elif text.contains("como nuevos"):
		play("heal_center")
	elif text.contains("Recibiste") or text.contains("Recibieron") or text.contains("Cada uno recibió"):
		play("key_item")
	elif text.begins_with("Toma tu cupón"):
		play("coupon")
	elif text.contains("Medalla Lignito") and text.contains("Necesitas"):
		play("error")
	elif text.begins_with("Una roca"):
		play("bump", 0.8)
	elif speaker == "":
		play("page", 0.9)


## Parpadeo de voz mientras se escribe el texto; cada personaje tiene su tono.
func blip(speaker: String) -> void:
	var h := absi(speaker.hash())
	var voice := 1 if speaker == "" else h % 4
	play("blip%d" % voice, 0.9 + float(h % 23) / 100.0 + randf_range(-0.02, 0.02), -3.0)


# ---------------------------------------------------------------- mi ficha (nivel, objetos, dinero...)

func _on_roster() -> void:
	var n := Game.roster.size()
	if _count > 0 and n > _count:
		play("join")
	elif n > 0 and n < _count:
		play("leave")
	_count = n
	var me := multiplayer.get_unique_id()
	if not Game.roster.has(me):
		return
	var info: Dictionary = Game.roster[me]
	var team: Array = []
	for m in info.get("team", []):
		team.append({"species": str(m["species"]), "level": int(m["level"]), "item": str(m.get("item", ""))})
	var boxed := 0
	for box in info.get("boxes", []):
		boxed += (box as Array).size() if box is Array else 0
	var now := {"team": team, "boxed": boxed, "money": int(info.get("money", 0)), "badge": bool(info.get("badge", false))}
	var old := _prev
	_prev = now
	if old.is_empty():
		return
	var before: Array = old["team"]
	var leveled := false
	for i in mini(before.size(), team.size()):
		var a: Dictionary = before[i]
		var b: Dictionary = team[i]
		if a["species"] == b["species"]:
			leveled = leveled or int(b["level"]) > int(a["level"])
			if a["item"] != b["item"] and not _in_view:
				play("equip" if b["item"] != "" else "unequip")
		elif _evolved(str(a["species"]), str(b["species"])):
			_after_battle("evolve", str(b["species"]))
	if leveled:
		_after_battle("level_up")
	if team.size() > before.size() and not _in_view:
		play("item_get", 1.15)
	if boxed != int(old["boxed"]) and not _in_view:
		play("pc_move")
	if int(now["money"]) > int(old["money"]):
		_after_battle("sell" if Time.get_ticks_msec() < _shop_until else "money")
	if now["badge"] and not old["badge"]:
		_after_battle("badge")


func _evolved(from: String, to: String) -> bool:
	if not BattleData.SPECIES.has(from):
		return false
	for e in (BattleData.SPECIES[from] as Dictionary).get("evolves", []):
		if str((e as Dictionary)["to"]) == to:
			return true
	return false


func _after_battle(id: String, species: String = "") -> void:
	if _in_view:
		_later.append([id, species])
		return
	play(id)
	if species != "":
		cry(species, 1.0, 0.0, 2.1)


# ---------------------------------------------------------------- combate

func battle_opened(view: Node, info: Dictionary) -> void:
	_in_view = true
	view.tree_exited.connect(_battle_closed)
	if bool(info.get("resume", false)):
		play("reconnect")
		return
	var trainer := str(info.get("trainer", ""))
	if bool(info.get("pvp", false)):
		play("start_duel")
	elif trainer.contains("Roco") or trainer.contains("Líder"):
		play("start_leader")
	elif trainer != "":
		play("start_trainer")
	else:
		play("start_wild")
	var mons: Array = info.get("mons", [])
	var wait := 0.9
	for i in [2, 3, 0, 1]:
		if i < mons.size() and not bool((mons[i] as Dictionary).get("absent", false)):
			if i < 2:
				play("send_out", 1.0, -3.0, wait)
				wait += 0.12
			cry(str((mons[i] as Dictionary)["species"]), 1.0, -2.0, wait)
			wait += 0.38


func _battle_closed() -> void:
	_in_view = false
	var wait := 0.2
	for entry in _later:
		if entry[0] == "level_up" and _level_heard:
			continue
		play(entry[0], 1.0, 0.0, wait)
		if entry[1] != "":
			cry(entry[1], 1.0, 0.0, wait + 2.1)
			wait += 1.5
		wait += 1.2
	_later = []
	_level_heard = false


func move_sound(move_id: String) -> String:
	for kind in MOVE_KINDS:
		for word in kind[1]:
			if move_id.contains(word):
				return kind[0]
	var mv: Dictionary = BattleData.MOVES.get(move_id, {})
	return "mv_" + str(mv.get("type", "normal"))


## Un evento del registro del turno. `mons` es el estado anterior al evento.
func battle_event(ev: Dictionary, mons: Array) -> void:
	var target := int(ev.get("target", -1))
	var species := ""
	if target >= 0 and target < mons.size():
		species = str((mons[target] as Dictionary).get("species", ""))
	match str(ev["t"]):
		"switch":
			play("withdraw", 1.0, -4.0)
			play("send_out", 1.0, 0.0, 0.2)
			cry(str((ev["mon"] as Dictionary)["species"]), 1.0, -2.0, 0.42)
		"move":
			var id := str(ev["move"])
			play(move_sound(id), randf_range(0.95, 1.05))
		"damage":
			var eff := float(ev.get("eff", 1.0))
			if eff > 1.0:
				play("hit_super")
			elif eff < 1.0:
				play("hit_weak")
			else:
				vary("hit", 3)
			if bool(ev.get("crit", false)):
				play("critical", 1.0, 0.0, 0.08)
		"miss":
			play("miss")
		"stat":
			play("stat_up" if int(ev["change"]) > 0 else "stat_down")
		"status":
			var st := str(ev.get("status", ""))
			var said := str(ev.get("text", ""))
			if said.to_lower().contains("confu"):
				play("st_conf")
			elif st == "":
				play("st_cure")
			else:
				play("st_psn" if st == "tox" else "st_" + st)
		"level":
			_level_heard = true
			play("level_up")
		"heal":
			play("heal_hp")
		"ball":
			play("throw")
			play("shake", 1.0, 0.0, 0.3)
			play("shake", 0.93, 0.0, 0.55)
			if bool(ev["ok"]):
				play("shake", 0.86, 0.0, 0.8)
				play("caught", 1.0, 0.0, 1.05)
			else:
				play("ball_break", 1.0, 0.0, 0.75)
				cry(species, 1.08, -3.0, 0.95)
		"flee":
			play("flee")
		"faint":
			cry(species, 0.68, -1.0)
			play("faint", 1.0, -3.0, 0.25)
		_:
			if str(ev.get("text", "")).contains("Medalla"):
				play("badge")


func battle_result(result: String, pvp: bool) -> void:
	if result == "flee":
		play("flee")
	elif pvp and result == "draw":
		play("draw")
	else:
		play("defeat" if result == "lose" else "victory", 1.0, 0.0, 0.2)


# ---------------------------------------------------------------- mundo: pasos, puertas y ambiente

func map_entered(map: MapDef, first: bool) -> void:
	_last_pos = Vector2.INF
	_ambient_wait = 2.5
	if not first:
		play("door" if map.kind == "interior" else "warp")
	if map.id.begins_with("tv_"):
		play("tv", 1.0, -3.0, 0.5)


## Cada fotograma en el mundo: pasos, choques y sonidos de ambiente.
func world_tick(delta: float, map: MapDef, me: PlayerView, dir: Vector2i, blocked: bool, night: bool) -> void:
	if map == null or me == null:
		return
	var pos := me.position
	var moved := 0.0 if _last_pos == Vector2.INF else pos.distance_to(_last_pos)
	_last_pos = pos
	if moved > MapData.TILE * 2:
		moved = 0.0
	_walked += moved
	if moved > 0.0 and _walked >= MapData.TILE * 0.9:
		_walked = 0.0
		_step(map, Vector2i(((pos + Vector2.ONE * MapData.TILE * 0.5) / MapData.TILE).floor()))
	_bump_wait = maxf(0.0, _bump_wait - delta)
	if dir != Vector2i.ZERO and not blocked and moved == 0.0 and _bump_wait <= 0.0:
		var cell := Vector2i((pos / MapData.TILE).round())
		var front := map.tile_at(cell + dir)
		if not MapDef.WALKABLE.contains(front):
			_bump_wait = 0.45
			play("bump", randf_range(0.93, 1.05), -3.0)
	if not _in_view:
		_ambient(delta, map, night)


func _step(map: MapDef, cell: Vector2i) -> void:
	if map.theme == "cueva":
		vary("step_cave", 3)
		return
	match map.tile_at(cell):
		",":
			vary("step_tall", 3)
		".":
			vary("step_grass", 3)
		"=":
			vary("step_path", 3)
		"B":
			play("step_bridge", randf_range(0.9, 1.1))
		"f":
			play("step_flowers", randf_range(0.9, 1.15))
		"r", "X":
			play("step_rug", randf_range(0.9, 1.1))
		"D":
			play("door", 1.1, -4.0)
		_:
			vary("step_wood", 3)


func _ambient(delta: float, map: MapDef, night: bool) -> void:
	_ambient_wait -= delta
	if _ambient_wait > 0.0:
		return
	_ambient_wait = randf_range(3.5, 9.0)
	var pitch := randf_range(0.9, 1.12)
	if map.theme == "cueva":
		if randf() < 0.8:
			play("drip", pitch, -4.0)
		else:
			play("cave_rumble", pitch, -4.0)
	elif map.kind != "exterior":
		if map.id.begins_with("laboratorio") or map.id.begins_with("lab_") or map.id.begins_with("poketch") or map.id.begins_with("tv_"):
			play("clock_hum", pitch, -6.0)
	elif map.id.begins_with("lago") and randf() < 0.5:
		play("water", pitch)
	elif night:
		var r := randf()
		if r < 0.7:
			play("cricket", pitch, -3.0)
			_ambient_wait = randf_range(1.0, 3.0)
		else:
			play("owl" if r < 0.85 else "wind", pitch, -3.0)
	elif randf() < 0.85:
		play("bird%d" % randi_range(1, 4), pitch, -4.0)
	else:
		play("wind", pitch, -5.0)
