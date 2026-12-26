class_name TrainerData
extends RefCounted
## Entrenadores del mapa (sin contar gimnasio ni historia). Nombres y dialogos propios.
## "double": combate de gimnasio, siempre entre los dos. "helper": companero del lider (sus Pokemon van aparte).
## "alias": personaje que al hablarle inicia el combate de otro. Un Pokemon puede llevar sus ataques.
## "sight": casillas que ve en linea recta (0 = solo al hablarle). "team": [[especie, nivel], ...].

const LIST: Array = [
	{"id": "r202_nico", "map": "ruta_202", "tile": [12, 8], "facing": "derecha", "sight": 4, "sprite": "kid_m", "name": "Joven Nico",
		"intro": "¡Llevo toda la mañana esperando un rival!", "after": "Tengo que entrenar más en la hierba.",
		"team": [["starly", 7], ["rattata", 7]]},
	{"id": "r202_marta", "map": "ruta_202", "tile": [18, 22], "facing": "derecha", "sight": 4, "sprite": "kid_f", "name": "Chica Marta",
		"intro": "Mis Pokémon son más que bonitos. ¡Mira!", "after": "Vaya, pegan fuerte.",
		"team": [["budew", 7], ["shinx", 8]]},
	{"id": "r202_hugo", "map": "ruta_202", "tile": [12, 33], "facing": "derecha", "sight": 4, "sprite": "kid_m", "name": "Joven Hugo",
		"intro": "Por aquí no se pasa sin combatir.", "after": "Bueno, sí se pasa.",
		"team": [["bidoof", 7], ["zigzagoon", 7], ["shinx", 8]]},

	{"id": "esc_leo", "map": "escuela", "tile": [4, 8], "facing": "derecha", "sight": 0, "sprite": "kid_m", "name": "Alumno Leo",
		"intro": "Hoy estudiamos ventajas de tipo. ¡Practiquemos!", "after": "Apuntado: no subestimarte.",
		"team": [["abra", 10], ["psyduck", 10]]},
	{"id": "esc_iris", "map": "escuela", "tile": [11, 8], "facing": "izquierda", "sight": 0, "sprite": "kid_f", "name": "Alumna Iris",
		"intro": "Saqué diez en teoría. Ahora la práctica.", "after": "La teoría no lo cubría todo.",
		"team": [["shellos", 10], ["cherubi", 10]]},

	{"id": "r203_bruno", "map": "ruta_203", "tile": [6, 8], "facing": "abajo", "sight": 3, "sprite": "kid_m", "name": "Joven Bruno",
		"intro": "¡Alto ahí! Quiero ver ese equipo.", "after": "Tu equipo está en forma.",
		"team": [["starly", 10], ["ponyta", 11]]},
	{"id": "r203_lola", "map": "ruta_203", "tile": [20, 5], "facing": "abajo", "sight": 3, "sprite": "kid_f", "name": "Chica Lola",
		"intro": "Desde aquí arriba te vi venir.", "after": "La próxima vez te veré perder.",
		"team": [["kricketot", 10], ["kricketune", 11], ["pidgey", 10]]},
	{"id": "r203_ivan", "map": "ruta_203", "tile": [22, 9], "facing": "arriba", "sight": 3, "sprite": "kid_m", "name": "Joven Iván",
		"intro": "Mis puños y los de mi compañero están listos.", "after": "Toca hacer flexiones.",
		"team": [["machop", 11], ["mankey", 11]]},
	{"id": "r203_sara", "map": "ruta_203", "tile": [43, 8], "facing": "abajo", "sight": 3, "sprite": "kid_f", "name": "Chica Sara",
		"intro": "Ya casi llegas a Ciudad Pirita. ¡Casi!", "after": "Suerte en el gimnasio.",
		"team": [["buizel", 11], ["roselia", 11]]},
	{"id": "r203_dario", "map": "ruta_203", "tile": [30, 16], "facing": "arriba", "sight": 3, "sprite": "man", "name": "Campista Darío",
		"intro": "Acampé aquí para pillar entrenadores.", "after": "Vuelvo a mi fogata.",
		"team": [["sandshrew", 11], ["ponyta", 11], ["staravia", 14]]},
	{"id": "r203_nora", "map": "ruta_203", "tile": [36, 12], "facing": "derecha", "sight": 4, "sprite": "woman", "name": "Dominguera Nora",
		"intro": "Un combate antes del almuerzo abre el apetito.", "after": "Ahora sí tengo hambre.",
		"team": [["wurmple", 10], ["beautifly", 11], ["nidoran_f", 12]]},

	{"id": "pp_ramon", "map": "puerta_pirita_2", "tile": [21, 4], "facing": "abajo", "sight": 3, "sprite": "worker", "name": "Montañero Ramón",
		"intro": "En la oscuridad se entrena mejor.", "after": "Me has deslumbrado.",
		"team": [["geodude", 13], ["onix", 13], ["zubat", 12]]},
	{"id": "pp_elena", "map": "puerta_pirita_2", "tile": [6, 18], "facing": "derecha", "sight": 5, "sprite": "woman", "name": "Excursionista Elena",
		"intro": "Bajé buscando rocas y encontré un rival.", "after": "Me quedo con las rocas.",
		"team": [["psyduck", 13], ["nosepass", 13]]},

	{"id": "ga_aurelio", "map": "galeria_antigua", "tile": [6, 12], "facing": "derecha", "sight": 4, "sprite": "old_m", "name": "Veterano Aurelio",
		"intro": "Pocos llegan a esta galería. Demuestra por qué.", "after": "Te has ganado estar aquí.",
		"team": [["graveler", 16], ["machoke", 16], ["golbat", 17]]},
	{"id": "ga_celia", "map": "galeria_antigua", "tile": [19, 12], "facing": "izquierda", "sight": 4, "sprite": "assistant", "name": "Investigadora Celia",
		"intro": "Mis muestras no se tocan sin combatir.", "after": "Anotaré este resultado.",
		"team": [["kadabra", 16], ["lairon", 16], ["cranidos", 17]]},

	{"id": "gym_1", "map": "gimnasio_pirita", "tile": [6, 9], "facing": "derecha", "sight": 3, "sprite": "kid_m", "name": "Joven Montañero Teo",
		"double": true, "intro": "¡Para llegar al líder primero hay que escalar por mí!", "after": "Me quedé sin cima.",
		"team": [["geodude", 13], ["sandshrew", 13]]},
	{"id": "gym_2", "map": "gimnasio_pirita", "tile": [9, 7], "facing": "izquierda", "sight": 3, "sprite": "man", "name": "Karateka Jun",
		"double": true, "intro": "¡La roca se parte con disciplina! ¿Tienen la suya?", "after": "Su disciplina es firme.",
		"team": [["machop", 14], ["makuhita", 14]]},
	{"id": "gym_3", "map": "gimnasio_pirita", "tile": [6, 5], "facing": "derecha", "sight": 3, "sprite": "worker", "name": "Minero Gaspar",
		"double": true, "intro": "Turno terminado. Hora de picar piedra con ustedes.", "after": "El líder los espera al fondo.",
		"team": [["aron", 14], ["onix", 14]]},
	{"id": "gym_roco", "map": "gimnasio_pirita", "tile": [7, 4], "facing": "abajo", "sight": 0, "sprite": "worker", "name": "Líder Roco",
		"double": true, "intro": "Vienen dos, así que no pelearé solo. ¡Muéstrenme que resisten más que la roca!",
		"after": "La Medalla Lignito es suya. Cuídenla.",
		"team": [["geodude", 15, ["rock_throw", "mud_slap", "tackle", "iron_defense"]],
			["aron", 15, ["metal_claw", "rock_throw", "harden", "iron_head"]],
			["onix", 16, ["rock_tomb", "bind", "harden", "mud_slap"]],
			["cranidos", 18, ["headbutt", "pursuit", "take_down", "leer"]]],
		"helper": {"name": "Ayudante Brenda", "team": [["sandshrew", 15, ["dig", "sand_attack", "scratch", "rollout"]],
			["makuhita", 16, ["force_palm", "rock_smash", "harden", "take_down"]]]}},
	{"id": "gym_brenda", "alias": "gym_roco", "map": "gimnasio_pirita", "tile": [8, 4], "facing": "abajo", "sight": 0, "sprite": "assistant",
		"name": "Ayudante Brenda", "intro": "", "after": "Yo cubro sus puntos débiles. Buen combate.", "team": []},
]


static func get_trainer(id: String) -> Dictionary:
	for t in LIST:
		if str(t["id"]) == id:
			return t
	return {}


static func team_of(id: String) -> Array:
	var t := get_trainer(id)
	var out: Array = _specs(t.get("team", []), 0 if t.has("helper") else -1)
	if t.has("helper"):
		out.append_array(_specs(t["helper"]["team"], 1))
	return out


static func _specs(team: Array, owner: int) -> Array:
	var out: Array = []
	for e in team:
		var d := {"species": str(e[0]), "level": int(e[1])}
		if (e as Array).size() > 2:
			d["moves"] = (e[2] as Array).duplicate()
		if owner >= 0:
			d["owner"] = owner
		out.append(d)
	return out
