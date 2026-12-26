class_name WorldItems
extends RefCounted
## Objetos del mapa (a la vista u ocultos), regalos de personajes y el intercambio. Cada jugador los recoge
## por separado (slot "taken"). Los lugares siguen a Pokemon Platino.

const GROUND := [
	{"id": "g_ruta_203_tm09", "map": "ruta_203", "tile": [23, 4], "item": "tm09", "hidden": true},
	{"id": "g_puerta_1_tm70", "map": "puerta_pirita_1", "tile": [27, 2], "item": "tm70", "hidden": false},
	{"id": "g_puerta_2_tm01", "map": "puerta_pirita_2", "tile": [17, 3], "item": "tm01", "hidden": false},
	{"id": "g_mina_2_tm39", "map": "mina_pirita_2", "tile": [29, 20], "item": "tm39", "hidden": false},
	{"id": "g_ruta_201_tiny_mushroom", "map": "ruta_201", "tile": [24, 39], "item": "tiny_mushroom", "hidden": true},
	{"id": "g_ruta_202_potion", "map": "ruta_202", "tile": [13, 6], "item": "potion", "hidden": false},
	{"id": "g_ciudad_jubileo_stardust", "map": "ciudad_jubileo", "tile": [24, 35], "item": "stardust", "hidden": true},
	{"id": "g_ciudad_jubileo_potion", "map": "ciudad_jubileo", "tile": [36, 14], "item": "potion", "hidden": false},
	{"id": "g_escuela_x_attack", "map": "escuela", "tile": [14, 3], "item": "x_attack", "hidden": true},
	{"id": "g_ruta_203_ball", "map": "ruta_203", "tile": [10, 5], "item": "ball", "hidden": false},
	{"id": "g_ruta_203_repel", "map": "ruta_203", "tile": [22, 4], "item": "repel", "hidden": false},
	{"id": "g_ruta_203_x_defense", "map": "ruta_203", "tile": [36, 7], "item": "x_defense", "hidden": false},
	{"id": "g_ciudad_pirita_dire_hit", "map": "ciudad_pirita", "tile": [33, 27], "item": "dire_hit", "hidden": false},
	{"id": "g_ciudad_pirita_yellow_shard", "map": "ciudad_pirita", "tile": [29, 27], "item": "yellow_shard", "hidden": false},
	{"id": "g_ciudad_pirita_heart_scale", "map": "ciudad_pirita", "tile": [31, 29], "item": "heart_scale", "hidden": true},
	{"id": "g_ciudad_pirita_pearl", "map": "ciudad_pirita", "tile": [24, 29], "item": "pearl", "hidden": true},
	{"id": "g_mina_pirita_1_ball", "map": "mina_pirita_1", "tile": [22, 17], "item": "ball", "hidden": false},
	{"id": "g_mina_pirita_2_escape_rope", "map": "mina_pirita_2", "tile": [5, 19], "item": "escape_rope", "hidden": false},
	{"id": "g_mina_pirita_1_metal_coat", "map": "mina_pirita_1", "tile": [24, 16], "item": "metal_coat", "hidden": false},
	{"id": "g_mina_pirita_2_potion", "map": "mina_pirita_2", "tile": [27, 7], "item": "potion", "hidden": false},
]
## [mapa, personaje] -> regalo de una sola vez. "needs": hace falta tener esa especie en el equipo.
const GIFTS := [
	{"id": "f_201", "map": "ruta_201", "npc": "Mía", "item": "potion", "text": "Trabajo en la tienda Pokémon.\nToma una muestra gratis."},
	{"id": "f_esc", "map": "escuela", "npc": "Tito", "item": "potion", "text": "Ya estudié las Pociones. Te regalo una."},
	{"id": "f_rod", "map": "ciudad_jubileo", "npc": "Bruno", "key": "old_rod",
		"text": "¡Pescar es lo mejor! Toma mi Caña Vieja.\nMira hacia el agua y úsala desde la Mochila."},
	{"id": "f_claw", "map": "casa_jubileo_1", "npc": "Reportera Inés", "item": "quick_claw",
		"text": "Con esta Garra Rápida tu Pokémon atacará antes.\nDásela desde la Mochila."},
	{"id": "f_dusk", "map": "casa_pirita_3", "npc": "Señora Vega", "item": "dusk_ball", "text": "Para las cuevas oscuras, una Ocaso Ball."},
	{"id": "f_heal", "map": "casa_pirita_1", "npc": "Capataz Hugo", "item": "heal_ball", "needs": "geodude",
		"text": "¡Ese Geodude se ve fuerte! Toma una Sana Ball.", "no": "Enséñame un Geodude y te doy algo."},
	{"id": "f_great", "map": "casa_pirita_2", "npc": "Coleccionista Ema", "item": "great_ball", "text": "Tengo de sobra. Toma una Super Ball."},
	{"id": "f_case", "map": "tv_jubileo", "npc": "Asistente Vale", "key": "estuche", "step": StoryData.DONE,
		"text": "¡Ustedes ahuyentaron al Equipo Galaxia!\nTomen este estuche para los accesorios de sus Pokémon."},
	{"id": "f_memo", "map": "poketch", "npc": "Presidente", "key": "memo", "step": StoryData.DONE,
		"text": "Ayudaron al profesor. ¡Eso merece un premio!\nLes instalo el Bloc de notas en el Pokétch.\nÁbranlo desde la Mochila."},
	{"id": "f_super", "map": "ciudad_pirita", "npc": "Cargador Memo", "item": "super_potion", "text": "La mina cansa. Toma una Superpoción."},
]
## Intercambio de Ciudad Pirita: das un Machop y recibes a Kazza, un Abra con una Baya Aranja.
const TRADE := {"id": "trade_kazza", "map": "casa_pirita_4", "npc": "Don Eusebio", "give": "machop", "get": "abra",
	"nick": "Kazza", "item": "oran_berry"}
## Cuevas: a donde lleva la Cuerda Huida (mapa exterior al que se sale).
const CAVE_EXITS := {"puerta_pirita_1": "ruta_203", "puerta_pirita_2": "ruta_203", "mina_pirita_1": "ciudad_pirita",
	"mina_pirita_2": "ciudad_pirita", "galeria_antigua": "ciudad_pirita"}


static func ground_at(map_id: String, tile: Vector2i) -> Dictionary:
	for g in GROUND:
		if str(g["map"]) == map_id and Vector2i(int(g["tile"][0]), int(g["tile"][1])) == tile:
			return g
	return {}


static func gift_of(map_id: String, npc: String) -> Dictionary:
	for g in GIFTS:
		if str(g["map"]) == map_id and str(g["npc"]) == npc:
			return g
	return {}
