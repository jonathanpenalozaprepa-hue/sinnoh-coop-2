class_name PlayerView
extends Node2D
## Representacion visual de un jugador: sprite pixel art con 4 direcciones y ciclo de paso,
## sombra, nombre y marcador del jugador local. No decide nada: interpola hacia la
## posicion que envia el servidor. Si faltan los PNG, dibuja un cuadrado de color.

const SCALE := 2.0                 # px de mundo por texel
const FRAME_W := 16
const FRAME_H := 24
const WALK_MS := 140
const FEET_ROWS := 7               # filas de la hierba que tapa los pies
## Claves de los personajes no jugadores (hoja res://assets/char_<clave>.png).
const NPC_KEYS := ["kid_m", "kid_f", "old_m", "old_f", "man", "woman", "worker", "assistant", "prof", "rival_m", "rival_f", "vera", "cintia", "nurse",
	"youngster", "lass", "schoolkid", "schoolkid_f", "preschooler", "ace_m", "ace_f", "lady", "gentleman", "hiker", "fisher", "fisher_f", "bug_catcher", "camper", "picnicker", "swimmer_m", "swimmer_f", "cyclist", "roughneck", "scientist", "officer", "black_belt", "worker_f", "chef", "waiter", "hex_maniac", "channeler", "psychic", "veteran", "veteran_f", "bird_keeper", "painter", "musician", "grunt_m", "grunt_f", "commander_venus", "commander_ceres", "clown", "pokemaniac", "cosplayer"]
## Elementos de escena que no son personas: se dibujan con codigo (no hay hoja PNG).
const PROP_KEYS := ["bird", "case", "pc", "ball", "rock", "arbolito"]
## Cuerpos elegibles de los protagonistas: 0 = chico, 1 = chica.
const BODIES := ["m", "f"]
const WALK_CYCLE := [1, 0, 2, 0]   # columnas de la hoja: 0 quieto, 1 paso A, 2 paso B

var peer_id := 0
var label_text := ""
var body_color := Color.WHITE
var is_local := false
var skin := 0
## Mapa en el que esta (para saber si pisa hierba alta). Lo asigna World.
var map: MapDef = null

var _tex: Texture2D = null
var _prop := ""                    # "bird" | "case" si es un elemento de escena dibujado con codigo
var _vis := Vector2.ZERO           # posicion suave (sin redondear)
var _target := Vector2.ZERO
var _facing := Vector2i.DOWN
var _moving := false
var _has_state := false
var _riding := false


static func color_for(index: int) -> Color:
	if index == 0:
		return Color(0.90, 0.30, 0.25)
	return Color(0.25, 0.55, 0.95)


## Ruta de la hoja de un protagonista: hueco 0 = anfitrion, 1 = invitado; cuerpo 0 = chico, 1 = chica (-1 = aun sin elegir).
static func sheet_path(slot: int, body: int) -> String:
	var who := "host" if slot == 0 else "guest"
	return "res://assets/char_%s_%s.png" % [who, BODIES[clampi(body, 0, 1)]]


static func npc_sheet_path(key: String) -> String:
	return "res://assets/char_%s.png" % (key if NPC_KEYS.has(key) else "man")


func setup(id: int, label: String, color: Color, local: bool, skin_index: int = 0, body: int = -1) -> void:
	peer_id = id
	label_text = label
	body_color = color
	is_local = local
	skin = skin_index
	set_body(body)


## Cambia el aspecto (chico/chica) del protagonista.
func set_body(body: int) -> void:
	_tex = load(sheet_path(skin, body)) as Texture2D
	queue_redraw()


## Personaje no jugador: se queda quieto y mira hacia donde diga el mapa.
func setup_npc(label: String, sprite_key: String) -> void:
	peer_id = 0
	label_text = label
	is_local = false
	if PROP_KEYS.has(sprite_key) or sprite_key.begins_with("life:"):
		_prop = sprite_key
		_tex = null
	else:
		_tex = load(npc_sheet_path(sprite_key)) as Texture2D
	queue_redraw()


## Cambia de sitio de golpe, sin deslizarse (puertas).
func teleport(pos: Vector2) -> void:
	_vis = pos
	_target = pos
	position = pos
	_has_state = true
	queue_redraw()


func set_facing(f: Vector2i) -> void:
	_facing = f
	queue_redraw()


func set_riding(on: bool) -> void:
	if on != _riding:
		_riding = on
		queue_redraw()


## Bicicleta dibujada a codigo: de lado, dos ruedas; de frente o de espaldas, una.
func _draw_bike(ts: float) -> void:
	var tyre := Color(0.10, 0.10, 0.14)
	var frame := Color(0.85, 0.22, 0.20)
	var y := ts - 7.0
	if _facing.x != 0:
		var front := 27.0 if _facing.x > 0 else 5.0
		for x in [5.0, 27.0]:
			draw_arc(Vector2(x, y), 6.0, 0.0, TAU, 20, tyre, 2.5)
		draw_polyline(PackedVector2Array([Vector2(5.0, y), Vector2(14.0, y - 8.0), Vector2(27.0, y), Vector2(16.0, y), Vector2(5.0, y)]), frame, 2.0)
		draw_line(Vector2(front, y), Vector2(front, y - 13.0), frame, 2.0)
		draw_line(Vector2(front - 3.0, y - 13.0), Vector2(front + 3.0, y - 13.0), tyre, 2.0)
	else:
		draw_rect(Rect2(14.0, y - 7.0, 4.0, 13.0), tyre)
		draw_line(Vector2(8.0, y - 8.0), Vector2(24.0, y - 8.0), frame, 2.5)


func apply_state(pos: Vector2, facing: Vector2i, moving: bool) -> void:
	_target = pos
	if not _has_state:
		_vis = pos
		position = pos
		_has_state = true
	if facing != _facing or moving != _moving:
		_facing = facing
		_moving = moving
		queue_redraw()


func _process(delta: float) -> void:
	if _vis.distance_to(_target) > MapData.TILE * 3:
		_vis = _target
	else:
		_vis = _vis.lerp(_target, minf(1.0, delta * 20.0))
	# se ajusta a la rejilla de texels para que el pixel art no "tiemble"
	position = (_vis / SCALE).round() * SCALE
	if _moving or is_local or _prop == "bird":
		queue_redraw()


func _row_for(f: Vector2i) -> int:
	if f.x < 0:
		return 1
	if f.x > 0:
		return 2
	if f.y < 0:
		return 3
	return 0


func _draw() -> void:
	var ts := float(MapData.TILE)
	# sombra
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(ts * 0.5 + cos(a) * 11.0, ts - 4.0 + sin(a) * 4.0))
	draw_colored_polygon(pts, Color(0.05, 0.08, 0.05, 0.30))

	var ms := Time.get_ticks_msec()
	if _prop == "bird":
		_draw_bird(ts, ms)
		return
	if _prop == "case":
		_draw_case(ts)
		return
	if _prop == "pc":
		_draw_pc(ts)
		return
	if _prop == "rock":
		draw_texture_rect_region(TileArt.texture(), Rect2(0.0, 0.0, ts, ts), TileArt.region("cave_boulder"))
		return
	if _prop.begins_with("life:"):
		LifeArt.draw_prop(self, _prop.substr(5), ts)
		return
	if _prop == "arbolito":
		draw_rect(Rect2(ts * 0.42, ts * 0.65, ts * 0.16, ts * 0.3), Color("6a4a30"))
		for c in [[0.5, 0.3, 0.3], [0.3, 0.52, 0.26], [0.7, 0.52, 0.26]]:
			draw_circle(Vector2(c[0], c[1]) * ts, c[2] * ts, Color("2f6b3a"))
			draw_circle(Vector2(c[0] - 0.05, c[1] - 0.07) * ts, c[2] * ts * 0.55, Color("4f9a52"))
		return
	if _prop == "ball":
		_draw_item(ts)
		return
	if _tex != null:
		var col := 0
		if _moving:
			col = int(WALK_CYCLE[int(ms / WALK_MS) % WALK_CYCLE.size()])
		var src := Rect2(col * FRAME_W, _row_for(_facing) * FRAME_H, FRAME_W, FRAME_H)
		var dst := Rect2(0.0, ts - FRAME_H * SCALE - (6.0 if _riding else 0.0), FRAME_W * SCALE, FRAME_H * SCALE)
		if _riding and _facing.y < 0:
			_draw_bike(ts)
		draw_texture_rect_region(_tex, dst, src)
		if _riding and _facing.y >= 0:
			_draw_bike(ts)
		_draw_grass_feet(ts, ms)
	else:
		draw_rect(Rect2(6, 6, 20, 20), body_color)
		draw_rect(Rect2(6, 6, 20, 20), Color.BLACK, false, 2.0)
		draw_circle(Vector2(16, 16) + Vector2(_facing) * 8.0, 3.0, Color.WHITE)

	# nombre y marcador del jugador local
	var font := ThemeDB.fallback_font
	var name_pos := Vector2(-64.0, -ts * 0.5 - 6.0)
	if not label_text.is_empty():
		draw_string_outline(font, name_pos, label_text, HORIZONTAL_ALIGNMENT_CENTER, ts + 128.0, 12, 5, Color(0.05, 0.07, 0.16, 0.9))
		draw_string(font, name_pos, label_text, HORIZONTAL_ALIGNMENT_CENTER, ts + 128.0, 12, Color(1.0, 0.97, 0.88))
	if is_local:
		var bob := sin(float(ms) / 180.0) * 2.0
		var cx := ts * 0.5
		var top := -ts * 0.5 - 28.0 + bob
		var dark := PackedVector2Array([Vector2(cx - 7.0, top - 1.0), Vector2(cx + 7.0, top - 1.0), Vector2(cx, top + 9.0)])
		var gold := PackedVector2Array([Vector2(cx - 5.0, top + 1.0), Vector2(cx + 5.0, top + 1.0), Vector2(cx, top + 7.0)])
		draw_colored_polygon(dark, Color(0.08, 0.10, 0.22))
		draw_colored_polygon(gold, Color(0.98, 0.80, 0.30))


## Cuando se camina por hierba alta, las hojas tapan los pies.
func _draw_grass_feet(ts: float, ms: int) -> void:
	var tile := Vector2i((position + Vector2(ts, ts) * 0.5) / ts)
	if map == null or map.tile_at(tile) != ",":
		return
	var atlas := TileArt.texture()
	if atlas == null:
		return
	var src := TileArt.region("tgrass_feet_%d" % (int(ms / 450) % 2))
	if src.size.x <= 0.0:
		return
	var h := float(FEET_ROWS) * SCALE
	draw_texture_rect_region(atlas, Rect2(0.0, ts - h, ts, h), src)


## Un ave en vuelo (parvada de las escenas). Dibujo propio y generico: cuerpo gris pardo, vientre claro, alas que baten.
func _draw_bird(ts: float, ms: int) -> void:
	var seed_phase := float(int(position.x + position.y * 3.0) % 97) * 0.13
	var bob := sin(float(ms) / 170.0 + seed_phase) * 3.0
	var flap := sin(float(ms) / 65.0 + seed_phase * 2.0)
	var dir := -1.0 if _facing.x < 0 else 1.0
	var cx := ts * 0.5
	var cy := ts * 0.5 - 2.0 + bob
	var ground := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		ground.append(Vector2(cx + cos(a) * 9.0, ts - 5.0 + sin(a) * 3.0))
	draw_colored_polygon(ground, Color(0.05, 0.08, 0.05, 0.28))
	var body := PackedVector2Array()
	for i in 16:
		var a2 := TAU * float(i) / 16.0
		body.append(Vector2(cx + cos(a2) * 10.0, cy + sin(a2) * 6.5))
	draw_colored_polygon(body, Color(0.42, 0.37, 0.40))
	var belly := PackedVector2Array()
	for i in 12:
		var a3 := TAU * float(i) / 12.0
		belly.append(Vector2(cx + cos(a3) * 6.5 * 0.9, cy + 2.0 + sin(a3) * 3.2))
	draw_colored_polygon(belly, Color(0.86, 0.84, 0.80))
	var wing_y := cy - 4.0 - flap * 9.0
	var wing := PackedVector2Array([Vector2(cx - 3.0 * dir, cy - 2.0), Vector2(cx - 12.0 * dir, wing_y), Vector2(cx + 5.0 * dir, cy - 3.0)])
	draw_colored_polygon(wing, Color(0.30, 0.27, 0.32))
	var wing2_y := cy - 4.0 + flap * 5.0
	var wing2 := PackedVector2Array([Vector2(cx - 1.0 * dir, cy - 2.0), Vector2(cx + 9.0 * dir, wing2_y), Vector2(cx + 6.0 * dir, cy - 2.0)])
	draw_colored_polygon(wing2, Color(0.36, 0.32, 0.36))
	var head := Vector2(cx + 10.0 * dir, cy - 3.0)
	draw_circle(head, 5.0, Color(0.42, 0.37, 0.40))
	var beak := PackedVector2Array([head + Vector2(4.0 * dir, -1.0), head + Vector2(10.0 * dir, 1.0), head + Vector2(4.0 * dir, 3.0)])
	draw_colored_polygon(beak, Color(0.96, 0.72, 0.28))
	draw_circle(head + Vector2(1.5 * dir, -1.5), 1.3, Color(0.08, 0.08, 0.10))


## Objeto tirado en el suelo.
func _draw_item(ts: float) -> void:
	var c := Vector2(ts * 0.5, ts - 10.0)
	draw_circle(c, 7.0, Color(0.10, 0.10, 0.14))
	draw_circle(c, 5.5, Color(0.93, 0.93, 0.95))
	draw_rect(Rect2(c.x - 5.0, c.y - 5.0, 10.0, 5.0), Color(0.85, 0.22, 0.20))
	draw_line(c + Vector2(-6.0, 0.0), c + Vector2(6.0, 0.0), Color(0.10, 0.10, 0.14), 2.0)


## El PC de los Centros Pokemon: monitor sobre un mueble.
func _draw_pc(ts: float) -> void:
	draw_rect(Rect2(4.0, ts - 14.0, 24.0, 12.0), Color(0.35, 0.38, 0.48))
	draw_rect(Rect2(5.0, ts - 34.0, 22.0, 20.0), Color(0.15, 0.18, 0.26))
	draw_rect(Rect2(7.0, ts - 32.0, 18.0, 14.0), Color(0.40, 0.78, 0.92))
	draw_rect(Rect2(8.0, ts - 10.0, 16.0, 3.0), Color(0.78, 0.83, 0.90))


## El maletin de la historia: caja plateada con asa, dos cierres dorados y una etiqueta.
func _draw_case(ts: float) -> void:
	var x := 5.0
	var y := ts - 22.0
	draw_rect(Rect2(x, y + 4.0, 22.0, 15.0), Color(0.15, 0.18, 0.26))
	draw_rect(Rect2(x + 1.0, y + 5.0, 20.0, 13.0), Color(0.62, 0.68, 0.78))
	draw_rect(Rect2(x + 1.0, y + 5.0, 20.0, 4.0), Color(0.78, 0.83, 0.90))
	draw_rect(Rect2(x + 8.0, y, 6.0, 4.0), Color(0.15, 0.18, 0.26), false, 2.0)
	draw_rect(Rect2(x + 3.0, y + 10.0, 3.0, 3.0), Color(0.95, 0.78, 0.30))
	draw_rect(Rect2(x + 16.0, y + 10.0, 3.0, 3.0), Color(0.95, 0.78, 0.30))
	draw_rect(Rect2(x + 8.0, y + 11.0, 6.0, 4.0), Color(0.96, 0.95, 0.90))
