"""Interiores y decoracion de Pueblo Arena, Ciudad Jubileo y Ciudad Pirita (los usa gen_maps.py)."""


def t(*pages):
    return "\n".join(pages)


def _npcs(m, lst):
    for x, y, name, sprite, mira, pages in lst:
        m.npc(x, y, name, sprite, mira, t(*pages))


def _sign(m, x, y, *pages):
    m.set(x, y, "S")
    m.obj("sign", x, y, texto=t(*pages))


def center(room, mid, city, visitors):
    m, cx = room(mid, "Centro Pokémon", 14, 10)
    for x in (2, 3, 4):
        m.set(x, 2, "M")
    m.set(9, 2, "P"); m.set(10, 2, "P"); m.set(11, 2, "P"); m.set(2, 7, "P"); m.set(11, 7, "P")
    for x in (3, 4, 5, 8, 9, 10):
        m.set(x, 3, "C")
    m.fill(5, 5, 8, 6, "r")
    _sign(m, 8, 2, "Hablen con la enfermera para curar a sus Pokémon.", "Sus PS no se recuperan solos.")
    _npcs(m, [(6, 3, "Enfermera Joy", "nurse", "abajo", [
        "¡Bienvenidos al Centro Pokémon de %s!" % city,
        "Sus Pokémon se ven muy sanos. ¡Vuelvan cuando quieran!"])] + visitors)
    _npcs(m, [(10, 4, "PC", "pc", "abajo", ["El PC del Centro Pokémon."])])
    return m, cx


def mart(room, mid, city, visitors):
    m, cx = room(mid, "Tienda Pokémon", 12, 10)
    for x in (6, 7, 8, 9):
        m.set(x, 2, "K")
        m.set(x, 5, "K")
    for x in (2, 4):
        m.set(x, 4, "C")
    m.set(4, 2, "C"); m.set(4, 3, "C"); m.set(2, 7, "P")
    _sign(m, 9, 7, "TIENDA POKÉMON", "Hablen con el dependiente para comprar y vender.")
    _npcs(m, [(3, 4, "Dependiente", "man", "abajo", [
        "¡Bienvenidos a la tienda de %s!" % city,
        "Aquí pueden comprar y vender.", "¿Qué se les ofrece?"])] + visitors)
    return m, cx


def house(room, mid, name, style, visitors):
    m, cx = room(mid, name, 10, 8)
    if style == 0:
        m.bed(1, 2)
        m.set(4, 2, "K"); m.set(8, 2, "P"); m.set(7, 4, "Q")
        m.fill(3, 4, 4, 5, "r")
    elif style == 1:
        m.bed(7, 2)
        m.set(1, 2, "K"); m.set(2, 2, "K"); m.set(4, 2, "M"); m.set(2, 4, "Q"); m.set(1, 6, "P")
        m.fill(5, 4, 7, 5, "r")
    else:
        m.set(1, 2, "P"); m.set(3, 2, "K"); m.set(4, 2, "K"); m.set(5, 2, "K"); m.set(8, 2, "P")
        m.set(2, 4, "Q"); m.set(3, 4, "Q")
        m.fill(5, 4, 7, 5, "r")
    _npcs(m, visitors)
    return m, cx


def serbal_lab(room):
    m, cx = room("lab_serbal", "Laboratorio del Prof. Serbal", 16, 11, "laboratorio")
    for x in (6, 7, 8, 9):
        m.set(x, 1, "Y")
    for x in (2, 3, 12, 13):
        m.set(x, 2, "G")
    for x in (4, 5):
        m.set(x, 2, "M")
    for x in (10, 11):
        m.set(x, 2, "K")
    for x in (2, 3, 4, 11, 12, 13):
        m.set(x, 5, "C")
    for x in (2, 3, 12, 13):
        m.set(x, 8, "K")
    m.set(5, 8, "P"); m.set(10, 8, "P")
    _npcs(m, [
        (7, 3, "Prof. Serbal", "prof", "abajo", ["Hmm... Soy el Profesor Serbal.", "Ahora mismo estoy muy ocupado. Hablaremos pronto."]),
        (5, 6, "Ayudante Lucho", "man", "derecha", ["El profesor parece serio, pero es muy amable.", "Lleva toda su vida estudiando la evolución."]),
        (11, 7, "Ayudante Vera", "assistant", "izquierda", ["En la pizarra anotamos dónde vive cada Pokémon."]),
    ])
    return m, cx


def school(room):
    m, cx = room("escuela", "Escuela de Entrenadores", 16, 11)
    for x in (6, 7, 8, 9):
        m.set(x, 1, "Y")
    m.set(2, 2, "K"); m.set(3, 2, "K"); m.set(12, 2, "K"); m.set(13, 2, "K")
    for y in (5, 7):
        for x in (3, 5, 10, 12):
            m.set(x, y, "Q")
    _sign(m, 11, 2, "LECCIÓN 1: en un combate doble, ataquen juntos al mismo rival.")
    _sign(m, 5, 2, "LECCIÓN 2: Agua vence a Fuego, Fuego a Planta y Planta a Agua.")
    _npcs(m, [
        (8, 3, "Maestra Elena", "woman", "abajo", ["¡Bienvenidos a clase!", "Un Pokémon debilitado es más fácil de atrapar.", "Bajen sus PS antes de lanzar la Poké Ball."]),
        (3, 6, "Tito", "kid_m", "arriba", ["Los ataques de tipo Normal no afectan a los Fantasma."]),
        (10, 6, "Ana", "kid_f", "arriba", ["Los Roca resisten a los Normal y a los Volador.", "¡Acuérdense si van a Ciudad Pirita!"]),
    ])
    return m, cx


def poketch(room):
    m, cx = room("poketch", "Compañía Pokétch", 14, 10, "laboratorio")
    for x in (2, 3, 4, 9, 10, 11):
        m.set(x, 2, "M")
    m.set(6, 1, "Y"); m.set(7, 1, "Y")
    for x in (3, 4, 9, 10):
        m.set(x, 5, "Q")
    m.set(2, 7, "P"); m.set(11, 7, "P")
    _npcs(m, [
        (7, 3, "Presidente", "old_m", "abajo", ["Fabricamos el Pokétch, un reloj para entrenadores.", "Pronto habrá uno para cada uno de ustedes."]),
        (4, 6, "Ingeniera Rosa", "assistant", "arriba", ["Estoy probando una aplicación que cuenta pasos.", "Ya voy en diez mil... y no me he levantado. Algo falla."]),
    ])
    return m, cx


def tv(room):
    m, cx = room("tv_jubileo", "Televisión Jubileo", 14, 10, "laboratorio")
    for x in (2, 3, 4, 9, 10, 11):
        m.set(x, 2, "M")
    for x in (2, 3, 4):
        m.set(x, 5, "C")
    m.set(2, 7, "P"); m.set(11, 7, "P")
    _sign(m, 6, 2, "TELEVISIÓN JUBILEO", "Lotería Pokémon: un premio al día.")
    _npcs(m, [
        (3, 4, "Felicidad", "woman", "abajo", ["Lotería Pokémon."]),
        (10, 5, "Asistente Vale", "assistant", "abajo", ["Estamos preparando el programa de hoy."]),
        (7, 4, "Camarógrafo Beto", "man", "abajo", ["¡Silencio, que estamos grabando!"]),
    ])
    return m, cx


def gym(room):
    m, cx = room("gimnasio_pirita", "Gimnasio de Ciudad Pirita", 16, 14)
    for x in (2, 3, 12, 13):
        for y in (4, 7, 10):
            m.set(x, y, "M" if y == 7 else "P")
    for x in (5, 10):
        for y in (5, 6, 8, 9):
            m.set(x, y, "C")
    m.fill(7, 3, 8, 12, "r")
    m.set(6, 2, "G"); m.set(9, 2, "G")
    _sign(m, 5, 11, "GIMNASIO DE CIUDAD PIRITA", "Especialidad: tipo Roca.")
    _sign(m, 10, 11, "ENTRENADORES QUE HAN GANADO LA MEDALLA:", "(Todavía no hay nombres nuevos.)")
    _npcs(m, [
        (12, 12, "Guía del gimnasio", "man", "izquierda", ["¡Hola, aspirantes!", "Hay tres entrenadores antes del líder.", "Entren juntos y lleven Pokémon de Agua, Planta o Lucha."]),
    ])
    return m, cx


def build(room):
    """{(mapa, x, y de la primera casilla de puerta): (interior, cx)}"""
    d = {}
    d[("pueblo_arena", 7, 10)] = serbal_lab(room)
    d[("pueblo_arena", 14, 11)] = center(room, "centro_arena", "Pueblo Arena", [
        (3, 6, "Pescador Julio", "old_m", "derecha", ["El mar de aquí está lleno de vida.", "Algún día tendré una buena caña."])])
    d[("pueblo_arena", 25, 11)] = mart(room, "tienda_arena", "Pueblo Arena", [
        (8, 7, "Clara", "woman", "izquierda", ["Vine por Poké Balls. Siempre se me acaban."])])
    d[("pueblo_arena", 6, 20)] = house(room, "casa_arena_1", "Casa del Marinero", 1, [
        (4, 5, "Marinero Beto", "man", "abajo", ["He navegado por todos los mares.", "Bueno... por esta bahía."]),
        (7, 6, "Luisito", "kid_m", "izquierda", ["¡Cuando sea grande quiero un Pokémon de agua!"])])
    d[("pueblo_arena", 16, 20)] = house(room, "casa_arena_2", "Casa de la familia Robles", 2, [
        (6, 3, "Señora Robles", "woman", "abajo", ["El Profesor Serbal compra pan aquí cada mañana.", "Siempre olvida el cambio."])])
    d[("ciudad_jubileo", 8, 11)] = school(room)
    d[("ciudad_jubileo", 16, 11)] = poketch(room)
    d[("ciudad_jubileo", 13, 24)] = tv(room)
    d[("ciudad_jubileo", 30, 11)] = center(room, "centro_jubileo", "Ciudad Jubileo", [
        (3, 6, "Turista Nico", "man", "derecha", ["Vengo de muy lejos para ver la Torre de la televisión."]),
        (10, 7, "Lola", "kid_f", "izquierda", ["Mi Pokémon favorito es el que me quiera a mí."])])
    d[("ciudad_jubileo", 39, 11)] = mart(room, "tienda_jubileo", "Ciudad Jubileo", [
        (8, 7, "Don Paco", "old_m", "izquierda", ["En mis tiempos las Poké Balls se hacían a mano."])])
    d[("ciudad_jubileo", 10, 29)] = house(room, "casa_jubileo_1", "Apartamento 1", 0, [
        (6, 6, "Reportera Inés", "woman", "izquierda", ["Trabajo en la televisión.", "¿Dos entrenadores que viajan juntos? ¡Eso es noticia!"])])
    d[("ciudad_jubileo", 16, 29)] = house(room, "casa_jubileo_2", "Apartamento 2", 1, [
        (4, 3, "Abuelo Simón", "old_m", "abajo", ["Jubileo era un pueblito. Ahora no encuentro mi casa."])])
    d[("ciudad_jubileo", 31, 29)] = house(room, "casa_jubileo_3", "Apartamento 3", 2, [
        (6, 3, "Gemela Pía", "kid_f", "abajo", ["Mi hermana y yo siempre combatimos en equipo."]),
        (7, 6, "Gemela Mar", "kid_f", "izquierda", ["¡Lo mismo que dijo ella!"])])
    d[("ciudad_jubileo", 39, 29)] = house(room, "casa_jubileo_4", "Apartamento 4", 0, [
        (6, 6, "Oficinista Raúl", "man", "izquierda", ["Trabajo en la Compañía Pokétch.", "Hoy es mi día libre. No me preguntes la hora."])])
    d[("ciudad_pirita", 8, 12)] = center(room, "centro_pirita", "Ciudad Pirita", [
        (3, 6, "Minero Toño", "worker", "derecha", ["En la mina salen piedras muy raras."])])
    d[("ciudad_pirita", 16, 12)] = mart(room, "tienda_pirita", "Ciudad Pirita", [
        (8, 7, "Minera Sara", "woman", "izquierda", ["Compro cuerdas y linternas para la mina."])])
    d[("ciudad_pirita", 28, 11)] = gym(room)
    d[("ciudad_pirita", 9, 24)] = house(room, "casa_pirita_1", "Casa del capataz", 1, [
        (4, 5, "Capataz Hugo", "worker", "abajo", ["La ciudad vive del carbón.", "El líder conoce la mina mejor que nadie."])])
    d[("ciudad_pirita", 15, 24)] = house(room, "casa_pirita_2", "Museo casero de piedras", 2, [
        (6, 3, "Coleccionista Ema", "old_f", "abajo", ["Tengo ciento doce piedras.", "Ciento once son iguales, pero no se lo digas a nadie."])])
    d[("ciudad_pirita", 28, 24)] = house(room, "casa_pirita_3", "Casa de la familia Vega", 0, [
        (6, 6, "Señora Vega", "woman", "izquierda", ["Mi esposo está en la mina. Vuelve para la cena."]),
        (3, 6, "Nina", "kid_f", "derecha", ["¡Yo quiero ser líder de gimnasio!"])])
    d[("ciudad_pirita", 34, 24)] = house(room, "casa_pirita_4", "Casa del viejo minero", 1, [
        (4, 3, "Don Eusebio", "old_m", "abajo", ["Una vez encontré un fósil. Lo usé de pisapapeles."])])
    return d


def open_doors(maps, interiors):
    """Cambia las puertas cerradas por puertas a su interior (ida y vuelta)."""
    out = []
    for (mid, x, y), (inner, cx) in interiors.items():
        m = maps[mid]
        for i in (0, 1):
            door = [o for o in m.objects if o["type"] == "door" and (o["tx"], o["ty"]) == (x + i, y)]
            assert door, "no hay puerta en %s %d,%d" % (mid, x + i, y)
            door[0]["props"] = {"destino": inner.id, "destino_x": cx + i, "destino_y": inner.h - 2, "mira": "arriba"}
            if inner.id == "tv_jubileo":       # abre tras ahuyentar al Equipo Galaxia
                door[0]["props"]["bloqueada_hasta"] = 16
            inner.obj("door", cx + i, inner.h - 1, destino=mid, destino_x=x + i, destino_y=y + 1, mira="abajo")
            inner.obj("spawn", cx + i, inner.h - 2, jugador=i)
        out.append(inner)
    return out


OUTDOOR_NPCS = {
    "pueblo_arena": [(8, 17, "Pintora Sol", "woman", "derecha", ["Quiero pintar el mar, pero no se queda quieto."]),
                     (19, 7, "Cartero Lalo", "worker", "abajo", ["Jubileo queda al norte, por la Ruta 202."]),
                     (27, 19, "Niña Coral", "kid_f", "abajo", ["¡Juraría que vi algo saltar en el agua!"])],
    "ciudad_jubileo": [(12, 16, "Alumno Leo", "kid_m", "abajo", ["La escuela está aquí arriba. ¡Entren!"]),
                       (34, 21, "Payaso Pompón", "man", "abajo", ["Pregunta del día: ¿cuántos entrenadores hacen un equipo?", "¡Ustedes lo saben mejor que yo!"]),
                       (12, 35, "Jardinera Lis", "old_f", "derecha", ["Estas flores las planté yo."]),
                       (43, 22, "Guardia Teo", "worker", "izquierda", ["La Ruta 203 está al este."])],
    "ciudad_pirita": [(5, 19, "Cargador Memo", "worker", "derecha", ["¡Bienvenidos! Cuidado con el polvo de carbón."]),
                      (33, 19, "Aspirante Kai", "kid_m", "izquierda", ["Estoy juntando valor para entrar al gimnasio."]),
                      (13, 31, "Geóloga Ruth", "assistant", "derecha", ["Bajo nuestros pies hay roca antiquísima."])],
    "ruta_202": [(11, 26, "Paseante Gil", "old_m", "derecha", ["Caminar hace bien. Caminar de dos en dos, mejor."]),
                 (23, 27, "Excursionista Fer", "woman", "izquierda", ["La hierba de esta ruta está muy tranquila... por ahora."])],
    "ruta_203": [(14, 9, "Pescadora Lucía", "woman", "abajo", ["En este estanque nunca pica nada."]),
                 (35, 13, "Montañista Rex", "man", "abajo", ["Más allá, las montañas. Y en ellas, Ciudad Pirita."])],
}

HOUSE_SIGNS = {
    "pueblo_arena": [(8, 22, "Casa del Marinero."), (18, 22, "Familia Robles.")],
    "ciudad_jubileo": [(12, 30, "Apartamento 1."), (18, 30, "Apartamento 2."), (33, 30, "Apartamento 3."), (41, 30, "Apartamento 4.")],
    "ciudad_pirita": [(11, 26, "Casa del capataz."), (17, 26, "Museo casero de piedras."), (30, 26, "Familia Vega."), (36, 26, "Casa de Don Eusebio.")],
}


def decorate(maps):
    """Personajes, letreros, flores y arbustos. Los arbustos solo van en claros de 3x3: nunca cierran un paso."""
    for mid, lst in OUTDOOR_NPCS.items():
        m = maps[mid]
        _npcs(m, lst)
        for x, y, text in HOUSE_SIGNS.get(mid, []):
            _sign(m, x, y, text)
        busy = {(o["tx"], o["ty"]) for o in m.objects}

        def clear(x, y):
            return all(m.at(x + i, y + j) in ".f" and (x + i, y + j) not in busy for i in (-1, 0, 1) for j in (-1, 0, 1))

        for y in range(3, m.h - 3):
            for x in range(3, m.w - 3):
                if clear(x, y) and (x * 5 + y * 11) % 17 == 0:
                    m.set(x, y, "b")
                elif m.at(x, y) == "." and (x // 3 + y // 2) % 7 == 0 and (x + y) % 2 == 0 and (x, y) not in busy:
                    m.set(x, y, "f")
