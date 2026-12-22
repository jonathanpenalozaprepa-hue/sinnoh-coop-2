"""gen_maps: construye los mapas del juego en formato Tiled (JSON) y los valida.

Uso (desde la raiz del proyecto):   python3 tools/gen_maps.py

Escribe en maps/:
  <id>.tmj     un mapa de Tiled (capa "terreno" + capa de objetos "objetos")
  leyenda.png  imagen del conjunto de patrones "leyenda" (un cuadrado de color por tipo)
Los .tmj se pueden abrir y editar en Tiled (https://www.mapeditor.org). El juego los lee tal cual.

Cada casilla de la capa "terreno" es un patron de la leyenda (su propiedad "char" dice que es).
La capa "objetos" tiene rectangulos de 32x32 con un tipo:
  door   puerta/salida:  destino, destino_x, destino_y, mira (arriba|abajo|izquierda|derecha)
  npc    personaje:      nombre, sprite (clave: kid_m kid_f old_m old_f man woman worker assistant prof
                         rival_m rival_f), mira, texto (una pagina por linea)
  sign   cartel:         texto
  spawn  inicio:         jugador (0 = anfitrion, 1 = invitado)
  zone   zona de espera de la historia (rectangulo): evento (nombre de la escena), paso (paso en que vale)
Un NPC puede llevar ademas: desde / hasta (pasos de la historia en que se ve), marca (solo se ve si esa
marca visual de la escena esta activa) y texto@N (otro texto a partir del paso N).
Una puerta puede llevar bloqueada_hasta=N (no se abre mientras el paso de la historia sea <= N).
Propiedad del mapa "encuentros": "especie:min-max:peso,..." (Pokemon salvajes de la hierba alta).
En los textos se puede usar {jugador}, {companero}, {anfitrion} e {invitado}.

Este script es la FUENTE de los mapas actuales. Si los editas en Tiled, ya no lo vuelvas a ejecutar
(sobrescribiria tus cambios) o copia antes la carpeta maps/.
"""
import json
import os
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "maps")
EXT = ".json"
TILE = 32

# (char, nombre, color de la muestra)
LEGEND = [
    ("#", "Bosque (no transitable)", "2d6a3e"),
    ("~", "Agua (no transitable)", "4e90dc"),
    (".", "Hierba", "68ac4a"),
    (",", "Hierba alta (encuentros)", "3b8a3b"),
    ("=", "Camino", "dcb883"),
    ("B", "Puente", "b98250"),
    ("f", "Flores", "e8789a"),
    ("b", "Arbusto (bloquea)", "4fa457"),
    ("T", "Arbol 2x2 (bloquea)", "1d5a2c"),
    ("F", "Valla (bloquea)", "c99b63"),
    ("S", "Cartel (bloquea, se lee)", "8d5c34"),
    ("H", "Casa roja 4x3 (bloquea)", "cb4a3d"),
    ("I", "Casa azul 4x3 (bloquea)", "466ab5"),
    ("Z", "Laboratorio de piedra 6x4 (bloquea)", "8a8a9c"),
    ("L", "Casa ocre 4x3 (bloquea)", "d6963a"),
    ("D", "Puerta de casa (parte de la casa, transitable)", "5e3c24"),
    ("W", "Pared interior (bloquea)", "4a3a52"),
    ("_", "Suelo de madera", "c9915b"),
    ("r", "Alfombra", "4e72b8"),
    ("X", "Salida interior (transitable)", "b9473c"),
    ("E", "Cama doble 2x2 (bloquea)", "d9534f"),
    ("Q", "Mesa (bloquea)", "a56b3a"),
    ("K", "Librero (bloquea)", "3b2616"),
    ("P", "Planta (bloquea)", "4fa457"),
    ("C", "Mostrador (bloquea)", "cf9358"),
    ("M", "Maquina (bloquea)", "8c93a8"),
    ("G", "Tubo de cultivo del laboratorio (bloquea)", "49d6b4"),
    ("Y", "Pizarra en la pared (bloquea)", "f4f7fb"),
]
SPRITES = ["kid_m", "kid_f", "old_m", "old_f", "man", "woman", "worker", "assistant", "prof", "rival_m", "rival_f", "bird", "case"]
WALKABLE = ".,=fBD_rX"
HOUSES = {"H": "red", "I": "blue", "L": "ochre"}


class Map:
    def __init__(self, mid, name, kind, w, h, fill, theme=""):
        self.id, self.name, self.kind, self.w, self.h = mid, name, kind, w, h
        self.theme = theme
        self.g = [[fill] * w for _ in range(h)]
        self.objects = []
        self.mprops = {}

    def fill(self, x0, y0, x1, y1, ch):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.g[y][x] = ch

    def at(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.g[y][x]
        return "#" if self.kind == "exterior" else "W"

    def set(self, x, y, ch):
        self.g[y][x] = ch

    def walkable(self, x, y, step=None):
        return self.at(x, y) in WALKABLE and not self.npc_at(x, y, step)

    def npc_at(self, x, y, step=None):
        """Hay un NPC en la casilla? Con `step`, solo cuenta el que se ve en ese paso (y no depende de una marca)."""
        for o in self.objects:
            if o["type"] == "npc" and (o["tx"], o["ty"]) == (x, y):
                p = o["props"]
                if step is None or (not p.get("marca") and p.get("desde", 0) <= step <= p.get("hasta", 99)):
                    return True
        return False

    def door_at(self, x, y):
        return any(o["type"] == "door" and (o["tx"], o["ty"]) == (x, y) for o in self.objects)

    def obj(self, kind, x, y, name="", **props):
        self.objects.append({"type": kind, "tx": x, "ty": y, "name": name, "props": props, "w": 1, "h": 1})

    def zone(self, x, y, w, h, evento, paso):
        self.objects.append({"type": "zone", "tx": x, "ty": y, "name": "", "w": w, "h": h,
                             "props": {"evento": evento, "paso": paso}})

    def npc(self, x, y, name, sprite, mira, texto, desde=None, hasta=None, marca=None, variantes=None):
        """NPC con ventana de pasos (desde..hasta), marca visual opcional y textos por paso {paso: texto}."""
        props = {"sprite": sprite, "mira": mira, "texto": texto}
        if desde is not None:
            props["desde"] = desde
        if hasta is not None:
            props["hasta"] = hasta
        if marca:
            props["marca"] = marca
        for paso, t in (variantes or {}).items():
            props["texto@%d" % paso] = t
        self.obj("npc", x, y, name, **props)

    def house(self, x, y, ch):
        """Casa 4x3 con su puerta de 2 casillas en la fila de abajo (columnas 1 y 2)."""
        self.fill(x, y, x + 3, y + 2, ch)
        self.set(x + 1, y + 2, "D")
        self.set(x + 2, y + 2, "D")

    def lab(self, x, y):
        """Laboratorio 6x4 con puerta doble en la fila de abajo (columnas 2 y 3)."""
        self.fill(x, y, x + 5, y + 3, "Z")
        self.set(x + 2, y + 3, "D")
        self.set(x + 3, y + 3, "D")

    def bed(self, x, y):
        self.fill(x, y, x + 1, y + 1, "E")


def text(*pages):
    return "\n".join(pages)


# ------------------------------------------------------------------ pueblo
def build_pueblo():
    m = Map("pueblo", "Pueblo Brisa", "exterior", 40, 26, ".")
    W, H = m.w, m.h
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 2 or y >= H - 2:
                m.set(x, y, "#")
    # caminos
    m.fill(2, 10, 36, 11, "=")                 # calle principal
    m.fill(20, 0, 21, 9, "=")                  # salida norte (a la Ruta 201)
    m.fill(14, 12, 15, 20, "=")                # baja hacia la casa vecina
    m.fill(8, 19, 15, 20, "=")
    # casas (la puerta mira al sur)
    houses = [("H", 6, 5), ("I", 15, 5), ("Z", 26, 4), ("L", 7, 16)]
    for ch, x, y in houses:
        if ch == "Z":
            m.lab(x, y)
        else:
            m.house(x, y, ch)
    for x0 in (7, 16, 28):
        m.fill(x0, 8, x0 + 1, 9, "=")
    # estanque
    m.fill(22, 14, 27, 17, "~")
    for cx, cy in ((22, 14), (27, 14), (22, 17), (27, 17)):
        m.set(cx, cy, ".")
    # hierba alta (zona de encuentros)
    m.fill(30, 18, 35, 22, ",")
    # camino del este (cerrado por obras)
    m.fill(37, 10, 37, 11, "F")
    # arbustos frente a las casas
    for x, y in ((6, 8), (9, 8), (15, 8), (18, 8), (27, 8), (30, 8)):
        m.set(x, y, "b")
    # arboles 2x2 decorativos
    for x, y in ((3, 13), (3, 16), (3, 20), (11, 4), (24, 6), (33, 5), (35, 13), (20, 21), (17, 15)):
        cells = [(x + i, y + j) for i in (0, 1) for j in (0, 1)]
        if all(m.at(cx, cy) == "." for cx, cy in cells):
            for cx, cy in cells:
                m.set(cx, cy, "T")
    # flores esparcidas (determinista)
    for y in range(3, H - 3):
        for x in range(3, W - 3):
            if m.at(x, y) == "." and ((x * 7 + y * 13 + x * y) % 23 == 0):
                m.set(x, y, "f")
    # carteles
    signs = {
        (9, 9): text("Casa de {anfitrion}."),
        (18, 9): text("Casa de {invitado}."),
        (30, 9): text("LABORATORIO DEL PROF. ALMENDRA", "Estudio de Pokémon y su entrenamiento."),
        (11, 18): text("Casa de la Abuela Rosa."),
        (22, 9): text("PUEBLO BRISA", "«Donde el viento trae aventuras.»"),
        (19, 8): text("RUTA 201  ↑", "Al norte: el Lago Veraz y Pueblo Arena."),
        (36, 9): text("CAMINO DEL ESTE  →", "Cerrado por obras.", "Muy pronto podrán seguir su viaje."),
        (29, 17): text("¡Cuidado! Hierba alta.", "Pueden aparecer Pokémon salvajes."),
    }
    for (x, y), t in signs.items():
        m.set(x, y, "S")
        m.obj("sign", x, y, texto=t)
    # personajes (algunos cambian con la historia: desde/hasta = pasos en que se ven; variantes = texto desde ese paso)
    m.npc(21, 13, "Lía", "kid_f", "abajo", text(
        "¡Hola, {jugador}!", "Dicen que en el estanque viven Pokémon de agua.",
        "Pero mamá dice que no se puede salir del pueblo sin un Pokémon."),
        variantes={2: text("¡Vi al Profesor Almendra salir hacia el norte con los gemelos!", "¿Adónde irían con tanta prisa?"),
                   5: text("¡Dicen que unos Starly atacaron cerca del Lago Veraz!", "¡Qué miedo! Yo mejor me quedo en el pueblo.")})
    m.npc(34, 12, "Tomás", "worker", "izquierda", text(
        "Estamos arreglando el camino del este.", "Todavía falta mucho trabajo.",
        "Mientras tanto, practiquen en la hierba alta del sur."),
        variantes={2: text("El camino del este sigue en obras.", "Si buscan aventuras, vayan por la Ruta 201, al norte.")})
    m.npc(12, 13, "Rafa", "kid_m", "abajo", text(
        "¡{companero} y tú forman buen equipo!", "Aquí los combates son de dos contra dos: coordínense."),
        variantes={5: text("¡Ya tienen Pokémon! ¡Qué envidia!", "Yo también quiero uno. ¡Y que sea fuerte!")})
    m.npc(24, 12, "Don Mateo", "old_m", "derecha", text(
        "Hace cuarenta años que paseo junto a este estanque.",
        "Antes de que existieran los caminos, el viento guiaba a los viajeros.",
        "Cuídense mucho, muchachos."))
    m.npc(16, 13, "Dante", "rival_m", "abajo", text(
        "¡Ah, aquí están! Ya terminamos de ayudar al profesor.",
        "Cuando nos crucemos en el camino a Pueblo Arena, ¡prepárense para un combate!"), desde=5)
    m.npc(18, 13, "Dalia", "rival_f", "abajo", text(
        "Dante y yo siempre vamos juntos: él ataca y yo lo cubro.",
        "Ustedes también son dos, ¿verdad? Veremos quién se coordina mejor."), desde=5)
    # los obreros cierran la salida norte hasta que el profesor los autorice (paso 2); estan donde el camino mide dos casillas
    # y tiene bosque a los lados, asi que no se pueden rodear
    m.npc(20, 2, "Beto", "worker", "abajo", text(
        "Lo sentimos, jóvenes: la Ruta 201 está cerrada por seguridad.",
        "Hay Pokémon salvajes en la hierba alta y nadie debe salir sin un compañero.",
        "Hablen primero con el Profesor Almendra, en el laboratorio."), desde=0, hasta=1)
    m.npc(21, 2, "Nico", "worker", "abajo", text(
        "Ya lo oyeron. Hasta que el profesor lo autorice, nadie pasa."), desde=0, hasta=1)
    m.mprops["encuentros"] = "starly:2-4:50,bidoof:2-4:50"
    m.zone(28, 7, 2, 1, "lab", 1)
    # inicio de los jugadores (frente a su casa)
    m.obj("spawn", 7, 9, jugador=0)
    m.obj("spawn", 16, 9, jugador=1)
    return m, houses


# ---------------------------------------------------------------- Ruta 201
def scatter_trees(m, candidates, reserved=()):
    """Arboles 2x2 en las posiciones dadas, solo si las 4 casillas son hierba libre."""
    for x, y in candidates:
        cells = [(x + i, y + j) for i in (0, 1) for j in (0, 1)]
        if any(c in reserved for c in cells):
            continue
        if all(m.at(cx, cy) == "." for cx, cy in cells):
            for cx, cy in cells:
                m.set(cx, cy, "T")


def sprinkle_flowers(m, x0, y0, x1, y1, mod=23):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if m.at(x, y) == "." and ((x * 7 + y * 13 + x * y) % mod == 0):
                m.set(x, y, "f")


def build_ruta():
    W, H = 30, 46
    m = Map("ruta_201", "Ruta 201", "exterior", W, H, ".")
    m.mprops["encuentros"] = "starly:2-4:55,bidoof:2-4:45"
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 4 or y >= H - 2:    # el norte esta cerrado: bosque hasta la fila 3
                m.set(x, y, "#")
    # camino principal (2 casillas de ancho) en forma de S, de sur a norte
    for r in [(14, 36, 15, 45), (14, 34, 19, 35), (18, 26, 19, 33), (12, 24, 19, 25),
              (12, 14, 13, 23), (12, 12, 19, 13), (18, 5, 19, 11)]:
        m.fill(r[0], r[1], r[2], r[3], "=")
    m.fill(0, 18, 11, 19, "=")                  # desvio al oeste: Lago Veraz
    m.fill(18, 4, 19, 4, "F")                   # el camino al norte esta cerrado por obras
    # hierba alta
    for r in [(4, 28, 11, 34), (22, 27, 27, 34), (3, 37, 10, 42), (18, 38, 26, 42),
              (16, 15, 25, 22), (3, 6, 9, 15), (21, 5, 26, 11), (13, 5, 16, 10)]:
        m.fill(r[0], r[1], r[2], r[3], ",")
    # arboles y flores
    cands = []
    for i, y in enumerate(range(5, H - 4, 3)):
        cands.append((2 + (i * 5) % 6, y))
        cands.append((W - 4 - (i * 7) % 6, y))
    scatter_trees(m, cands)
    sprinkle_flowers(m, 2, 4, W - 3, H - 3)
    # carteles
    signs = {
        (16, 42): text("RUTA 201", "↓ Pueblo Brisa", "↑ Pueblo Arena"),
        (14, 18): text("←  LAGO VERAZ", "↑  Pueblo Arena"),
        (17, 5): text("CAMINO CERRADO POR OBRAS", "Más allá queda Pueblo Arena.", "Muy pronto podrán seguir su viaje."),
    }
    for (x, y), t in signs.items():
        m.set(x, y, "S")
        m.obj("sign", x, y, texto=t)
    # personajes
    m.npc(17, 30, "Leo", "man", "derecha", text(
        "¡Buenas! Vengo a ver a los Starly y a los Bidoof de la hierba alta.",
        "Son Pokémon tranquilos, pero si los pisas sin querer, ¡atacan!"),
        variantes={5: text("¿Ya tienen su Pokémon? Entonces cuiden a su compañero.", "En los combates dobles, la coordinación lo es todo.")})
    m.npc(14, 21, "Mía", "kid_f", "izquierda", text(
        "¡Hola! ¿Van al Lago Veraz? Es por el camino del oeste, donde está el cartel.",
        "Dicen que en ese lago vive un Pokémon legendario... ¡pero yo nunca lo he visto!"),
        variantes={5: text("¡Escuché que unos Starly se pusieron muy agresivos en el lago!", "¿Es verdad? ¡Qué susto!")})
    m.npc(17, 9, "Irene", "woman", "derecha", text(
        "Yo vigilo que nadie pase el cartel.", "Más adelante hay obras: el camino a Pueblo Arena aún no está listo.",
        "¡Pronto podrán seguir su viaje!"))
    m.obj("spawn", 14, 43, jugador=0)
    m.obj("spawn", 15, 43, jugador=1)
    return m


# ---------------------------------------------------------------- Lago Veraz
LAKE_RESERVED = {(x, y) for x in range(8, 18) for y in range(2, 8)}


def build_lago():
    W, H = 36, 26
    m = Map("lago_veraz", "Lago Veraz", "exterior", W, H, ".")
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 2 or y >= H - 2:
                m.set(x, y, "#")
    m.fill(4, 8, 25, 21, "~")                    # el lago
    for cx, cy in ((4, 8), (25, 8), (4, 21), (25, 21)):
        m.set(cx, cy, ".")
    m.fill(26, 13, 35, 14, "=")                  # entrada por el este
    m.fill(26, 5, 27, 14, "=")                   # sube por la orilla este
    m.fill(14, 5, 27, 6, "=")                    # hacia el claro de la orilla norte
    # solo en zonas amplias: la franja de 2 casillas que rodea el lago (oeste y sur) debe quedar libre
    scatter_trees(m, [(4, 2), (6, 2), (18, 2), (21, 2), (24, 2), (29, 3), (31, 6), (29, 9), (32, 10),
                      (29, 17), (31, 20), (28, 21), (30, 15), (32, 3), (4, 4), (22, 3)],
                  LAKE_RESERVED)
    sprinkle_flowers(m, 2, 2, W - 3, H - 3, 19)
    for x, y in ((9, 7), (11, 7), (20, 7), (23, 7), (5, 7)):
        if m.at(x, y) in ".f":
            m.set(x, y, "b")                      # arbustos en la orilla
    m.set(17, 7, "S")
    m.obj("sign", 17, 7, texto=text("LAGO VERAZ", "«Sus aguas guardan un secreto.»"))
    # el profesor y los gemelos esperan aqui (pasos 2 a 4)
    m.npc(13, 5, "Prof. Almendra", "prof", "derecha", text(
        "Cuando estén los dos aquí, empezaremos.", "Este lago es más tranquilo de lo que parece."), desde=2, hasta=4)
    m.npc(12, 4, "Dalia", "rival_f", "derecha", text("¡Qué lugar tan bonito!"), desde=2, hasta=4)
    m.npc(12, 6, "Dante", "rival_m", "derecha", text("Hmpf. Por fin llegan."), desde=2, hasta=4)
    m.npc(6, 7, "Pescador Gil", "old_m", "abajo", text(
        "Llevo toda la mañana aquí y no pica nada.", "Hoy el agua está inquieta... algo raro pasa.",
        "Dicen que antes de una tormenta los Pokémon se ponen nerviosos."))
    # elementos de las escenas (solo se ven cuando la escena activa su marca)
    m.npc(13, 6, "", "case", "abajo", text("Un maletín plateado con una etiqueta: «Prof. Serbal»."), desde=2, hasta=4, marca="maletin")
    for x, y in ((15, 4), (15, 7)):
        m.npc(x, y, "", "bird", "izquierda", text("..."), desde=2, hasta=4, marca="aves_jugadores")
    for x, y in ((10, 3), (10, 7)):
        m.npc(x, y, "", "bird", "derecha", text("..."), desde=2, hasta=4, marca="aves_gemelos")
    for x, y in ((9, 4), (9, 5), (9, 6)):
        m.npc(x, y, "", "bird", "derecha", text("..."), desde=2, hasta=4, marca="aves_profesor")
    m.zone(14, 5, 1, 2, "lago", 2)
    m.obj("spawn", 34, 13, jugador=0)
    m.obj("spawn", 34, 14, jugador=1)
    return m


# --------------------------------------------------------------- interiores
def room(mid, name, w, h, theme="casa"):
    m = Map(mid, name, "interior", w, h, "W", theme)
    m.fill(1, 2, w - 2, h - 2, "_")
    cx = w // 2 - 1
    m.set(cx, h - 1, "X")
    m.set(cx + 1, h - 1, "X")
    return m, cx


def build_interiors():
    out = {}

    m, cx = room("casa_roja", "Casa de {anfitrion}", 12, 9)
    m.bed(2, 2)
    m.set(5, 2, "K"); m.set(6, 2, "K"); m.set(10, 2, "P"); m.set(8, 4, "Q")
    m.fill(4, 5, 7, 6, "r")
    m.npc(9, 6, "Mamá", "woman", "izquierda", text(
        "El Profesor Almendra los espera en su laboratorio.", "¡Vayan juntos y no se distraigan!"),
        variantes={2: text("Me dijeron que salieron hacia el Lago Veraz.", "Tengan mucho cuidado, {jugador}."),
                   5: text("¿Un maletín? ¿Y deben llevarlo hasta Pueblo Arena?", "Es un viaje largo. Abríguense y cuídense mucho los dos.")})
    out["casa_roja"] = (m, cx)

    m, cx = room("casa_azul", "Casa de {invitado}", 12, 9)
    m.bed(9, 2)
    m.set(2, 2, "K"); m.set(3, 2, "K"); m.set(6, 2, "P"); m.set(3, 5, "Q")
    m.fill(4, 5, 7, 6, "r")
    m.npc(2, 6, "Papá", "man", "derecha", text(
        "Nora avisó que el profesor los espera.", "Vayan juntos, ¿de acuerdo?"),
        variantes={2: text("Así que salieron al Lago Veraz...", "Siempre digo que dos cabezas piensan mejor que una."),
                   5: text("¿Un maletín del Profesor Serbal? No suena a un simple encargo.", "Estén atentos, {jugador}.")})
    out["casa_azul"] = (m, cx)

    m, cx = room("laboratorio", "Laboratorio del Prof. Almendra", 16, 11, "laboratorio")
    for x in (3, 4, 5):
        m.set(x, 1, "Y")
    for x in (2, 3, 13):
        m.set(x, 2, "G")
    for x in (6, 7, 8, 9):
        m.set(x, 2, "M")
    for x in (10, 11):
        m.set(x, 2, "K")
    m.set(14, 2, "P")
    for x in (3, 4, 5, 10, 11, 12):
        m.set(x, 5, "C")
    m.set(6, 5, "Q"); m.set(9, 5, "Q")
    m.set(13, 8, "G"); m.set(2, 8, "P"); m.set(2, 6, "G")
    # el profesor y los gemelos: en el laboratorio (pasos 0-1), en el lago (2-4), de vuelta en el laboratorio (4+)
    m.npc(7, 3, "Prof. Almendra", "prof", "abajo", text(
        "¡Bienvenidos! Soy el Profesor Almendra. Estudio a los Pokémon de esta región.",
        "Cuando estén los dos, les daré la noticia."), desde=0, hasta=1)
    m.npc(7, 3, "Prof. Almendra", "prof", "abajo", text(
        "Sigo revisando el maletín del Profesor Serbal.", "Qué misterio..."), desde=4,
        variantes={5: text("Lleven el maletín a Pueblo Arena, al Profesor Serbal.", "Cuando regresen, ¡cuéntenme todo!")})
    m.npc(6, 7, "Dante", "rival_m", "abajo", text("Hmpf."), desde=0, hasta=1)
    m.npc(9, 7, "Dalia", "rival_f", "abajo", text("¡Qué alegría que vengan!"), desde=0, hasta=1)
    m.npc(6, 7, "Dante", "rival_m", "abajo", text("Hmpf."), desde=4, hasta=4)
    m.npc(9, 7, "Dalia", "rival_f", "abajo", text("¡Los alcanzaremos pronto!"), desde=4, hasta=4)
    m.npc(11, 7, "Nora", "assistant", "izquierda", text(
        "Soy Nora, la asistente del profesor.", "Estas máquinas registran todo lo que aprenden los Pokémon.",
        "¡No toquen los botones rojos!"),
        variantes={2: text("El profesor salió con los gemelos hacia el Lago Veraz.", "¡Espero que no se metan en problemas!"),
                   5: text("¡Qué misterio el del maletín del Profesor Serbal!", "Buen viaje a Pueblo Arena. ¡Y cuiden a sus Pokémon!")})
    out["laboratorio"] = (m, cx)

    m, cx = room("casa_vecina", "Casa de la Abuela Rosa", 10, 8)
    m.bed(1, 2)
    m.set(4, 2, "K"); m.set(8, 2, "P"); m.set(6, 4, "Q")
    m.fill(3, 4, 4, 5, "r")
    m.obj("npc", 7, 5, "Abuela Rosa", sprite="old_f", mira="izquierda", texto=text(
        "Ay, ¡qué visita tan agradable!", "Hace muchos años que vivo en Pueblo Brisa.",
        "Cuando era niña, esto era solo un campo con dos casas.",
        "Cuiden bien a {companero}, {jugador}. Los buenos amigos son raros."))
    out["casa_vecina"] = (m, cx)
    return out


# ------------------------------------------------------------- enlaces
def link_doors(pueblo, houses, interiors):
    ids = {"H": "casa_roja", "I": "casa_azul", "Z": "laboratorio", "L": "casa_vecina"}
    for ch, x, y in houses:
        inner, cx = interiors[ids[ch]]
        dx = 2 if ch == "Z" else 1          # columna de la primera casilla de puerta
        dy = 3 if ch == "Z" else 2          # fila de la puerta
        for i in (0, 1):
            extra = {"bloqueada_hasta": 1} if ch == "Z" else {}     # el laboratorio no se abre hasta la escena del paso 1
            pueblo.obj("door", x + dx + i, y + dy, destino=inner.id, destino_x=cx + i, destino_y=inner.h - 2, mira="arriba", **extra)
            inner.obj("door", cx + i, inner.h - 1, destino="pueblo", destino_x=x + dx + i, destino_y=y + dy + 1, mira="abajo")
        inner.obj("spawn", cx, inner.h - 2, jugador=0)
        inner.obj("spawn", cx + 1, inner.h - 2, jugador=1)


def link_outdoors(pueblo, ruta, lago):
    for i in (0, 1):
        pueblo.obj("door", 20 + i, 0, destino="ruta_201", destino_x=14 + i, destino_y=44, mira="arriba")
        ruta.obj("door", 14 + i, 45, destino="pueblo", destino_x=20 + i, destino_y=1, mira="abajo")
        ruta.obj("door", 0, 18 + i, destino="lago_veraz", destino_x=34, destino_y=13 + i, mira="izquierda")
        lago.obj("door", 35, 13 + i, destino="ruta_201", destino_x=1, destino_y=18 + i, mira="derecha")


# ---------------------------------------------------------------- validacion
STEPS = range(0, 6)          # pasos de la historia (StoryData.INTRO .. GO_ARENA)


def allowed_cut(m, step, x, y):
    """Casillas que a proposito quedan aisladas: el camino norte del pueblo mientras los obreros lo cierran."""
    return m.id == "pueblo" and step <= 1 and x in (20, 21) and y <= 1


def reach(m, step):
    s0 = [o for o in m.objects if o["type"] == "spawn"][0]
    seen = {(s0["tx"], s0["ty"])}
    q = deque(seen)
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (cx + dx, cy + dy)
            if n not in seen and m.walkable(n[0], n[1], step):
                seen.add(n)
                q.append(n)
    return seen


def validate(maps):
    errors = []
    known = [c for c, _, _ in LEGEND]
    for m in maps.values():
        for row in m.g:
            for ch in row:
                if ch not in known:
                    errors.append("%s: caracter desconocido %r" % (m.id, ch))
        if m.kind == "exterior":
            edge = [(x, 0) for x in range(m.w)] + [(x, m.h - 1) for x in range(m.w)]
            edge += [(0, y) for y in range(m.h)] + [(m.w - 1, y) for y in range(m.h)]
            for x, y in edge:
                if m.at(x, y) != "#" and not m.door_at(x, y):
                    errors.append("%s: el borde en %d,%d no es bosque ni puerta" % (m.id, x, y))
        spawns = [o for o in m.objects if o["type"] == "spawn"]
        if len(spawns) < 2:
            errors.append("%s: faltan inicios" % m.id)
        for o in m.objects:
            x, y = o["tx"], o["ty"]
            if o["type"] == "door":
                if m.at(x, y) not in WALKABLE:
                    errors.append("%s: la puerta %d,%d no esta sobre una casilla transitable" % (m.id, x, y))
                p = o["props"]
                if p["destino"] not in maps:
                    errors.append("%s: la puerta %d,%d va a un mapa que no existe" % (m.id, x, y))
                    continue
                dest = maps[p["destino"]]
                for step in STEPS:
                    if not dest.walkable(p["destino_x"], p["destino_y"], step):
                        errors.append("%s: destino de la puerta %d,%d no es transitable (paso %d)" % (m.id, x, y, step))
                        break
                if dest.door_at(p["destino_x"], p["destino_y"]):
                    errors.append("%s: el destino de la puerta %d,%d cae sobre otra puerta" % (m.id, x, y))
            elif o["type"] == "npc":
                p = o["props"]
                if m.at(x, y) not in WALKABLE or m.at(x, y) in "DX" or m.door_at(x, y):
                    errors.append("%s: el NPC %s esta en una casilla no valida" % (m.id, o["name"] or p.get("sprite")))
                if p.get("sprite") not in SPRITES:
                    errors.append("%s: el NPC %s tiene un sprite desconocido" % (m.id, o["name"]))
                if p.get("desde", 0) > p.get("hasta", 99):
                    errors.append("%s: el NPC %s tiene la ventana de pasos al reves" % (m.id, o["name"]))
                if not str(p.get("texto", "")).strip():
                    errors.append("%s: el NPC %s no tiene texto" % (m.id, o["name"]))
                for k in p:
                    if k.startswith("texto@") and not (0 <= int(k[6:]) <= 5):
                        errors.append("%s: el NPC %s tiene una variante de texto en un paso invalido (%s)" % (m.id, o["name"], k))
            elif o["type"] == "sign":
                if m.at(x, y) != "S":
                    errors.append("%s: cartel %d,%d no esta sobre S" % (m.id, x, y))
            elif o["type"] == "spawn":
                for step in STEPS:
                    if not m.walkable(x, y, step):
                        errors.append("%s: inicio %d,%d no transitable (paso %d)" % (m.id, x, y, step))
                        break
            elif o["type"] == "zone":
                for zx in range(x, x + o["w"]):
                    for zy in range(y, y + o["h"]):
                        if m.at(zx, zy) not in WALKABLE:
                            errors.append("%s: la zona %s tiene una casilla no transitable %d,%d" % (m.id, o["props"]["evento"], zx, zy))
        for y in range(m.h):
            for x in range(m.w):
                ch = m.at(x, y)
                if ch in "DX" and not m.door_at(x, y):
                    errors.append("%s: %s en %d,%d sin objeto puerta" % (m.id, ch, x, y))
                if ch == "S" and not any(o["type"] == "sign" and (o["tx"], o["ty"]) == (x, y) for o in m.objects):
                    errors.append("%s: cartel en %d,%d sin texto" % (m.id, x, y))
        # camas dobles: bloques de 2x2; laboratorio exterior: bloque de 6x4
        for y in range(m.h):
            for x in range(m.w):
                if m.at(x, y) == "E" and m.at(x - 1, y) != "E" and m.at(x, y - 1) != "E":
                    if not all(m.at(x + i, y + j) == "E" for i in (0, 1) for j in (0, 1)):
                        errors.append("%s: cama incompleta en %d,%d" % (m.id, x, y))
                if m.at(x, y) == "Z" and m.at(x - 1, y) != "Z" and m.at(x, y - 1) != "Z":
                    if not all(m.at(x + i, y + j) in ("Z", "D") for i in range(6) for j in range(4)):
                        errors.append("%s: laboratorio incompleto en %d,%d" % (m.id, x, y))
        # dos NPC nunca comparten casilla en el mismo paso (las marcas visuales tampoco)
        for step in STEPS:
            where = {}
            for o in m.objects:
                if o["type"] != "npc":
                    continue
                p = o["props"]
                if p.get("desde", 0) <= step <= p.get("hasta", 99):
                    key = (o["tx"], o["ty"])
                    if key in where:
                        errors.append("%s: dos NPC en %s en el paso %d (%s y %s)" % (m.id, key, step, where[key], o["name"] or p.get("sprite")))
                    where[key] = o["name"] or p.get("sprite")
        # alcanzabilidad en cada paso: todo lo interactuable y todas las casillas transitables se alcanzan
        for step in STEPS:
            seen = reach(m, step)
            for o in m.objects:
                x, y = o["tx"], o["ty"]
                if allowed_cut(m, step, x, y):
                    continue
                if o["type"] == "door" and (x, y) not in seen:
                    errors.append("%s: puerta %d,%d inalcanzable (paso %d)" % (m.id, x, y, step))
                if o["type"] in ("npc", "sign"):
                    if o["type"] == "npc":
                        p = o["props"]
                        if not (p.get("desde", 0) <= step <= p.get("hasta", 99)):
                            continue
                    near = [(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                    if not any(n in seen for n in near):
                        errors.append("%s: %s %s inalcanzable (paso %d)" % (m.id, o["type"], o.get("name") or (x, y), step))
            for y in range(m.h):
                for x in range(m.w):
                    if m.walkable(x, y, step) and (x, y) not in seen and not allowed_cut(m, step, x, y):
                        errors.append("%s: casilla transitable aislada %d,%d (paso %d)" % (m.id, x, y, step))
    # puertas reciprocas
    for m in maps.values():
        for o in m.objects:
            if o["type"] != "door":
                continue
            p = o["props"]
            dest = maps[p["destino"]]
            back = [d for d in dest.objects if d["type"] == "door" and d["props"]["destino"] == m.id]
            if not back:
                errors.append("%s: la puerta %d,%d no tiene vuelta" % (m.id, o["tx"], o["ty"]))
    return errors


# ------------------------------------------------------------------- Tiled
def prop(name, value):
    t = "string"
    if isinstance(value, bool):
        t = "bool"
    elif isinstance(value, int):
        t = "int"
    return {"name": name, "type": t, "value": value}


def to_tiled(m):
    idx = {c: i for i, (c, _, _) in enumerate(LEGEND)}
    data = [idx[m.g[y][x]] + 1 for y in range(m.h) for x in range(m.w)]
    tiles = []
    for i, (c, name, _) in enumerate(LEGEND):
        tiles.append({"id": i, "type": name, "properties": [prop("char", c)]})
    cols = 8
    rows = (len(LEGEND) + cols - 1) // cols
    objects = []
    for n, o in enumerate(m.objects, start=1):
        d = {
            "id": n, "name": o["name"], "type": o["type"], "x": o["tx"] * TILE, "y": o["ty"] * TILE,
            "width": o.get("w", 1) * TILE, "height": o.get("h", 1) * TILE, "rotation": 0, "visible": True,
            "properties": [prop(k, v) for k, v in o["props"].items()],
        }
        objects.append(d)
    return {
        "compressionlevel": -1, "type": "map", "version": "1.10", "tiledversion": "1.10.2",
        "orientation": "orthogonal", "renderorder": "right-down", "infinite": False,
        "width": m.w, "height": m.h, "tilewidth": TILE, "tileheight": TILE,
        "nextlayerid": 3, "nextobjectid": len(objects) + 1,
        "properties": [prop("nombre", m.name), prop("tipo", m.kind)] + ([prop("tema", m.theme)] if m.theme else [])
                      + [prop(k, v) for k, v in m.mprops.items()],
        "tilesets": [{
            "firstgid": 1, "name": "leyenda", "image": "leyenda.png",
            "imagewidth": cols * TILE, "imageheight": rows * TILE,
            "tilewidth": TILE, "tileheight": TILE, "tilecount": len(LEGEND), "columns": cols,
            "margin": 0, "spacing": 0, "tiles": tiles,
        }],
        "layers": [
            {"id": 1, "name": "terreno", "type": "tilelayer", "width": m.w, "height": m.h,
             "x": 0, "y": 0, "opacity": 1, "visible": True, "data": data},
            {"id": 2, "name": "objetos", "type": "objectgroup", "draworder": "topdown",
             "x": 0, "y": 0, "opacity": 1, "visible": True, "objects": objects},
        ],
    }


def write_legend_png():
    import pixlib as P
    cols = 8
    rows = (len(LEGEND) + cols - 1) // cols
    im = P.Img(cols * TILE, rows * TILE, P.C("20242e"))
    for i, (_, _, col) in enumerate(LEGEND):
        c = P.C(col)
        x0, y0 = (i % cols) * TILE, (i // cols) * TILE
        im.rect(x0, y0, TILE, TILE, P.shade(c, 0.6))
        im.rect(x0 + 2, y0 + 2, TILE - 4, TILE - 4, c)
    P.write_png(os.path.join(OUT, "leyenda.png"), im)


def ascii_dump(m):
    rows = []
    marks = {}
    for o in m.objects:
        if o["type"] == "npc":
            marks[(o["tx"], o["ty"])] = "n" if not o["props"].get("marca") else "*"
        elif o["type"] == "door":
            marks[(o["tx"], o["ty"])] = "d"
        elif o["type"] == "spawn":
            marks[(o["tx"], o["ty"])] = "@"
    for y in range(m.h):
        rows.append("".join(marks.get((x, y), m.g[y][x]) for x in range(m.w)))
    return "\n".join("%2d %s" % (i, r) for i, r in enumerate(rows))


def main():
    pueblo, houses = build_pueblo()
    interiors = build_interiors()
    ruta = build_ruta()
    lago = build_lago()
    link_doors(pueblo, houses, interiors)
    link_outdoors(pueblo, ruta, lago)
    maps = {"pueblo": pueblo, "ruta_201": ruta, "lago_veraz": lago}
    for k, (m, _) in interiors.items():
        maps[k] = m
    errors = validate(maps)
    if errors:
        print("ERRORES EN LOS MAPAS:")
        for e in errors:
            print(" -", e)
        if "--ascii" in sys.argv:
            for mid in ("pueblo", "ruta_201", "lago_veraz"):
                print("\n== " + mid)
                print(ascii_dump(maps[mid]))
        sys.exit(1)
    if "--ascii" in sys.argv:
        for mid in ("pueblo", "ruta_201", "lago_veraz"):
            print("\n== " + mid)
            print(ascii_dump(maps[mid]))
        return maps
    os.makedirs(OUT, exist_ok=True)
    for mid, m in maps.items():
        with open(os.path.join(OUT, mid + EXT), "w", encoding="utf-8", newline="\n") as f:
            json.dump(to_tiled(m), f, ensure_ascii=False, indent=1)
            f.write("\n")
    write_legend_png()
    print("mapas escritos en maps/: " + ", ".join(maps))
    return maps


if __name__ == "__main__":
    main()
