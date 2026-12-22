extends SceneTree
## Pruebas de la historia: datos de los iniciales, director de escenas (logica pura), guion y mapas.
## Ejecutar:  godot --headless --path . -s tests/test_story.gd

var _fails := 0
var _checks := 0

const ALLOWED_SPEAKERS := ["", "Mamá", "Papá", "Prof. Almendra", "Dalia", "Dante"]
const ALLOWED_HOLES := ["jugador", "companero", "anfitrion", "invitado", "pick_host", "pick_guest", "twin_dante", "twin_dalia"]
const MAX_PAGE := 175


func _init() -> void:
	_test_data()
	_test_script()
	_test_scenes_flow()
	_test_interrupt()
	_test_pick_rules()
	_test_battle_flow()
	_test_world_save()
	_test_story_maps()
	_test_map_texts()
	_test_encounters()
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


# ---------------------------------------------------------------- datos
func _test_data() -> void:
	var ids: Array = StoryData.starter_ids()
	_check(ids.size() == 12, "hay 12 iniciales")
	var seen := {}
	for id in ids:
		_check(not seen.has(id), "inicial repetido: %s" % str(id))
		seen[id] = true
		_check(BattleData.has_species(str(id)), "el inicial %s existe en los datos" % str(id))
		var kind := StoryData.starter_kind(str(id))
		var types: Array = BattleData.species_types(str(id))
		_check(str(types[0]) == kind, "%s: el tipo principal coincide con su fila (%s)" % [str(id), str(types)])
	for r in 4:
		for k in StoryData.KINDS:
			var n := 0
			for s in StoryData.STARTERS:
				if int((s as Dictionary)["region"]) == r and str((s as Dictionary)["kind"]) == str(k):
					n += 1
			_check(n == 1, "region %d tipo %s tiene exactamente un inicial" % [r, str(k)])
	_check(StoryData.is_starter("piplup") and not StoryData.is_starter("starly") and not StoryData.is_starter(""), "is_starter")
	# gemelos: para cada pareja de elecciones distintas, el tipo que le gana y sin repetir
	var bad := 0
	for a in ids:
		for b in ids:
			if a == b:
				continue
			var dante := StoryData.counter_pick(str(a), [a, b])
			var dalia := StoryData.counter_pick(str(b), [a, b, dante])
			var ok := dante != "" and dalia != "" and dante != dalia
			ok = ok and not [a, b].has(dante) and not [a, b].has(dalia)
			ok = ok and StoryData.starter_kind(dante) == str(StoryData.COUNTER[StoryData.starter_kind(str(a))])
			ok = ok and StoryData.starter_kind(dalia) == str(StoryData.COUNTER[StoryData.starter_kind(str(b))])
			if not ok:
				bad += 1
	_check(bad == 0, "los gemelos siempre eligen un inicial libre que le gana al del jugador (%d fallos)" % bad)
	_check(StoryData.counter_pick("turtwig", ["turtwig", "piplup"]) == "chimchar", "contra Turtwig: Chimchar (misma region)")
	_check(StoryData.counter_pick("turtwig", ["turtwig", "chimchar"]) == "charmander", "si esta ocupado, otro de fuego")
	_check(StoryData.counter_pick("chimchar", ["chimchar"]) == "piplup", "contra Chimchar: Piplup")
	_check(StoryData.counter_pick("piplup", ["piplup"]) == "turtwig", "contra Piplup: Turtwig")
	# estado guardado
	var d := StoryData.sanitize(null)
	_check(int(d["step"]) == 0 and (d["picks"] as Array) == ["", ""], "estado por defecto")
	d = StoryData.sanitize({"step": 77, "picks": ["turtwig", "turtwig"], "twins": {"dante": "xyz", "dalia": "piplup"}})
	_check(int(d["step"]) == StoryData.LAST_STEP, "el paso se limita al ultimo")
	_check(str((d["picks"] as Array)[0]) == "turtwig" and str((d["picks"] as Array)[1]) == "", "no se aceptan iniciales repetidos")
	_check(str((d["twins"] as Dictionary)["dante"]) == "" and str((d["twins"] as Dictionary)["dalia"]) == "piplup", "gemelos validados")
	d = StoryData.sanitize({"step": -4, "picks": "hola", "twins": 7})
	_check(int(d["step"]) == 0, "paso negativo -> 0")
	for step in range(0, StoryData.LAST_STEP + 1):
		var tr := StoryData.trigger_for(step)
		_check(tr.has("kind") and tr.has("scene"), "el paso %d tiene disparador" % step)
		if str(tr["kind"]) != "none":
			_check(not StoryScenes.scene(str(tr["scene"])).is_empty(), "el paso %d tiene escena" % step)


# ---------------------------------------------------------------- guion
func _test_script() -> void:
	for name in StoryScenes.all_names():
		var ops: Array = StoryScenes.scene(str(name))
		_check(not ops.is_empty(), "escena %s existe" % str(name))
		_check(str((ops[ops.size() - 1] as Dictionary)["op"]) == "end", "la escena %s termina con end" % str(name))
		var has_step := false
		for op in ops:
			var o: Dictionary = op
			if str(o["op"]) == "step":
				has_step = true
			var texts: Array = []
			var whos: Array = []
			if str(o["op"]) == "say":
				texts.append(str(o["text"]))
				whos.append(str(o["who"]))
			elif str(o["op"]) == "each":
				texts.append_array(o["text"])
				whos.append_array(o["who"])
			for w in whos:
				_check(ALLOWED_SPEAKERS.has(str(w)), "hablante conocido: %s" % str(w))
			for t in texts:
				for page in str(t).split("\n"):
					_check(page.length() <= MAX_PAGE, "pagina corta (%s, %d): %s" % [str(name), page.length(), page.left(40)])
					_check(not page.strip_edges().is_empty(), "no hay paginas vacias en %s" % str(name))
					_check(not page.contains(" anos ") and not page.contains(" senor") and not page.contains("Pokemon"), "ene y tildes en: %s" % page.left(40))
				var rest := str(t)
				while rest.contains("{"):
					var a := rest.find("{")
					var b := rest.find("}", a)
					_check(b > a, "llave cerrada en %s" % str(name))
					if b <= a:
						break
					_check(ALLOWED_HOLES.has(rest.substr(a + 1, b - a - 1)), "marcador conocido: %s" % rest.substr(a, b - a + 1))
					rest = rest.substr(b + 1)
		_check(has_step, "la escena %s avanza el paso" % str(name))


# ---------------------------------------------------------------- recorrido completo
## Ejecuta una escena entera respondiendo como lo harian los clientes. Devuelve todas las ordenes.
func _play(dir: StoryDirector, scene: String, picks: Array = ["turtwig", "piplup"], won: bool = true) -> Array:
	var all: Array = []
	var pending: Array = dir.start(scene)
	var guard := 0
	while guard < 500:
		guard += 1
		all.append_array(pending)
		var next: Array = []
		for c in pending:
			var cd: Dictionary = c
			match str(cd["cmd"]):
				"say":
					next.append_array(dir.ack(0, int(cd["seq"])))
					next.append_array(dir.ack(1, int(cd["seq"])))
				"pick_open":
					next.append_array(dir.pick(0, str(picks[0]))["cmds"])
					next.append_array(dir.pick(1, str(picks[1]))["cmds"])
				"battle":
					dir.battle_ended(won)
					next.append_array(dir.battle_closed(0))
					next.append_array(dir.battle_closed(1))
		if next.is_empty() and dir.running:
			next = dir.tick(30.0)
		pending = next
		if pending.is_empty():
			break
	return all


func _cmds_of(all: Array, kind: String) -> Array:
	var out: Array = []
	for c in all:
		if str((c as Dictionary)["cmd"]) == kind:
			out.append(c)
	return out


func _test_scenes_flow() -> void:
	var expect := {"intro": 1, "lab": 2, "lago": 3, "lago_combate": 4, "lago_fin": 5}
	var dir := StoryDirector.new()
	dir.load_state(StoryData.default_state())
	for name in ["intro", "lab", "lago", "lago_combate", "lago_fin"]:
		var all := _play(dir, str(name))
		_check(not dir.running, "la escena %s termina (running=false)" % str(name))
		_check(dir.step == int(expect[name]), "la escena %s deja el paso %d (queda %d)" % [str(name), int(expect[name]), dir.step])
		var steps := _cmds_of(all, "step")
		_check(steps.size() == 1 and int((steps[0] as Dictionary)["step"]) == int(expect[name]), "%s emite un solo step" % str(name))
		_check(_cmds_of(all, "done").size() == 1, "%s emite done una vez" % str(name))
		_check(_cmds_of(all, "say").size() > 0, "%s tiene dialogos" % str(name))
		if name == "lago":
			var give := _cmds_of(all, "give")
			_check(give.size() == 1, "lago entrega los iniciales")
			if give.size() == 1:
				var g: Dictionary = give[0]
				_check((g["picks"] as Array) == ["turtwig", "piplup"], "se entregan las elecciones de los jugadores")
				var tw: Dictionary = g["twins"]
				_check(str(tw["dante"]) == "chimchar", "Dante contra Turtwig: Chimchar (%s)" % str(tw["dante"]))
				_check(str(tw["dalia"]) == "bulbasaur", "Dalia contra Piplup: Turtwig esta ocupado, toma Bulbasaur (%s)" % str(tw["dalia"]))
			_check(_cmds_of(all, "pick_open").size() == 1 and _cmds_of(all, "pick_close").size() == 1, "se abre y se cierra la eleccion")
			_check(dir.flags.has("aves_jugadores"), "las aves siguen hasta el combate")
		if name == "lago_combate":
			_check(_cmds_of(all, "battle").size() == 1, "lago_combate lanza un combate")
		if name == "intro":
			var says := _cmds_of(all, "say")
			var first: Dictionary = says[0]
			_check((first["who"] as Array) == ["Mamá", "Papá"], "la intro: cada jugador ve a su padre")
			_check(str((first["texts"] as Array)[0]) != str((first["texts"] as Array)[1]), "los textos de la intro son distintos")
		if name == "lab":
			var tps := _cmds_of(all, "tp")
			_check(tps.size() == 2, "lab: entra al laboratorio y sale al pueblo")
			_check(str(((tps[0] as Dictionary)["maps"] as Array)[0]) == "laboratorio" and str(((tps[1] as Dictionary)["maps"] as Array)[0]) == "pueblo", "lab: mapas de los tp")
	# No se puede empezar una escena mientras otra corre
	var d2 := StoryDirector.new()
	d2.load_state(StoryData.default_state())
	_check(not d2.start("intro").is_empty(), "start devuelve ordenes")
	_check(d2.start("lab").is_empty(), "no se empieza otra escena mientras una corre")
	_check(d2.start("no_existe").is_empty(), "escena desconocida")
	var d3 := StoryDirector.new()
	_check(d3.start("intro", [0]).is_empty(), "no arranca con un solo jugador")


# ---------------------------------------------------------------- caidas
func _test_interrupt() -> void:
	# lab: antes de "cp" la reanudacion repite el inicio (con el tp); despues de "cp" sigue desde ahi
	var dir := StoryDirector.new()
	dir.load_state({"step": 1, "picks": ["", ""], "twins": {"dante": "", "dalia": ""}})
	var c := dir.start("lab")
	_check(str((c[0] as Dictionary)["cmd"]) == "tp", "lab empieza con tp")
	dir.interrupt()
	_check(dir.paused and dir.is_locked(), "pausada pero con los controles bloqueados")
	_check(dir.tick(10.0).is_empty(), "en pausa no avanza")
	_check(dir.ack(0, 1).is_empty(), "en pausa no acepta confirmaciones")
	var r := dir.resume()
	_check(not r.is_empty() and str((r[0] as Dictionary)["cmd"]) == "tp", "reanuda desde el principio si aun no habia punto de reanudacion")
	# avanzar hasta pasar el cp
	var more: Array = r
	var guard := 0
	var seen_second_say := false
	while guard < 40 and dir.running:
		guard += 1
		var next: Array = []
		for cmd in more:
			var cd: Dictionary = cmd
			if str(cd["cmd"]) == "say":
				if str((cd["texts"] as Array)[0]).begins_with("Los reuní"):
					seen_second_say = true
				next.append_array(dir.ack(0, int(cd["seq"])))
				next.append_array(dir.ack(1, int(cd["seq"])))
		if seen_second_say:
			break
		if next.is_empty():
			next = dir.tick(10.0)
		more = next
	_check(seen_second_say, "se llego al dialogo posterior al punto de reanudacion")
	dir.interrupt()
	var r2 := dir.resume()
	_check(not r2.is_empty() and str((r2[0] as Dictionary)["cmd"]) == "say" and str(((r2[0] as Dictionary)["texts"] as Array)[0]).begins_with("Los reuní"), "tras el cp la reanudacion sigue desde el dialogo, sin repetir el tp")

	# interrupcion durante la eleccion de inicial: se reinician las elecciones
	var d2 := StoryDirector.new()
	d2.load_state({"step": 2, "picks": ["", ""], "twins": {"dante": "", "dalia": ""}})
	var cmds: Array = d2.start("lago")
	var guard2 := 0
	var in_pick := false
	while guard2 < 60 and not in_pick:
		guard2 += 1
		var nxt: Array = []
		for cmd2 in cmds:
			var cd2: Dictionary = cmd2
			if str(cd2["cmd"]) == "pick_open":
				in_pick = true
			elif str(cd2["cmd"]) == "say":
				nxt.append_array(d2.ack(0, int(cd2["seq"])))
				nxt.append_array(d2.ack(1, int(cd2["seq"])))
		if in_pick:
			break
		if nxt.is_empty():
			nxt = d2.tick(10.0)
		cmds = nxt
	_check(in_pick and d2.wait_kind == "pick", "se llego a la eleccion de inicial")
	var pr := d2.pick(0, "mudkip")
	_check(bool(pr["ok"]), "el anfitrion elige")
	d2.interrupt()
	_check(d2.paused, "pausa durante la eleccion")
	_check(not bool(d2.pick(1, "torchic")["ok"]), "en pausa no se puede elegir")
	var rr := d2.resume()
	var kinds: Array = []
	for cmd3 in rr:
		kinds.append(str((cmd3 as Dictionary)["cmd"]))
	_check(kinds.has("fx") or kinds.has("flags"), "tras la caida se rehace desde el ultimo punto (%s)" % str(kinds))
	# el interrupt de una escena que no corre no hace nada
	var d3 := StoryDirector.new()
	d3.interrupt()
	_check(not d3.paused and d3.resume().is_empty(), "interrupt/resume sin escena no hace nada")


# ---------------------------------------------------------------- elecciones
func _test_pick_rules() -> void:
	var dir := StoryDirector.new()
	dir.load_state({"step": 2, "picks": ["", ""], "twins": {"dante": "", "dalia": ""}})
	_check(not bool(dir.pick(0, "turtwig")["ok"]), "no se elige fuera de la pantalla de iniciales")
	var cmds: Array = dir.start("lago")
	var guard := 0
	while guard < 60 and dir.wait_kind != "pick":
		guard += 1
		var nxt: Array = []
		for cmd in cmds:
			if str((cmd as Dictionary)["cmd"]) == "say":
				nxt.append_array(dir.ack(0, int((cmd as Dictionary)["seq"])))
				nxt.append_array(dir.ack(1, int((cmd as Dictionary)["seq"])))
		if nxt.is_empty():
			nxt = dir.tick(10.0)
		cmds = nxt
	_check(dir.wait_kind == "pick", "esperando elecciones")
	_check(str(dir.pick(0, "starly")["reason"]) == "invalido", "Starly no es inicial")
	_check(str(dir.pick(5, "turtwig")["reason"]) == "no_toca", "hueco invalido")
	var a := dir.pick(0, "turtwig")
	_check(bool(a["ok"]) and (a["cmds"] as Array).size() == 1, "el anfitrion elige Turtwig; falta el invitado")
	_check(str(dir.pick(0, "chimchar")["reason"]) == "ya_elegiste", "no se puede cambiar de elegido")
	_check(str(dir.pick(1, "turtwig")["reason"]) == "ocupado", "el invitado no puede repetir")
	_check(dir.wait_kind == "pick", "sigue esperando")
	var b := dir.pick(1, "piplup")
	_check(bool(b["ok"]), "el invitado elige Piplup")
	var kinds: Array = []
	for c in (b["cmds"] as Array):
		kinds.append(str((c as Dictionary)["cmd"]))
	_check(kinds.has("pick_state") and kinds.has("pick_close") and kinds.has("give"), "al completar se cierra y se entrega (%s)" % str(kinds))
	_check(dir.twins["dante"] == "chimchar", "Dante: Chimchar")


# ---------------------------------------------------------------- combate
func _test_battle_flow() -> void:
	var dir := StoryDirector.new()
	dir.load_state({"step": 3, "picks": ["turtwig", "piplup"], "twins": {"dante": "chimchar", "dalia": "bulbasaur"}})
	var cmds: Array = dir.start("lago_combate")
	var guard := 0
	var got_battle := false
	while guard < 60 and not got_battle:
		guard += 1
		var nxt: Array = []
		for cmd in cmds:
			var cd: Dictionary = cmd
			if str(cd["cmd"]) == "battle":
				got_battle = true
			elif str(cd["cmd"]) == "say":
				nxt.append_array(dir.ack(0, int(cd["seq"])))
				nxt.append_array(dir.ack(1, int(cd["seq"])))
		if got_battle:
			break
		if nxt.is_empty():
			nxt = dir.tick(10.0)
		cmds = nxt
	_check(got_battle and dir.wait_kind == "battle", "esperando el combate")
	dir.interrupt()
	_check(not dir.paused and dir.wait_kind == "battle", "una caida durante el combate no pausa al director (lo maneja el combate)")
	dir.battle_ended(true)
	_check(dir.wait_kind == "closed", "esperando que cierren la pantalla de combate")
	_check(dir.battle_closed(0).is_empty(), "falta el segundo jugador")
	var after := dir.battle_closed(1)
	_check(not after.is_empty(), "al cerrar ambos sigue la escena")
	_check(dir.battle_closed(1).is_empty(), "una confirmacion repetida no hace nada")
	# combate cancelado por tiempo: se repite
	var d2 := StoryDirector.new()
	d2.load_state({"step": 3, "picks": ["turtwig", "piplup"], "twins": {"dante": "chimchar", "dalia": "bulbasaur"}})
	var c2: Array = d2.start("lago_combate")
	var g2 := 0
	var b2 := false
	while g2 < 60 and not b2:
		g2 += 1
		var n2: Array = []
		for cmd in c2:
			var cd2: Dictionary = cmd
			if str(cd2["cmd"]) == "battle":
				b2 = true
			elif str(cd2["cmd"]) == "say":
				n2.append_array(d2.ack(0, int(cd2["seq"])))
				n2.append_array(d2.ack(1, int(cd2["seq"])))
		if b2:
			break
		if n2.is_empty():
			n2 = d2.tick(10.0)
		c2 = n2
	d2.battle_aborted()
	_check(d2.paused, "un combate cancelado pausa la escena")
	var rr := d2.resume()
	_check(not rr.is_empty() and str((rr[0] as Dictionary)["cmd"]) == "battle", "al volver se repite el combate, sin repetir los dialogos")
	# se cae alguien despues de terminar el combate: al volver sigue DESPUES del combate
	d2.battle_ended(true)
	d2.interrupt()
	_check(d2.paused, "caida mientras se cierra el combate")
	var rr2 := d2.resume()
	var has_battle_again := false
	for cmd in rr2:
		if str((cmd as Dictionary)["cmd"]) == "battle":
			has_battle_again = true
	_check(not has_battle_again, "no se repite un combate ya terminado")


# ---------------------------------------------------------------- guardado
func _test_world_save() -> void:
	var w := WorldSave.new_world("Prueba")
	_check(WorldSave.story_step(w) == 0, "mundo nuevo: paso 0")
	_check(not WorldSave.has_team(w, 0) and not WorldSave.has_team(w, 1), "mundo nuevo: sin Pokemon")
	_check(WorldSave.lead_spec(w, 0).is_empty(), "sin equipo no hay primer Pokemon")
	_check(WorldSave.slot_map(w, 0) == "casa_roja" and WorldSave.slot_map(w, 1) == "casa_azul", "cada uno empieza en su casa")
	_check(not WorldSave.give_starters(w, ["turtwig", "turtwig"], {}), "no se entregan iniciales repetidos")
	_check(not WorldSave.give_starters(w, ["turtwig", "starly"], {}), "no se entrega un no-inicial")
	_check(WorldSave.give_starters(w, ["turtwig", "piplup"], {"dante": "chimchar", "dalia": "xx"}), "se entregan los iniciales")
	_check(WorldSave.has_team(w, 0) and WorldSave.has_team(w, 1), "ahora hay equipo")
	var lead := WorldSave.lead_spec(w, 1)
	_check(str(lead["species"]) == "piplup" and int(lead["level"]) == StoryData.STARTER_LEVEL, "el invitado tiene Piplup nivel 5")
	var st: Dictionary = WorldSave.story(w)
	_check(str((st["twins"] as Dictionary)["dante"]) == "chimchar" and str((st["twins"] as Dictionary)["dalia"]) == "", "gemelos guardados (lo invalido se descarta)")
	WorldSave.set_story_step(w, 99)
	_check(WorldSave.story_step(w) == StoryData.LAST_STEP, "el paso se limita")
	# ida y vuelta por el codigo de exportacion
	var code := WorldSave.export_code(w)
	var res := WorldSave.import_code(code)
	_check(bool(res["ok"]), "el codigo de exportacion funciona con la historia")
	if bool(res["ok"]):
		var w2: Dictionary = res["world"]
		_check(WorldSave.story_step(w2) == StoryData.LAST_STEP, "el paso sobrevive a exportar/importar")
		_check(str((WorldSave.lead_spec(w2, 0))["species"]) == "turtwig", "el equipo sobrevive")
	# un mundo antiguo (sin historia y con especies que ya no existen) se repara
	var old := {"format": 1, "world_id": "abcdef1234", "name": "Viejo", "slots": [
		{"player_id": "aaaa1", "name": "A", "map": "pueblo", "tile": [7, 9], "team": [{"species": "brasin", "level": 12}]},
		{"player_id": "", "name": "B", "map": "laboratorio", "tile": [7, 9], "team": []}]}
	var fixed := WorldSave.sanitize(old)
	_check(bool(fixed["ok"]), "un mundo antiguo se acepta")
	if bool(fixed["ok"]):
		var wf: Dictionary = fixed["world"]
		_check(WorldSave.story_step(wf) == 0, "mundo antiguo: la historia empieza en el paso 0")
		_check(not WorldSave.has_team(wf, 0), "mundo antiguo: las especies inventadas ya no existen")
		_check(WorldSave.slot_map(wf, 0) == "pueblo", "mundo antiguo: conserva su posicion")


# ---------------------------------------------------------------- mapas y pasos de la historia
const SCENE_STEP := {"intro": 0, "lab": 1, "lago": 2, "lago_combate": 3, "lago_fin": 4}
const ALL_FLAGS := ["maletin", "aves_jugadores", "aves_gemelos", "aves_profesor"]


func _ctx_all(step: int) -> Dictionary:
	var flags := {}
	for f in ALL_FLAGS:
		flags[f] = true
	return {"step": step, "flags": flags}


## Casillas a las que se llega andando desde `start` (las puertas llevan a otro mapa: no se sigue por ellas).
func _reach(m: MapDef, start: Vector2i, ctx: Dictionary) -> Dictionary:
	var seen := {}
	if not m.is_walkable(start, ctx):
		return seen
	var queue: Array = [start]
	seen[start] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if not m.door_at(cur).is_empty():
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if seen.has(n) or not m.is_walkable(n, ctx):
				continue
			seen[n] = true
			queue.append(n)
	return seen


func _has_all(reach: Dictionary, tiles: Array) -> bool:
	for t in tiles:
		if not reach.has(Vector2i(int((t as Array)[0]), int((t as Array)[1]))):
			return false
	return true


func _test_story_maps() -> void:
	# 1) los teletransportes del guion caen en casillas libres (con todas las marcas visuales puestas)
	for name in StoryScenes.all_names():
		var step: int = int(SCENE_STEP[name])
		var ctx := _ctx_all(step)
		for op in StoryScenes.scene(str(name)):
			var o: Dictionary = op
			if str(o["op"]) != "tp":
				continue
			var maps: Array = o["maps"]
			var tiles: Array = o["tiles"]
			var faces: Array = o["face"]
			_check(maps.size() == 2 and tiles.size() == 2 and faces.size() == 2, "%s: el tp tiene dos destinos" % str(name))
			_check(tiles[0] != tiles[1] or str(maps[0]) != str(maps[1]), "%s: los dos jugadores no caen en la misma casilla" % str(name))
			for i in 2:
				var mid := str(maps[i])
				_check(MapData.is_valid_id(mid), "%s: mapa del tp existe (%s)" % [str(name), mid])
				if not MapData.is_valid_id(mid):
					continue
				var m := MapData.get_map(mid)
				var t := Vector2i(int((tiles[i] as Array)[0]), int((tiles[i] as Array)[1]))
				_check(m.is_walkable(t, ctx), "%s: la casilla %s de %s esta libre en el paso %d" % [str(name), str(t), mid, step])
				_check(["arriba", "abajo", "izquierda", "derecha"].has(str(faces[i])), "%s: direccion conocida (%s)" % [str(name), str(faces[i])])
	# 2) zonas de espera y puertas bloqueadas
	var pueblo := MapData.get_map("pueblo")
	var ruta := MapData.get_map("ruta_201")
	var lago := MapData.get_map("lago_veraz")
	var lab := MapData.get_map("laboratorio")
	for t in [Vector2i(28, 7), Vector2i(29, 7)]:
		_check(str(pueblo.zone_at(t, StoryData.GO_LAB).get("event", "")) == "lab", "zona del laboratorio en %s (paso 1)" % str(t))
		_check(pueblo.zone_at(t, StoryData.GO_LAB + 1).is_empty() and pueblo.zone_at(t, 0).is_empty(), "la zona del laboratorio solo existe en el paso 1")
		var door := pueblo.door_at(t)
		_check(not door.is_empty() and int(door["blocked_until"]) >= StoryData.GO_LAB and int(door["blocked_until"]) < StoryData.GO_LAB + 1, "puerta del laboratorio cerrada hasta el paso 1 en %s" % str(t))
	for t in StoryScenes.LAKE_GATHER:
		var tv := Vector2i(int((t as Array)[0]), int((t as Array)[1]))
		_check(str(lago.zone_at(tv, StoryData.GO_LAKE).get("event", "")) == "lago", "zona de reunion del lago en %s (paso 2)" % str(tv))
		_check(lago.zone_at(tv, 0).is_empty() and lago.zone_at(tv, StoryData.GO_LAKE + 1).is_empty(), "la zona del lago solo existe en el paso 2")
	# 3) alcanzables andando, paso por paso
	for step in range(0, StoryData.LAST_STEP + 1):
		var ctx := _ctx_all(step)
		var r := _reach(pueblo, Vector2i(7, 8), ctx)
		_check(_has_all(r, [[7, 7], [8, 7], [16, 7], [17, 7], [28, 7], [29, 7], [8, 18], [9, 18]]), "paso %d: desde la casa roja se llega a todas las puertas del pueblo" % step)
		_check(_has_all(r, StoryScenes.VILLAGE_LAB_FRONT), "paso %d: se llega al frente del laboratorio" % step)
		var north_open := _has_all(r, [[20, 0], [21, 0]])
		if step <= StoryData.GO_LAB:
			_check(not north_open, "paso %d: los obreros cierran la salida norte" % step)
		else:
			_check(north_open, "paso %d: la salida norte esta abierta" % step)
		var rr := _reach(ruta, Vector2i(14, 43), ctx)
		_check(_has_all(rr, [[14, 45], [15, 45], [0, 18], [0, 19]]), "paso %d: en la Ruta 201 se llega a la vuelta al pueblo y al camino del lago" % step)
		var rl := _reach(lago, Vector2i(34, 13), ctx)
		_check(_has_all(rl, StoryScenes.LAKE_GATHER), "paso %d: del camino de entrada al lago se llega a la zona de reunion" % step)
		_check(_has_all(rl, [[35, 13], [35, 14]]), "paso %d: del lago se puede volver a la ruta" % step)
		for sp in [[7, 9], [8, 9]]:
			var rb := _reach(lab, Vector2i(int(sp[0]), int(sp[1])), ctx)
			_check(_has_all(rb, [[7, 10], [8, 10]]), "paso %d: en el laboratorio se llega a la salida desde %s" % [step, str(sp)])
	# 4) los dos ciclos de la ruta estan conectados con el resto: las salidas llevan al lugar correcto
	for dest in [["pueblo", Vector2i(20, 0), "ruta_201"], ["pueblo", Vector2i(21, 0), "ruta_201"], ["ruta_201", Vector2i(0, 18), "lago_veraz"],
			["ruta_201", Vector2i(0, 19), "lago_veraz"], ["lago_veraz", Vector2i(35, 13), "ruta_201"], ["lago_veraz", Vector2i(35, 14), "ruta_201"],
			["ruta_201", Vector2i(14, 45), "pueblo"], ["ruta_201", Vector2i(15, 45), "pueblo"]]:
		var dm := MapData.get_map(str(dest[0]))
		var dd := dm.door_at(dest[1])
		_check(not dd.is_empty() and str(dd["map"]) == str(dest[2]), "salida %s de %s lleva a %s" % [str(dest[1]), str(dest[0]), str(dest[2])])


func _test_map_texts() -> void:
	var re := RegEx.new()
	re.compile("\\{([a-z_]+)\\}")
	for mid in MapData.ids():
		var m := MapData.get_map(str(mid))
		var all_texts: Array = []
		for t in m.signs:
			all_texts.append(str(m.signs[t]))
		for i in m.npcs.size():
			var n: Dictionary = m.npcs[i]
			var base := str(n["text"])
			_check(base != "", "%s: el NPC %s tiene texto" % [str(mid), str(n["name"])])
			_check(int(n["from"]) <= int(n["to"]), "%s: ventana de %s coherente" % [str(mid), str(n["name"])])
			all_texts.append(base)
			var last_from := -1
			for entry in (n["texts"] as Array):
				var e: Array = entry
				_check(int(e[0]) >= 1 and int(e[0]) <= StoryData.LAST_STEP, "%s: variante de %s en un paso valido (%d)" % [str(mid), str(n["name"]), int(e[0])])
				_check(str(e[1]) != "" and str(e[1]) != base, "%s: la variante de %s cambia el texto" % [str(mid), str(n["name"])])
				_check(int(e[0]) != last_from, "%s: %s no repite el paso de una variante" % [str(mid), str(n["name"])])
				last_from = int(e[0])
				all_texts.append(str(e[1]))
		for txt in all_texts:
			for page in str(txt).split("\n"):
				_check(page.length() <= MAX_PAGE, "%s: pagina corta (%d): %s" % [str(mid), page.length(), page.left(40)])
			for mt in re.search_all(str(txt)):
				_check(ALLOWED_HOLES.has(mt.get_string(1)), "%s: marcador conocido {%s}" % [str(mid), mt.get_string(1)])
	# los tres NPC de la historia cambian de texto al avanzar (y vuelven al base si no hay variante)
	var labm := MapData.get_map("laboratorio")
	var checked := 0
	for i in labm.npcs.size():
		if str((labm.npcs[i] as Dictionary)["name"]) == "Nora":
			_check(labm.npc_text(i, 0) != labm.npc_text(i, 2), "Nora cambia de texto despues de la escena del lago")
			checked += 1
	_check(checked == 1, "hay una Nora en el laboratorio")


func _test_encounters() -> void:
	for mid in MapData.ids():
		var m := MapData.get_map(str(mid))
		var grass := 0
		for row in m.rows:
			grass += str(row).count(",")
		_check((grass > 0) == (not m.encounters.is_empty()), "%s: hay hierba alta si y solo si hay tabla de encuentros (hierba=%d, tabla=%d)" % [str(mid), grass, m.encounters.size()])
		for e in m.encounters:
			var ed: Dictionary = e
			_check(BattleData.has_species(str(ed["species"])), "%s: la especie %s existe" % [str(mid), str(ed["species"])])
			_check(int(ed["min"]) >= 2 and int(ed["min"]) <= int(ed["max"]) and int(ed["max"]) <= StoryData.STARTER_LEVEL, "%s: niveles %d-%d razonables" % [str(mid), int(ed["min"]), int(ed["max"])])
			_check(int(ed["weight"]) > 0, "%s: peso positivo" % str(mid))
		if not m.encounters.is_empty():
			var seen := {}
			for k in 40:
				var got := m.pick_encounter(float(k) / 40.0, float((k * 7) % 40) / 40.0)
				_check(not got.is_empty(), "%s: siempre sale un Pokemon salvaje" % str(mid))
				if not got.is_empty():
					seen[str(got["species"])] = true
			_check(seen.size() == m.encounters.size(), "%s: salen todas las especies de la tabla" % str(mid))

