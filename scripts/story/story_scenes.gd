class_name StoryScenes
extends RefCounted
## Guion del capitulo 1, como DATOS (lista de operaciones). Lo ejecuta StoryDirector; aqui no hay logica.
##
## Operaciones:
##   say    {who, text}                  mismo texto para los dos (una pagina por linea); espera a que ambos lo cierren
##   each   {who: [a, b], text: [a, b]}  cada jugador ve el suyo (anfitrion, invitado)
##   tp     {maps: [a, b], tiles: [[x, y], [x, y]], face: [a, b], sec}   mueve a los jugadores (con fundido)
##   flags  {set: {marca: bool}, clear: bool}   marcas visuales (aves, maletin...) que muestran u ocultan personajes
##   fx     {name: shake|flash|banner|fade, text, sec}
##   wait   {sec}
##   cp     {}                           punto de reanudacion: si alguien se cae, la escena sigue desde aqui
##   pick   {}                           pantalla de eleccion de inicial; espera a que ambos elijan
##   twins  {}                           los gemelos eligen el inicial que le gana a cada jugador
##   give   {}                           entrega los iniciales (nivel 5) y guarda
##   battle {kind}                       combate de la historia; espera a que termine y se cierre en ambos
##   step   {to}                         avanza el paso de la historia y guarda
##   end    {}
##   gift   {items: {id: n}, balls, money, keys: [..], take: [..]}   entrega a cada jugador y guarda
## En los textos: {jugador} {companero} {anfitrion} {invitado} {pick_host} {pick_guest} {twin_dante} {twin_dalia}.
##
## Coordenadas (casillas): laboratorio (7,9)-(8,9) = frente a la salida; pueblo (28,8)-(29,8) = frente al laboratorio;
## lago (14,5)-(14,6) = zona de reunion junto al profesor.

const LAB_ARRIVE := [[7, 9], [8, 9]]
const VILLAGE_LAB_FRONT := [[28, 8], [29, 8]]
const LAKE_GATHER := [[14, 5], [14, 6]]

const PROF := "Prof. Almendra"


static func scene(name: String) -> Array:
	match name:
		"intro":
			return _intro()
		"lab":
			return _lab()
		"lago":
			return _lago()
		"lago_combate":
			return _lago_combate()
		"lago_fin":
			return _lago_fin()
		"gemelos":
			return _gemelos()
		"serbal":
			return _serbal()
		"casa":
			return _casa()
		"captura":
			return _captura()
		"paquete":
			return _paquete()
		"poketch":
			return _poketch()
		"rivales":
			return _rivales()
		"golpe_roca":
			return _golpe_roca()
		"mina":
			return _mina()
		"medalla":
			return _medalla()
		"galaxia":
			return _galaxia()
	return []


static func all_names() -> Array:
	return ["intro", "lab", "lago", "lago_combate", "lago_fin", "gemelos",
		"serbal", "casa", "captura", "paquete", "poketch", "rivales", "golpe_roca", "mina", "medalla", "galaxia"]


static func _say(who: String, text: String) -> Dictionary:
	return {"op": "say", "who": who, "text": text}


static func _intro() -> Array:
	return [
		{"op": "flags", "clear": true},
		{"op": "tp", "maps": ["casa_roja", "casa_azul"], "tiles": [[5, 7], [6, 7]], "face": ["arriba", "arriba"], "sec": 0.7},
		{"op": "cp"},
		{"op": "fx", "name": "banner", "text": "Capítulo 1\nEl maletín del Lago Veraz", "sec": 2.6},
		{"op": "each", "who": ["Mamá", "Papá"], "text": [
			"¡{jugador}! Por fin te levantas.\nHace un rato pasó Nora, la asistente del Profesor Almendra, y dejó un recado.\nEl profesor tiene una gran noticia para ti y para {companero}.\nTe espera en su laboratorio, en la calle principal. ¡No lo hagas esperar!\nY {jugador}... cuídense mucho los dos.",
			"Buenos días, {jugador}. Dormiste como un tronco.\nNora, la asistente del Profesor Almendra, vino a avisar: el profesor tiene una gran noticia para ti y para {companero}.\nDijo que los espera en su laboratorio. Vayan juntos, ¿de acuerdo?\nY recuerda: dos cabezas piensan mejor que una.",
		]},
		{"op": "step", "to": 1},
		{"op": "end"},
	]


static func _lab() -> Array:
	return [
		{"op": "tp", "maps": ["laboratorio", "laboratorio"], "tiles": LAB_ARRIVE, "face": ["arriba", "arriba"], "sec": 0.8},
		_say("Dalia", "¡Ya llegaron! ¡Qué alegría verlos!\nYo soy Dalia, y él es mi hermano gemelo, Dante."),
		_say("Dante", "Hmpf. Llegan tarde. Llevamos un buen rato esperando de pie.\nEl profesor casi se va sin ustedes."),
		_say("Dalia", "¡Dante! Acaban de llegar. No seas gruñón."),
		_say("Dante", "Solo digo la verdad."),
		_say(PROF, "Tranquilos, tranquilos. No hace falta discutir.\nTodavía estamos a tiempo."),
		{"op": "cp"},
		_say(PROF, "Los reuní porque esta mañana recibí un aviso muy interesante.\nVarios vecinos aseguran haber visto una luz extraña sobre el Lago Veraz, al oeste de la Ruta 201.\nHay rumores de que un Pokémon legendario se ha dejado ver por esa zona.\nQuiero comprobarlo con mis propios ojos, y quiero que los cuatro me acompañen.\nUstedes dos, salgan del pueblo por el camino del norte y tomen el desvío hacia el oeste. Nosotros los esperaremos junto al lago.\n¡No se distraigan por el camino!"),
		_say("Dalia", "¡Nos vemos allá!"),
		{"op": "tp", "maps": ["pueblo", "pueblo"], "tiles": VILLAGE_LAB_FRONT, "face": ["abajo", "abajo"], "sec": 0.8},
		{"op": "step", "to": 2},
		{"op": "end"},
	]


static func _lago() -> Array:
	return [
		{"op": "flags", "clear": true},
		_say(PROF, "Aquí estamos: el Lago Veraz. Dicen que son las aguas más tranquilas de toda la región.\nSegún la leyenda, aquí vive Mesprit, una criatura legendaria.\nSe cuenta que nació de las emociones de la gente, y que solo se muestra ante quien tiene un corazón sincero.\nPocos la han visto. Por eso, cuando los vecinos hablaron de una luz rosada sobre el agua, vine enseguida."),
		{"op": "cp"},
		_say("Dalia", "¡Profesor! ¡Profesor! ¡Miren lo que encontré entre los arbustos!"),
		{"op": "flags", "set": {"maletin": true}},
		_say("Dalia", "Es un maletín. ¡Tiene una etiqueta con el nombre del Profesor Serbal!"),
		_say(PROF, "¿Serbal? Es un colega que vive en Pueblo Arena. ¿Qué hace su maletín aquí?\nVeamos qué hay dentro...\n¡Seis Poké Balls! ¡Y todas tienen un Pokémon!"),
		_say("Dante", "¿Seis Pokémon? ¿Quién dejaría algo así tirado entre los arbustos?"),
		{"op": "cp"},
		{"op": "fx", "name": "shake", "sec": 0.9},
		{"op": "flags", "set": {"aves_jugadores": true}},
		_say("", "¡Frrrr! Una parvada de Starly salió de entre los árboles y se lanzó sobre ustedes."),
		_say(PROF, "¡Cuidado! ¡Son Starly salvajes y están muy alterados!\n¡Rápido! ¡Tomen uno de mis Pokémon o uno de los que están en el maletín!\n¡Es la única forma de defendernos!"),
		{"op": "pick"},
		{"op": "twins"},
		{"op": "give"},
		{"op": "step", "to": 3},
		{"op": "end"},
	]


static func _lago_combate() -> Array:
	return [
		{"op": "tp", "maps": ["lago_veraz", "lago_veraz"], "tiles": LAKE_GATHER, "face": ["izquierda", "izquierda"], "sec": 0.6},
		{"op": "flags", "set": {"maletin": true, "aves_jugadores": true}},
		_say(PROF, "¡Muy bien! ¡Ahora, a defenderse!\n¡Ordenen sus ataques, yo me encargo del resto de la parvada!"),
		_say("Dalia", "Yo me quedo con {twin_dalia}. ¡Vamos, Dante!"),
		_say("Dante", "Yo elijo a {twin_dante}. ¡No pienso perder contra unos pájaros!"),
		{"op": "battle", "kind": "lago"},
		{"op": "cp"},     # tras el combate, si alguien se cae la escena no repite la pelea
		{"op": "flags", "set": {"aves_jugadores": false}},
		{"op": "fx", "name": "flash", "sec": 0.5},
		{"op": "flags", "set": {"aves_gemelos": true}},
		_say("", "Mientras tanto, Dante y Dalia, espalda con espalda, se enfrentaron a otros dos Starly."),
		_say("Dalia", "¡Lo logramos! Fue gracias a que nos cubrimos el uno al otro."),
		_say("Dante", "Obvio que ganamos. Aunque... admito que cubrirnos ayudó."),
		{"op": "flags", "set": {"aves_gemelos": false}},
		{"op": "flags", "set": {"aves_profesor": true}},
		_say("", "Y el Profesor Almendra, él solo, tuvo que enfrentarse a otros tres Starly. Los hizo huir sin esfuerzo."),
		{"op": "flags", "set": {"aves_profesor": false}},
		{"op": "step", "to": 4},
		{"op": "end"},
	]


static func _gemelos() -> Array:
	return [
		{"op": "tp", "maps": ["laboratorio", "laboratorio"], "tiles": LAB_ARRIVE, "face": ["arriba", "arriba"], "sec": 0.6},
		{"op": "cp"},
		_say("Dante", "Un momento. ¿Creen que van a irse así, sin más?
El profesor les confió el maletín. Quiero ver si de verdad pueden cuidarlo."),
		_say("Dalia", "Lo que mi hermano quiere decir es que se muere por combatir.
¡Y yo también! Dos contra dos, ¿qué les parece?"),
		_say("Dante", "¡{twin_dante}, adelante!"),
		_say("Dalia", "¡Vamos, {twin_dalia}!"),
		{"op": "battle", "kind": "gemelos"},
		{"op": "cp"},
		_say("Dante", "Hmpf... No estuvo mal. La próxima vez no tendré piedad."),
		_say("Dalia", "¡Fue divertidísimo! Se cubren muy bien entre ustedes.
Nos veremos en el camino. ¡Cuídense!"),
		_say(PROF, "Buen combate, los cuatro. Ahora sí: el maletín los espera en Pueblo Arena."),
		{"op": "step", "to": 6},
		{"op": "end"},
	]


static func _lago_fin() -> Array:
	return [
		{"op": "flags", "clear": true},
		_say(PROF, "¿Están bien? ¿Nadie salió herido?\nLo hicieron muy bien para ser su primer combate.\nPero esto no fue casualidad: esos Starly estaban asustados. Algo anda mal por aquí.\nVolvamos al laboratorio. Allí podremos revisar el maletín con calma."),
		{"op": "tp", "maps": ["laboratorio", "laboratorio"], "tiles": LAB_ARRIVE, "face": ["arriba", "arriba"], "sec": 0.8},
		{"op": "cp"},
		_say(PROF, "Bien. Aquí estamos a salvo.\nEl maletín es del Profesor Serbal, un colega que vive en Pueblo Arena. Seguro que lo está buscando.\nLes pido un favor: lleven el maletín a Pueblo Arena y devuélvanselo en persona.\nEl camino sigue por la Ruta 201, hacia el norte. Si tienen dudas, díganle que los envío yo."),
		_say("Dalia", "¡Nosotros iremos justo detrás de ustedes!"),
		_say("Dante", "No se atrasen otra vez. ¿Entendido?"),
		{"op": "fx", "name": "banner", "text": "Objetivo\nLlevar el maletín a Pueblo Arena", "sec": 2.4},
		{"op": "step", "to": 5},
		{"op": "end"},
	]


static func _gift(items: Dictionary = {}, keys: Array = [], balls: int = 0, money: int = 0, take: Array = []) -> Dictionary:
	return {"op": "gift", "items": items, "keys": keys, "balls": balls, "money": money, "take": take}


static func _serbal() -> Array:
	return [
		_say("Prof. Serbal", "¿Ese maletín...? ¡Llevo dos días buscándolo!\nLo dejé junto al lago cuando vi la luz y salí corriendo a tomar notas."),
		_say("Prof. Serbal", "Y veo que los Pokémon ya eligieron compañía.\nNo voy a separarlos: se quedan con ustedes."),
		{"op": "cp"},
		_say("Prof. Serbal", "A cambio les pido ayuda. Quiero un registro de cada especie de la región.\nEsta Pokédex anota lo que ven y lo que atrapan. Una para cada uno."),
		_gift({"potion": 3}, ["pokedex"], 10, 0, ["maletin"]),
		_say("", "Cada uno recibió una Pokédex, 10 Poké Balls y 3 Pociones."),
		_say("Prof. Serbal", "El Centro Pokémon cura gratis y la tienda vende provisiones.\nAntes de seguir, avisen en casa. Se van a preocupar."),
		{"op": "step", "to": 7},
		{"op": "end"},
	]


static func _casa() -> Array:
	return [
		_say("Mamá", "¿Una Pokédex? ¿Un viaje? Respiren y cuéntenmelo despacio.\n...Está bien. Si van los dos juntos, me quedo tranquila."),
		_say("Mamá", "Tomen este diario para anotar el camino.\nY un favor: Dante y Dalia olvidaron este paquete. Iban a la escuela de Ciudad Jubileo."),
		_gift({"potion": 2, "antidote": 2}, ["diario", "paquete"], 0, 1000),
		_say("", "Recibieron el Diario, el paquete, 2 Pociones, 2 Antídotos y 1000 de dinero."),
		{"op": "step", "to": 8},
		{"op": "end"},
	]


static func _captura() -> Array:
	return [
		_say("Ayudante Vera", "¡Esperen! El profesor me pidió revisar que sepan atrapar.\nPrimero debiliten un poco al Pokémon, sin vencerlo."),
		_say("Ayudante Vera", "Dormido o paralizado es todavía más fácil.\nDespués elijan Poké Ball. Con seis en el equipo, los nuevos van al PC."),
		_gift({"paralyze_heal": 2}, [], 5),
		_say("", "Cada uno recibió 5 Poké Balls y 2 Antiparalizadores."),
		_say("Ayudante Vera", "Ciudad Jubileo queda al norte. ¡Buen viaje!"),
		{"op": "step", "to": 9},
		{"op": "end"},
	]


static func _paquete() -> Array:
	return [
		_say("Dalia", "¡Nuestro paquete! Sabía que alguien lo traería."),
		_say("Dante", "Hmpf. Gracias. Adentro hay dos mapas; uno sobra, así que quédenselo."),
		_gift({"potion": 2}, ["mapa"], 0, 0, ["paquete"]),
		_say("Dalia", "En la Compañía Pokétch regalan relojes especiales.\nPiden tres cupones: los tienen un payaso, una jardinera y un guardia de la ciudad."),
		{"op": "step", "to": 10},
		{"op": "end"},
	]


static func _poketch() -> Array:
	return [
		_say("Presidente Pokétch", "Tres cupones cada uno, justo lo que pedimos.\nAquí tienen su Pokétch: reloj y compañero de viaje."),
		_gift({"super_potion": 2}, ["poketch"], 0, 500),
		_say("", "Recibieron el Pokétch, 2 Superpociones y 500 de dinero."),
		{"op": "step", "to": 11},
		{"op": "end"},
	]


static func _rivales() -> Array:
	return [
		_say("Dante", "Con que ya tienen reloj. Veamos si también aprendieron algo."),
		_say("Dalia", "Ahora traemos más compañeros. ¡En serio esta vez!"),
		{"op": "battle", "kind": "rivales"},
		{"op": "cp"},
		_say("Dante", "Otra vez... Entrenaré en serio. No se relajen."),
		_say("Dalia", "El gimnasio de Pirita usa tipo Roca. Agua, Planta y Lucha les irán bien.\nTomen, por si acaso."),
		_gift({"revive": 1}),
		{"op": "step", "to": 12},
		{"op": "end"},
	]


static func _golpe_roca() -> Array:
	return [
		_say("Montañero Blas", "¿Van a Pirita? Allá todos saben romper piedras.\nTomen esta MO. Con la medalla de la ciudad podrán usarla fuera de combate."),
		_gift({}, ["golpe_roca"]),
		_say("", "Recibieron la MO Golpe Roca."),
		{"op": "step", "to": 13},
		{"op": "end"},
	]


static func _mina() -> Array:
	return [
		_say("Líder Roco", "¿Me buscaban hasta aquí abajo? Eso ya me gusta."),
		_say("Líder Roco", "Termino con esta veta y subo al gimnasio. Brenda me ayudará, porque ustedes vienen en pareja.\nLleguen bien preparados."),
		{"op": "step", "to": 14},
		{"op": "end"},
	]


static func _medalla() -> Array:
	return [
		_say("Líder Roco", "Se cubrieron el uno al otro sin dudar. Esa es la verdadera dureza.\nLa Medalla Lignito es de los dos."),
		_say("Líder Roco", "Llévense también la MT76, Trampa Rocas. Úsenla desde la Mochila."),
		_gift({"super_potion": 3}, [], 0, 2000),
		_say("Ayudante Brenda", "Y esto para el camino. La siguiente medalla les espera más al norte."),
		_say("Dante", "¿Ya la tienen? Hmpf. Nosotros iremos por la nuestra mañana."),
		_say("Dalia", "¡Felicidades! Nos vemos en la siguiente ciudad."),
		{"op": "fx", "name": "banner", "text": "Fin del capítulo 1\nMedalla Lignito", "sec": 3.0},
		{"op": "step", "to": 16},
		{"op": "end"},
	]


static func _galaxia() -> Array:
	return [
		_say("Recluta Galaxia", "¡Basta de rodeos, profesor! Entréguenos sus datos sobre la evolución de los Pokémon."),
		_say("Prof. Serbal", "Ya les dije que no. La investigación no es para quien la quiere usar por la fuerza."),
		_say("Dalia", "¡{jugador}! ¡{companero}! Estos del Equipo Galaxia no dejan en paz al profesor."),
		_say("Recluta Galaxia", "¿Más niños? ¡Les enseñaremos a no meterse con el Equipo Galaxia!"),
		{"op": "battle", "kind": "galaxia"},
		{"op": "cp"},
		_say("Recluta Galaxia", "¿Perdimos contra unos niños...? ¡Esto no se queda así! ¡Retirada!"),
		_say("Prof. Serbal", "Gracias a los dos. Forman un gran equipo.\nEse Equipo Galaxia trama algo. Tengan cuidado en el camino."),
		_gift({}, [], 0, 880),
		_say("", "Cada uno recibió 880 de dinero."),
		{"op": "step", "to": 17},
		{"op": "end"},
	]
