class_name TrainerData
extends RefCounted
## Entrenadores del mapa (sin contar gimnasio ni historia). Nombres y dialogos propios.
## "double": combate de gimnasio, siempre entre los dos. "helper": companero del lider (sus Pokemon van aparte).
## "alias": personaje que al hablarle inicia el combate de otro. Un Pokemon puede llevar sus ataques.
## "sight": casillas que ve en linea recta (0 = solo al hablarle). "team": [[especie, nivel], ...].

const LIST: Array = [
	{"id": "r202_nico", "map": "ruta_202", "tile": [12, 8], "facing": "derecha", "sight": 4, "sprite": "youngster", "name": "Joven Nico",
		"intro": "¡Llevo toda la mañana esperando un rival!", "after": "Tengo que entrenar más en la hierba.",
		"team": [["starly", 8]]},
	{"id": "r202_marta", "map": "ruta_202", "tile": [18, 22], "facing": "derecha", "sight": 4, "sprite": "lass", "name": "Chica Marta",
		"intro": "Mis Pokémon son más que bonitos. ¡Mira!", "after": "Vaya, pegan fuerte.",
		"team": [["bidoof", 8]]},
	{"id": "r202_hugo", "map": "ruta_202", "tile": [12, 33], "facing": "derecha", "sight": 4, "sprite": "youngster", "name": "Joven Hugo",
		"intro": "Por aquí no se pasa sin combatir.", "after": "Bueno, sí se pasa.",
		"team": [["burmy", 8]]},

	{"id": "esc_leo", "map": "escuela", "tile": [4, 8], "facing": "derecha", "sight": 0, "sprite": "schoolkid", "name": "Alumno Leo",
		"intro": "Hoy estudiamos ventajas de tipo. ¡Practiquemos!", "after": "Apuntado: no subestimarte.",
		"team": [["abra", 10], ["psyduck", 10]]},
	{"id": "esc_iris", "map": "escuela", "tile": [11, 8], "facing": "izquierda", "sight": 0, "sprite": "schoolkid_f", "name": "Alumna Iris",
		"intro": "Saqué diez en teoría. Ahora la práctica.", "after": "La teoría no lo cubría todo.",
		"team": [["shellos", 10], ["cherubi", 10]]},

	{"id": "r203_bruno", "map": "ruta_203", "tile": [6, 8], "facing": "abajo", "sight": 3, "sprite": "youngster", "name": "Joven Bruno",
		"intro": "¡Alto ahí! Quiero ver ese equipo.", "after": "Tu equipo está en forma.",
		"team": [["kricketot", 11], ["zubat", 10]]},
	{"id": "r203_lola", "map": "ruta_203", "tile": [20, 5], "facing": "abajo", "sight": 3, "sprite": "lass", "name": "Chica Lola",
		"intro": "Desde aquí arriba te vi venir.", "after": "La próxima vez te veré perder.",
		"team": [["psyduck", 12]]},
	{"id": "r203_ivan", "map": "ruta_203", "tile": [22, 9], "facing": "arriba", "sight": 3, "sprite": "youngster", "name": "Joven Iván",
		"intro": "Mis puños y los de mi compañero están listos.", "after": "Toca hacer flexiones.",
		"team": [["machop", 12]]},
	{"id": "r203_sara", "map": "ruta_203", "tile": [43, 8], "facing": "abajo", "sight": 3, "sprite": "lass", "name": "Chica Sara",
		"intro": "Ya casi llegas a Ciudad Pirita. ¡Casi!", "after": "Suerte en el gimnasio.",
		"team": [["bidoof", 10], ["budew", 10], ["starly", 10], ["abra", 10]]},
	{"id": "r203_dario", "map": "ruta_203", "tile": [30, 16], "facing": "arriba", "sight": 3, "sprite": "camper", "name": "Campista Darío",
		"intro": "Acampé aquí para pillar entrenadores.", "after": "Vuelvo a mi fogata.",
		"team": [["shinx", 12]]},
	{"id": "r203_nora", "map": "ruta_203", "tile": [36, 12], "facing": "derecha", "sight": 4, "sprite": "picnicker", "name": "Dominguera Nora",
		"intro": "Un combate antes del almuerzo abre el apetito.", "after": "Ahora sí tengo hambre.",
		"team": [["wurmple", 10], ["beautifly", 11], ["nidoran_f", 12]]},

	{"id": "pp_ramon", "map": "puerta_pirita_2", "tile": [21, 4], "facing": "abajo", "sight": 3, "sprite": "hiker", "name": "Montañero Ramón",
		"intro": "En la oscuridad se entrena mejor.", "after": "Me has deslumbrado.",
		"team": [["geodude", 13], ["onix", 13], ["zubat", 12]]},
	{"id": "pp_elena", "map": "puerta_pirita_2", "tile": [6, 18], "facing": "derecha", "sight": 5, "sprite": "picnicker", "name": "Excursionista Elena",
		"intro": "Bajé buscando rocas y encontré un rival.", "after": "Me quedo con las rocas.",
		"team": [["psyduck", 13], ["nosepass", 13]]},

	{"id": "ga_aurelio", "map": "galeria_antigua", "tile": [6, 12], "facing": "derecha", "sight": 4, "sprite": "veteran", "name": "Veterano Aurelio",
		"intro": "Pocos llegan a esta galería. Demuestra por qué.", "after": "Te has ganado estar aquí.",
		"team": [["graveler", 16], ["machoke", 16], ["golbat", 17]]},
	{"id": "ga_celia", "map": "galeria_antigua", "tile": [19, 12], "facing": "izquierda", "sight": 4, "sprite": "assistant", "name": "Investigadora Celia",
		"intro": "Mis muestras no se tocan sin combatir.", "after": "Anotaré este resultado.",
		"team": [["kadabra", 16], ["lairon", 16], ["cranidos", 17]]},

	{"id": "gym_1", "map": "gimnasio_pirita", "tile": [6, 9], "facing": "derecha", "sight": 3, "sprite": "youngster", "name": "Joven Montañero Teo",
		"double": true, "intro": "¡Para llegar al líder primero hay que escalar por mí!", "after": "Me quedé sin cima.",
		"team": [["geodude", 13], ["sandshrew", 13]]},
	{"id": "gym_2", "map": "gimnasio_pirita", "tile": [9, 7], "facing": "izquierda", "sight": 3, "sprite": "black_belt", "name": "Karateka Jun",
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

	# --- camino de la segunda medalla y Ruta 218
	{"id": "r204_dani", "map": "ruta_204", "tile": [15, 27], "facing": "arriba", "sight": 3, "sprite": "youngster", "name": "Joven Dani", "intro": "¡Jubileo quedó atrás! Aquí empieza lo bueno.", "after": "Lo bueno eras tú.", "team": [["shinx", 9]]},
	{"id": "r204_pili", "map": "ruta_204", "tile": [15, 15], "facing": "derecha", "sight": 3, "sprite": "lass", "name": "Chica Pili", "intro": "Huele a flores y a combate.", "after": "Solo huele a flores ya.", "team": [["budew", 9]]},
	{"id": "r204_efren", "map": "ruta_204", "tile": [16, 8], "facing": "abajo", "sight": 3, "sprite": "camper", "name": "Campista Efrén", "intro": "Antes de la cueva, un calentamiento.", "after": "Me calentaron de más.", "team": [["magikarp", 10]]},
	{"id": "paso_omar", "map": "paso_devastado", "tile": [11, 15], "facing": "derecha", "sight": 3, "sprite": "hiker", "name": "Montañero Omar", "intro": "En la oscuridad también se combate.", "after": "Vi las estrellas.", "team": [["geodude", 10], ["onix", 11]]},
	{"id": "paso_elsa", "map": "paso_devastado", "tile": [20, 6], "facing": "abajo", "sight": 3, "sprite": "picnicker", "name": "Exploradora Elsa", "intro": "¡Cuidado! Los derrumbes no son lo único que cae.", "after": "Caí yo.", "team": [["zubat", 11], ["sandshrew", 11]]},
	{"id": "r204n_tere", "map": "ruta_204_norte", "tile": [20, 22], "facing": "izquierda", "sight": 3, "sprite": "lass", "name": "Chica Tere", "intro": "Mis flores muerden.", "after": "Quedaron marchitas.", "team": [["budew", 10], ["cherubi", 12]]},
	{"id": "r204n_beto", "map": "ruta_204_norte", "tile": [11, 13], "facing": "derecha", "sight": 3, "sprite": "youngster", "name": "Joven Beto", "intro": "Te reto entre las flores.", "after": "Me quedo oliéndolas.", "team": [["wurmple", 11], ["kricketot", 12]]},
	{"id": "prado_nico", "map": "prado_aromaflor", "tile": [14, 12], "facing": "abajo", "sight": 3, "sprite": "bug_catcher", "name": "Cazabichos Nico", "intro": "La miel atrae a mis favoritos.", "after": "Mis bichos quieren merendar.", "team": [["wurmple", 12], ["cascoon", 12], ["beautifly", 13]]},
	{"id": "prado_g1", "map": "prado_aromaflor", "tile": [21, 15], "facing": "izquierda", "sight": 4, "sprite": "grunt_m", "name": "Recluta Galaxia", "intro": "¡La miel es propiedad del Equipo Galaxia!", "after": "Quédense su miel.", "team": [["glameow", 12], ["zubat", 12]]},
	{"id": "prado_g2", "map": "prado_aromaflor", "tile": [29, 13], "facing": "derecha", "sight": 4, "sprite": "grunt_f", "name": "Recluta Galaxia", "intro": "Niños fuera. Esto es trabajo serio.", "after": "Informaré de esto... o no.", "team": [["stunky", 13], ["zubat", 12]]},
	{"id": "r205_caro", "map": "ruta_205", "tile": [17, 38], "facing": "derecha", "sight": 4, "sprite": "picnicker", "name": "Excursionista Caro", "intro": "El puente está cerca. ¡Gánense el paso!", "after": "Pasen, pasen.", "team": [["roselia", 15]]},
	{"id": "r205_teo", "map": "ruta_205", "tile": [22, 33], "facing": "abajo", "sight": 3, "sprite": "fisher", "name": "Pescador Teo", "intro": "El río me dio dos buenos compañeros.", "after": "Volveré a pescar.", "team": [["ponyta", 15]]},
	{"id": "r205_fede", "map": "ruta_205", "tile": [21, 13], "facing": "abajo", "sight": 3, "sprite": "camper", "name": "Campista Fede", "intro": "Encendí la fogata y esperé rivales.", "after": "Se apagó la fogata.", "team": [["geodude", 13], ["geodude", 14], ["geodude", 15]]},
	{"id": "r205_ana", "map": "ruta_205", "tile": [17, 7], "facing": "derecha", "sight": 3, "sprite": "lass", "name": "Chica Ana", "intro": "El bosque está ahí. ¿Van preparados?", "after": "Van de sobra.", "team": [["bidoof", 14], ["pachirisu", 14]]},
	{"id": "valle_g1", "map": "valle_eolico", "tile": [12, 17], "facing": "izquierda", "sight": 4, "sprite": "grunt_m", "name": "Recluta Galaxia", "intro": "¡La Central está cerrada al público!", "after": "La comandante se enfadará.", "team": [["zubat", 13], ["glameow", 13]]},
	{"id": "valle_g2", "map": "valle_eolico", "tile": [21, 14], "facing": "abajo", "sight": 3, "sprite": "grunt_f", "name": "Recluta Galaxia", "intro": "Nadie toca esa puerta.", "after": "Bueno, tóquenla.", "team": [["stunky", 14], ["glameow", 14]]},
	{"id": "central_g", "map": "central_eolica", "tile": [8, 8], "facing": "abajo", "sight": 4, "sprite": "grunt_m", "name": "Recluta Galaxia", "intro": "¿Cómo llegaron hasta aquí?", "after": "La salida... ¿era por allá?", "team": [["zubat", 14], ["stunky", 14]]},
	{"id": "central_marte", "until": 19, "map": "central_eolica", "tile": [9, 4], "facing": "abajo", "sight": 0, "sprite": "commander_venus", "name": "Comandante Venus", "double": true, "intro": "Vienen de dos en dos. Qué tierno. ¡No les tendré piedad!", "after": "Ya tenemos la energía que queríamos. Nos vamos.", "team": [["zubat", 15], ["glameow", 17]], "helper": {"name": "Recluta Galaxia", "team": [["stunky", 15], ["zubat", 15]]}},
	{"id": "bosque_leo", "map": "bosque_vetusto", "tile": [22, 46], "facing": "arriba", "sight": 3, "sprite": "bug_catcher", "name": "Cazabichos Bruno", "intro": "¡Este bosque es mío y de mis bichos!", "after": "Se lo presto.", "team": [["wurmple", 13], ["silcoon", 15], ["beautifly", 17]]},
	{"id": "bosque_sol", "map": "bosque_vetusto", "tile": [10, 36], "facing": "derecha", "sight": 3, "sprite": "channeler", "name": "Médium Sol", "intro": "Los árboles me dijeron que vendrían.", "after": "No me dijeron que ganarían.", "team": [["meditite", 17]]},
	{"id": "bosque_raul", "map": "bosque_vetusto", "tile": [19, 23], "facing": "abajo", "sight": 3, "sprite": "man", "name": "Ranger Raúl", "intro": "Nadie cruza sin estar en forma.", "after": "Están en forma.", "team": [["wurmple", 13], ["cascoon", 15], ["dustox", 17]]},
	{"id": "bosque_lia", "map": "bosque_vetusto", "tile": [28, 28], "facing": "derecha", "sight": 3, "sprite": "kid_f", "name": "Gemela Lía", "intro": "Mi hermana y yo perdimos el camino. ¡Combatan!", "after": "Ahora perdimos dos cosas.", "team": [["abra", 17]]},
	{"id": "bosque_hugo", "map": "bosque_vetusto", "tile": [38, 22], "facing": "izquierda", "sight": 3, "sprite": "worker", "name": "Leñador Hugo", "intro": "Talo leña y rivales.", "after": "Hoy solo leña.", "team": [["pachirisu", 16]]},
	{"id": "bosque_eva", "map": "bosque_vetusto", "tile": [25, 9], "facing": "abajo", "sight": 3, "sprite": "lass", "name": "Chica Eva", "intro": "La salida está cerca, pero yo estoy antes.", "after": "Sigan derecho.", "team": [["burmy", 15], ["burmy", 15]]},
	{"id": "r205n_pau", "map": "ruta_205_norte", "tile": [22, 24], "facing": "arriba", "sight": 3, "sprite": "fisher", "name": "Pescador Ciro", "intro": "En este estanque entreno cada día.", "after": "Mañana más.", "team": [["magikarp", 10], ["magikarp", 12], ["magikarp", 14], ["magikarp", 14], ["magikarp", 16], ["magikarp", 18]]},
	{"id": "r205n_mia", "map": "ruta_205_norte", "tile": [25, 18], "facing": "derecha", "sight": 3, "sprite": "lass", "name": "Chica Mía", "intro": "¡Vetusta está al lado! Último reto.", "after": "Saluden a Gardenia.", "team": [["magikarp", 15], ["goldeen", 17], ["magikarp", 15]]},
	{"id": "gv_1", "map": "gimnasio_vetusta", "tile": [9, 13], "facing": "abajo", "sight": 3, "sprite": "schoolkid_f", "name": "Alumna Flora", "double": true, "intro": "El jardín tiene guardianas. ¡Yo soy la primera!", "after": "La segunda es más dura.", "team": [["bellsprout", 17, ["razor_leaf", "acid", "sleep_powder", "leech_seed"], {"item": "sitrus_berry", "nat": 15, "ab": 0}], ["wooper", 17, ["bubble_beam", "mud_shot", "yawn", "protect"], {"item": "rawst_berry", "nat": 7, "ab": 0}]]},
	{"id": "gv_2", "map": "gimnasio_vetusta", "tile": [10, 9], "facing": "abajo", "sight": 3, "sprite": "woman", "name": "Jardinera Hiedra", "double": true, "intro": "Regar, podar y combatir.", "after": "Me podaron.", "team": [["budew", 18, ["mega_drain", "stun_spore", "growth", "synthesis"], {"item": "chesto_berry", "nat": 15, "ab": 0}], ["nuzleaf", 18, ["razor_leaf", "feint_attack", "leech_seed", "protect"], {"item": "sitrus_berry", "nat": 3, "ab": 0}]]},
	{"id": "gv_3", "map": "gimnasio_vetusta", "tile": [9, 5], "facing": "abajo", "sight": 0, "sprite": "schoolkid", "name": "Alumno Laurel", "double": true, "intro": "Soy la última rama antes de la líder.", "after": "Se quebró la rama.", "team": [["skiploom", 18, ["leech_seed", "razor_leaf", "sleep_powder", "synthesis"], {"item": "sitrus_berry", "nat": 13, "ab": 0}], ["geodude", 18, ["magnitude", "rock_throw", "defense_curl", "protect"], {"item": "sitrus_berry", "nat": 3, "ab": 0}], ["weepinbell", 19, ["mega_drain", "acid", "stun_spore", "synthesis"], {"item": "sitrus_berry", "nat": 20, "ab": 0}]]},
	{"id": "gym_gardenia", "map": "gimnasio_vetusta", "tile": [9, 3], "facing": "abajo", "sight": 0, "sprite": "rival_f", "name": "Líder Gardenia", "double": true, "intro": "¡Qué bien, vienen dos! Mis plantas y las de Iris los esperan.", "after": "La Medalla Bosque es suya. Cuídenla como a una planta.", "team": [["grotle", 20, ["razor_leaf", "bite", "leech_seed", "withdraw"], {"item": "sitrus_berry", "nat": 8, "ab": 0}], ["roselia", 20, ["mega_drain", "sludge_bomb", "stun_spore", "synthesis"], {"item": "chesto_berry", "nat": 15, "ab": 0}], ["cherrim", 21, ["sunny_day", "razor_leaf", "leech_seed", "quick_attack"], {"item": "sitrus_berry", "nat": 5, "ab": 0}], ["lombre", 22, ["mega_drain", "bubble_beam", "feint_attack", "protect"], {"item": "sitrus_berry", "nat": 20, "ab": 0}]], "helper": {"name": "Ayudante Iris", "team": [["gligar", 19, ["mud_slap", "quick_attack", "bug_bite", "protect"], {"item": "sitrus_berry", "nat": 8, "ab": 0}], ["ponyta", 19, ["flame_wheel", "double_kick", "agility", "ember"], {"item": "sitrus_berry", "nat": 13, "ab": 2}], ["onix", 20, ["rock_tomb", "mud_shot", "screech", "rock_throw"], {"item": "sitrus_berry", "nat": 8, "ab": 0}]]}},
	{"id": "gal_g1", "map": "edificio_galaxia", "tile": [7, 12], "facing": "derecha", "sight": 4, "sprite": "grunt_m", "name": "Recluta Galaxia", "intro": "¡Alto! Este edificio es nuestro.", "after": "Por ahora.", "team": [["zubat", 18], ["stunky", 19]]},
	{"id": "gal_g2", "map": "edificio_galaxia", "tile": [10, 8], "facing": "izquierda", "sight": 4, "sprite": "grunt_f", "name": "Recluta Galaxia", "intro": "La comandante no recibe visitas.", "after": "Pasen sin avisar.", "team": [["glameow", 19], ["zubat", 19]]},
	{"id": "gal_jupiter", "map": "edificio_galaxia", "tile": [9, 3], "facing": "abajo", "sight": 0, "sprite": "commander_ceres", "name": "Comandante Ceres", "double": true, "intro": "Así que ustedes estorbaron en la Central. Se acabó.", "after": "Disfruten su victoria. El universo nuevo vendrá igual.", "team": [["zubat", 20], ["stunky", 22]], "helper": {"name": "Recluta Galaxia", "team": [["glameow", 19], ["stunky", 19]]}},
	{"id": "r218_memo", "map": "ruta_218", "tile": [40, 8], "facing": "arriba", "sight": 3, "sprite": "fisher", "name": "Pescador Memo", "intro": "Mientras no cruces, pesca un combate.", "after": "Se me escapó la presa.", "team": [["remoraid", 19], ["remoraid", 19], ["remoraid", 20], ["gyarados", 21], ["remoraid", 21]]},
	{"id": "r218_ola", "map": "ruta_218", "tile": [10, 11], "facing": "abajo", "sight": 3, "sprite": "swimmer_f", "name": "Nadadora Ola", "intro": "¡Cruzaron el mar! Eso merece un reto.", "after": "Nadan mejor que yo.", "team": [["mantyke", 22], ["machoke", 24]]},
	{"id": "central_marte_ayu", "until": 19, "alias": "central_marte", "map": "central_eolica", "tile": [8, 4], "facing": "abajo", "sight": 0, "sprite": "grunt_f", "name": "Recluta Galaxia", "intro": "", "after": "Yo cubro a mi compañera. Buen combate.", "team": []},
	{"id": "gym_gardenia_ayu", "alias": "gym_gardenia", "map": "gimnasio_vetusta", "tile": [8, 3], "facing": "abajo", "sight": 0, "sprite": "assistant", "name": "Ayudante Iris", "intro": "", "after": "Yo cubro a mi compañera. Buen combate.", "team": []},
	{"id": "gal_jupiter_ayu", "alias": "gal_jupiter", "map": "edificio_galaxia", "tile": [8, 3], "facing": "abajo", "sight": 0, "sprite": "grunt_f", "name": "Recluta Galaxia", "intro": "", "after": "Yo cubro a mi compañera. Buen combate.", "team": []},
	{"id": "pp_diana", "map": "puerta_pirita_1", "tile": [15, 13], "facing": "arriba", "sight": 3, "sprite": "picnicker", "name": "Excursionista Diana", "intro": "Esta entrada es mi sitio de acampada.", "after": "Recojo y me voy.", "team": [["bidoof", 11]]},
	{"id": "pp_curro", "map": "puerta_pirita_1", "tile": [6, 6], "facing": "abajo", "sight": 3, "sprite": "camper", "name": "Campista Curro", "intro": "¿Vienes de la ruta? Pues otra vez a combatir.", "after": "Necesito descansar.", "team": [["starly", 10], ["shinx", 10]]},
	{"id": "r204n_liv", "map": "ruta_204_norte", "tile": [22, 8], "facing": "abajo", "sight": 3, "sprite": "kid_f", "name": "Gemelas Lu y Vi", "intro": "¡Somos dos y vosotros también!", "after": "Empate de ánimos, no de combate.", "team": [["pachirisu", 12], ["pachirisu", 12]]},
	{"id": "r205_nicolas", "map": "ruta_205", "tile": [13, 35], "facing": "abajo", "sight": 3, "sprite": "hiker", "name": "Montañero Nicolás", "intro": "Mi Onix necesita estirarse.", "after": "Ya se estiró bastante.", "team": [["onix", 15]]},
	{"id": "r205_kelsi", "map": "ruta_205", "tile": [29, 16], "facing": "abajo", "sight": 3, "sprite": "black_belt", "name": "Karateka Kenia", "intro": "¡En guardia!", "after": "Buena técnica.", "team": [["machop", 16]]},
	{"id": "r205_karina", "map": "ruta_205", "tile": [15, 29], "facing": "abajo", "sight": 3, "sprite": "picnicker", "name": "Excursionista Karina", "intro": "Mi compañero adora este río.", "after": "Seguiremos entrenando.", "team": [["piplup", 15]]},
	{"id": "r205_zacarias", "map": "ruta_205", "tile": [13, 18], "facing": "abajo", "sight": 3, "sprite": "camper", "name": "Campista Zacarías", "intro": "Mira la cola de mi Aipom.", "after": "La tiene caída.", "team": [["aipom", 15]]},
	{"id": "r205n_jose", "map": "ruta_205_norte", "tile": [9, 11], "facing": "arriba", "sight": 3, "sprite": "fisher", "name": "Pescador José", "intro": "Hoy picó algo bueno.", "after": "No tan bueno.", "team": [["goldeen", 18]]},
	{"id": "bosque_elias", "map": "bosque_vetusto", "tile": [14, 8], "facing": "arriba", "sight": 3, "sprite": "channeler", "name": "Médium Elías", "intro": "Sentí pasos entre la niebla.", "after": "Se me nubló la mente.", "team": [["abra", 17]]},
	{"id": "bosque_raquel", "map": "bosque_vetusto", "tile": [12, 42], "facing": "arriba", "sight": 3, "sprite": "channeler", "name": "Médium Raquel", "intro": "Mi mente y la de mi Psyduck son una.", "after": "A los dos nos duele la cabeza.", "team": [["psyduck", 17]]},
	{"id": "r218_toni", "map": "ruta_218", "tile": [43, 5], "facing": "abajo", "sight": 3, "sprite": "musician", "name": "Guitarrista Toni", "intro": "¡Escuchen mi solo!", "after": "Desafiné.", "team": [["kricketune", 23], ["magnemite", 23]]},
	{"id": "r218_miguel", "map": "ruta_218", "tile": [37, 5], "facing": "arriba", "sight": 3, "sprite": "fisher", "name": "Pescador Miguel", "intro": "Saqué dos monstruos del mar.", "after": "Vuelven al agua.", "team": [["gyarados", 23], ["gyarados", 23]]},
	{"id": "r207_anton", "map": "ruta_207", "tile": [12, 28], "facing": "derecha", "sight": 3, "sprite": "camper", "name": "Campista Antón", "intro": "¡Esta cuesta calienta las piernas!", "after": "Y a mí el orgullo.", "team": [["chimchar", 22]]},
	{"id": "r207_laura", "map": "ruta_207", "tile": [17, 24], "facing": "izquierda", "sight": 3, "sprite": "picnicker", "name": "Excursionista Laura", "intro": "Desde arriba se ve toda Pirita.", "after": "Seguiré mirando.", "team": [["pachirisu", 22]]},
	{"id": "r207_agustin", "map": "ruta_207", "tile": [12, 20], "facing": "derecha", "sight": 3, "sprite": "youngster", "name": "Joven Agustín", "intro": "Bajé rodando y sigo con ganas.", "after": "Ya no tantas.", "team": [["buizel", 18], ["luxio", 18], ["gligar", 21]]},
	{"id": "r207_justo", "map": "ruta_207", "tile": [17, 14], "facing": "izquierda", "sight": 3, "sprite": "hiker", "name": "Montañero Justo", "intro": "La montaña pone a prueba a cualquiera.", "after": "Han pasado la prueba.", "team": [["geodude", 20], ["nosepass", 20]]},
	{"id": "r207_quique", "map": "ruta_207", "tile": [12, 10], "facing": "derecha", "sight": 3, "sprite": "hiker", "name": "Montañero Quique", "intro": "Aquí las piedras no se acaban.", "after": "Las mías sí.", "team": [["geodude", 17], ["geodude", 17], ["onix", 19], ["geodude", 19]]},
	{"id": "r207_elena", "map": "ruta_207", "tile": [17, 6], "facing": "izquierda", "sight": 3, "sprite": "black_belt", "name": "Karateka Helena", "intro": "Entreno subiendo esta ruta cada día.", "after": "Mañana subiré dos veces.", "team": [["machop", 21], ["meditite", 21]]},
]


static func get_trainer(id: String) -> Dictionary:
	for t in LIST:
		if str(t["id"]) == id:
			return t
	return {}


static func team_of(id: String, boost: int = 0) -> Array:
	var t := get_trainer(id)
	var out: Array = _specs(t.get("team", []), 0 if t.has("helper") else -1)
	if t.has("helper"):
		out.append_array(_specs(t["helper"]["team"], 1))
	if boost > 0:
		for d in out:
			d["level"] = mini(100, int(d["level"]) + boost)
			var next := BattleData.level_evolution(str(d["species"]), int(d["level"]))
			while next != "":
				d["species"] = next
				next = BattleData.level_evolution(next, int(d["level"]))
	return out


## Se puede pedir revancha: entrenadores sueltos de las rutas (ni gimnasio, ni historia, ni reclutas).
static func rematchable(id: String) -> bool:
	var t := get_trainer(id)
	return not t.is_empty() and int(t.get("sight", 0)) > 0 and not t.get("double", false) and not t.has("helper") \
		and not str(t["name"]).begins_with("Recluta")


static func _specs(team: Array, owner: int) -> Array:
	var out: Array = []
	for e in team:
		var d := {"species": str(e[0]), "level": int(e[1])}
		if (e as Array).size() > 2:
			d["moves"] = (e[2] as Array).duplicate()
		if (e as Array).size() > 3:
			var extra: Dictionary = e[3]
			d["item"] = str(extra.get("item", ""))
			d["nat"] = int(extra.get("nat", 0))
			if extra.has("ab"):
				d["ab"] = int(extra["ab"])
		if owner >= 0:
			d["owner"] = owner
		out.append(d)
	return out
