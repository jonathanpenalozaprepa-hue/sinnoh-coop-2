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
import re
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cave_maps  # noqa: E402
import interiors_city  # noqa: E402
import interiors_north  # noqa: E402
import outdoor_north  # noqa: E402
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
    ("O", "Boca de cueva 4x3 (bloquea)", "5c4f47"),
    ("A", "Centro Pokemon 4x3 (bloquea)", "e04848"),
    ("N", "Tienda Pokemon 4x3 (bloquea)", "3f78c8"),
    ("V", "Gimnasio de planta 6x4 (bloquea)", "3f9a5b"),
    ("R", "Central eolica 6x4 (bloquea)", "c9d2e2"),
    ("U", "Edificio Galaxia 6x5 (bloquea)", "6a5a8a"),
    ("J", "Molino de viento 3x4 (bloquea)", "f6f8fc"),
    ("p", "Floristeria 4x3 (bloquea)", "f08aa8"),
    ("h", "Arbol de miel 2x2 (bloquea)", "e0a030"),
    ("s", "Estatua 2x2 (bloquea)", "9c9ca8"),
]
## Disenos segun el oficio que dice el nombre.
def class_sprite(name, old):
    fem = old in ("woman","kid_f","old_f","assistant")
    table=[(r"^Joven","youngster"),(r"^Chica","lass"),(r"^Alumn","schoolkid" if not fem else None),(r"^Cazabichos","bug_catcher"),
      (r"^(Montañer|Montañista)","hiker"),(r"^Campista","camper"),(r"^(Dominguera|Excursionista)","picnicker" if fem else "camper"),
      (r"^Veteran","veteran_f" if fem else "veteran"),(r"^(Investigador|Científic|Dra\.)","scientist"),
      (r"^Recluta","grunt_f" if fem else "grunt_m"),(r"^Comandante Venus","commander_venus"),(r"^Comandante Ceres","commander_ceres"),
      (r"^Pescador","fisher_f" if fem else "fisher"),(r"^Ciclista","cyclist"),(r"^Guardia","officer"),(r"^Payaso","clown"),
      (r"^Pintora","painter"),(r"^Poeta","musician"),(r"^Miner[oa]","worker_f" if fem else None),(r"^Karateka","black_belt"),
      (r"^Ornitólog","bird_keeper"),(r"^Médium","channeler")]
    for rx,k in table:
        if re.search(rx,name):
            # la Investigadora y la Dra. son mujeres: la bata con gafas ya la tienen
            if k=="scientist" and fem: return old
            return k or old
    return old
SPRITES = ["kid_m", "kid_f", "old_m", "old_f", "man", "woman", "worker", "assistant", "prof", "rival_m", "rival_f", "vera", "cintia", "nurse", "youngster", "lass", "schoolkid", "schoolkid_f", "preschooler", "ace_m", "ace_f", "lady", "gentleman", "hiker", "fisher", "fisher_f", "bug_catcher", "camper", "picnicker", "swimmer_m", "swimmer_f", "cyclist", "roughneck", "scientist", "officer", "black_belt", "worker_f", "chef", "waiter", "hex_maniac", "channeler", "psychic", "veteran", "veteran_f", "bird_keeper", "painter", "musician", "grunt_m", "grunt_f", "commander_venus", "commander_ceres", "clown", "pokemaniac", "cosplayer", "bird", "case", "pc"]
WALKABLE = ".,=fBD_rX"
HOUSES = {"H": "red", "I": "blue", "L": "ochre", "O": "cave"}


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
        sprite = class_sprite(name, sprite)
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
        "Cuando nos crucemos en el camino a Pueblo Arena, ¡prepárense para un combate!"), desde=6)
    m.npc(18, 13, "Dalia", "rival_f", "abajo", text(
        "Dante y yo siempre vamos juntos: él ataca y yo lo cubro.",
        "Ustedes también son dos, ¿verdad? Veremos quién se coordina mejor."), desde=6)
    # los obreros cierran la salida norte hasta que el profesor los autorice (paso 2); estan donde el camino mide dos casillas
    # y tiene bosque a los lados, asi que no se pueden rodear
    m.npc(20, 2, "Beto", "worker", "abajo", text(
        "Lo sentimos, jóvenes: la Ruta 201 está cerrada por seguridad.",
        "Hay Pokémon salvajes en la hierba alta y nadie debe salir sin un compañero.",
        "Hablen primero con el Profesor Almendra, en el laboratorio."), desde=0, hasta=1)
    m.npc(21, 2, "Nico", "worker", "abajo", text(
        "Ya lo oyeron. Hasta que el profesor lo autorice, nadie pasa."), desde=0, hasta=1)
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
    m.mprops["encuentros"] = "starly:2-4:30,bidoof:2-4:30,pidgey:2-4:15,sentret:2-4:10,rattata:2-4:10,zigzagoon:2-4:5"
    m.mprops["encuentros_tarde"] = "starly:2-4:30,bidoof:2-4:30,pidgey:2-4:15,sentret:2-4:10,rattata:2-4:10,spearow:2-4:5"
    m.mprops["encuentros_noche"] = "starly:2-4:25,bidoof:2-4:25,hoothoot:2-4:15,poochyena:2-4:10,rattata:2-4:10,zigzagoon:2-4:10,taillow:2-4:5"
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 4 or y >= H - 2:    # el norte esta cerrado: bosque hasta la fila 3
                m.set(x, y, "#")
    # camino principal (2 casillas de ancho) en forma de S, de sur a norte
    for r in [(14, 36, 15, 45), (14, 34, 19, 35), (18, 26, 19, 33), (12, 24, 19, 25),
              (12, 14, 13, 23), (12, 12, 19, 13), (18, 7, 19, 11)]:
        m.fill(r[0], r[1], r[2], r[3], "=")
    m.fill(0, 18, 11, 19, "=")                  # desvio al oeste: Lago Veraz
    # hierba alta
    for r in [(4, 28, 11, 34), (22, 27, 27, 34), (3, 37, 10, 42), (18, 38, 26, 42),
              (16, 15, 25, 22), (3, 6, 9, 15), (21, 5, 26, 11), (13, 5, 16, 10)]:
        m.fill(r[0], r[1], r[2], r[3], ",")
    # arboles y flores
    cands = []
    for i, y in enumerate(range(5, H - 4, 3)):
        cands.append((2 + (i * 5) % 6, y))
        cands.append((W - 4 - (i * 7) % 6, y))
    m.fill(20, 7, W - 1, 8, "=")                # salida este: Pueblo Arena
    scatter_trees(m, cands)
    sprinkle_flowers(m, 2, 4, W - 3, H - 3)
    # carteles
    signs = {
        (16, 42): text("RUTA 201", "↓ Pueblo Brisa", "↑ Pueblo Arena"),
        (14, 18): text("←  LAGO VERAZ", "↑  Pueblo Arena"),
        (24, 6): text("PUEBLO ARENA  →"),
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
        "¡Por fin terminaron las obras!", "Sigan el camino al este y llegarán a Pueblo Arena."))
    m.obj("spawn", 14, 43, jugador=0)
    m.obj("spawn", 15, 43, jugador=1)
    return m


# ---------------------------------------------------------------- Pueblo Arena
def build_arena():
    W, H = 40, 30
    m = Map("pueblo_arena", "Pueblo Arena", "exterior", W, H, ".")
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 2 or y >= H - 2:
                m.set(x, y, "#")
    # el mar, al sureste
    m.fill(24, 21, W - 1, H - 1, "~")
    m.fill(31, 17, W - 1, 20, "~")
    # caminos
    m.fill(0, 14, 33, 15, "=")                   # calle principal, desde la Ruta 201
    m.fill(19, 0, 20, 13, "=")                   # salida norte (Ruta 202)
    m.fill(10, 16, 11, 23, "=")
    m.fill(6, 22, 20, 23, "=")
    buildings = [("Z", 5, 7), ("H", 13, 9), ("I", 24, 9), ("L", 5, 18), ("L", 15, 18)]
    for ch, x, y in buildings:
        dx, dy = (2, 3) if ch == "Z" else (1, 2)
        if ch == "Z":
            m.lab(x, y)
        else:
            m.house(x, y, ch)
        m.fill(x + dx, y + dy + 1, x + dx + 1, 13 if y < 14 else 22, "=")
        # puertas cerradas hasta que existan los interiores
        for i in (0, 1):
            m.obj("door", x + dx + i, y + dy, destino=m.id, destino_x=x + dx + i, destino_y=y + dy + 1,
                  mira="abajo", bloqueada_hasta=99)
    m.fill(29, 4, 35, 10, ",")
    scatter_trees(m, [(2, 2), (2, 11), (2, 24), (5, 25), (11, 3), (15, 3), (23, 3), (33, 12), (36, 8), (2, 18), (21, 17), (26, 17)])
    sprinkle_flowers(m, 2, 2, W - 3, H - 3, 19)
    signs = {
        (3, 13): text("PUEBLO ARENA", "«Donde la arena saluda al mar.»", "← Ruta 201"),
        (11, 11): text("LABORATORIO DEL PROF. SERBAL"),
        (17, 12): text("CENTRO POKÉMON"),
        (28, 12): text("TIENDA POKÉMON"),
        (18, 3): text("RUTA 202  ↑", "Al norte: Ciudad Jubileo."),
        (28, 7): text("¡Cuidado! Hierba alta."),
    }
    for (x, y), t in signs.items():
        m.set(x, y, "S")
        m.obj("sign", x, y, texto=t)
    m.npc(16, 16, "Paula", "woman", "abajo", text("¡Bienvenidos a Pueblo Arena!", "Por aquí siempre huele a mar."))
    m.npc(23, 19, "Don Ramiro", "old_m", "derecha", text("Antes venía a pescar cada mañana.", "Ahora solo vengo a ver las olas."))
    m.npc(30, 13, "Nando", "kid_m", "abajo", text("El Profesor Serbal lleva días buscando algo.", "Se le veía muy preocupado."))
    m.obj("spawn", 2, 14, jugador=0)
    m.obj("spawn", 2, 15, jugador=1)
    return m


# ---------------------------------------------------------------- camino al primer gimnasio
def base_map(mid, name, w, h):
    m = Map(mid, name, "exterior", w, h, ".")
    for y in range(h):
        for x in range(w):
            if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
                m.set(x, y, "#")
    return m


def closed_building(m, ch, x, y, street_y):
    """Edificio con la puerta cerrada (aun sin interior) y un camino hasta la calle que tiene debajo."""
    dx, dy = (2, 3) if ch == "Z" else (1, 2)
    if ch == "Z":
        m.lab(x, y)
    else:
        m.house(x, y, ch)
    m.fill(x + dx, y + dy + 1, x + dx + 1, street_y, "=")
    for i in (0, 1):
        m.obj("door", x + dx + i, y + dy, destino=m.id, destino_x=x + dx + i, destino_y=y + dy + 1,
              mira="abajo", bloqueada_hasta=99)


def finish_map(m, signs, npcs, trees, spawn_a, spawn_b):
    scatter_trees(m, trees)
    sprinkle_flowers(m, 2, 2, m.w - 3, m.h - 3, 19)
    for (x, y), t in signs.items():
        m.set(x, y, "S")
        m.obj("sign", x, y, texto=t)
    for x, y, name, sprite, mira, t in npcs:
        m.npc(x, y, name, sprite, mira, t)
    m.obj("spawn", spawn_a[0], spawn_a[1], jugador=0)
    m.obj("spawn", spawn_b[0], spawn_b[1], jugador=1)
    return m


def border_trees(w, h):
    out = []
    for i, y in enumerate(range(3, h - 4, 4)):
        out += [(2 + i % 3, y), (w - 4 - (i * 2) % 3, y)]
    return out


def build_ruta_202():
    m = base_map("ruta_202", "Ruta 202", 30, 40)
    m.mprops["encuentros"] = "bidoof:3-6:25,shinx:3-6:20,starly:3-6:15,kricketot:3-6:10,zigzagoon:3-6:10,poochyena:3-6:10,ledyba:3-6:10"
    m.mprops["encuentros_tarde"] = "bidoof:3-6:30,shinx:3-6:20,starly:3-6:15,zigzagoon:3-6:10,poochyena:3-6:10,ledyba:3-6:10,rattata:3-6:5"
    m.mprops["encuentros_noche"] = "bidoof:3-6:25,shinx:3-6:20,starly:3-6:10,kricketot:3-6:10,poochyena:3-6:15,hoothoot:3-6:10,zubat:3-6:10"
    for r in [(14, 28, 15, 39), (14, 27, 21, 28), (20, 13, 21, 28), (14, 13, 21, 14), (14, 0, 15, 14)]:
        m.fill(*r, "=")
    for r in [(5, 30, 11, 35), (19, 31, 25, 36), (8, 18, 16, 24), (23, 15, 26, 24), (5, 5, 11, 10), (18, 4, 24, 9)]:
        m.fill(*r, ",")
    return finish_map(
        m, {(16, 36): text("RUTA 202", "↓ Pueblo Arena", "↑ Ciudad Jubileo")},
        [(18, 26, "Hugo", "man", "abajo", text("Ciudad Jubileo está al norte.", "¡Es enorme!"))],
        border_trees(30, 40), (14, 37), (15, 37))


def build_jubileo():
    m = base_map("ciudad_jubileo", "Ciudad Jubileo", 48, 38)
    m.fill(23, 2, 24, 37, "=")
    m.fill(3, 18, 47, 19, "=")
    m.fill(9, 32, 41, 33, "=")
    m.fill(19, 22, 28, 25, "=")                  # plaza
    m.fill(23, 0, 24, 2, "=")                    # salida a la Ruta 204
    m.fill(0, 18, 2, 19, "=")                    # salida a la Ruta 218
    for ch, x in (("Z", 6), ("I", 15), ("H", 29), ("I", 38)):
        closed_building(m, ch, x, 9 if ch != "Z" else 8, 17)
    for ch, x in (("L", 9), ("H", 15), ("L", 30), ("I", 38)):
        closed_building(m, ch, x, 27, 31)
    closed_building(m, "I", 12, 22, 31)          # Television Jubileo
    signs = {
        (26, 35): text("CIUDAD JUBILEO", "«La ciudad donde todo se conecta.»"),
        (6, 12): text("ESCUELA DE ENTRENADORES"),
        (33, 12): text("CENTRO POKÉMON"),
        (42, 12): text("TIENDA POKÉMON"),
        (18, 12): text("COMPAÑÍA POKÉTCH"),
        (44, 17): text("RUTA 203  →", "Al este: Ciudad Pirita."),
        (22, 3): text("RUTA 204  ↑", "Al norte: Pueblo Aromaflor."),
        (4, 17): text("←  RUTA 218", "Al oeste: la costa."),
        (11, 25): text("TELEVISIÓN JUBILEO"),
    }
    npcs = [(21, 21, "Sofía", "woman", "abajo", text("¡Bienvenidos a Ciudad Jubileo!", "Si buscan un gimnasio, vayan al este, a Ciudad Pirita.")),
            (27, 23, "Bruno", "old_m", "izquierda", text("Qué ciudad tan grande.", "Yo siempre me pierdo.")),
            (36, 21, "Iván", "kid_m", "abajo", text("El líder de Pirita usa Pokémon de tipo Roca."))]
    return finish_map(m, signs, npcs, border_trees(48, 38) + [(13, 3), (19, 3), (27, 3), (33, 3), (33, 22)],
                      (23, 35), (24, 35))


def build_ruta_203():
    m = base_map("ruta_203", "Ruta 203", 48, 22)
    m.mprops["encuentros"] = "starly:5-8:25,shinx:5-8:20,bidoof:5-8:15,abra:5-8:10,kricketot:5-8:10,nidoran_f:5-8:5,nidoran_m:5-8:5,mankey:5-8:5,spearow:5-8:5"
    m.mprops["encuentros_tarde"] = "starly:5-8:25,shinx:5-8:20,bidoof:5-8:20,abra:5-8:10,nidoran_f:5-8:5,nidoran_m:5-8:5,mankey:5-8:10,spearow:5-8:5"
    m.mprops["encuentros_noche"] = "starly:5-8:20,shinx:5-8:20,bidoof:5-8:15,abra:5-8:10,kricketot:5-8:10,zubat:5-8:10,nidoran_f:5-8:5,nidoran_m:5-8:5,poochyena:5-8:5"
    for r in [(0, 10, 13, 11), (12, 6, 13, 11), (12, 6, 27, 7), (26, 6, 27, 15), (26, 14, 39, 15), (38, 10, 39, 15), (38, 10, 47, 11)]:
        m.fill(*r, "=")
    m.fill(16, 11, 22, 16, "~")
    for r in [(4, 3, 9, 7), (4, 14, 10, 18), (30, 3, 36, 10), (30, 17, 37, 19), (42, 14, 45, 18)]:
        m.fill(*r, ",")
    return finish_map(
        m, {(4, 9): text("RUTA 203", "← Ciudad Jubileo", "Ciudad Pirita →"), (41, 9): text("CIUDAD PIRITA  →")},
        [(24, 9, "Raúl", "worker", "abajo", text("Voy de camino a la mina de Pirita.", "Sigan al este."))],
        [(2, 2), (2, 18), (23, 2), (23, 17), (41, 2), (44, 5), (13, 18), (33, 12)], (2, 10), (2, 11))


def build_pirita():
    m = base_map("ciudad_pirita", "Ciudad Pirita", 44, 36)
    m.fill(0, 16, 38, 17, "=")
    m.fill(21, 18, 22, 29, "=")
    m.fill(7, 28, 36, 29, "=")
    m.fill(36, 2, 37, 15, "=")
    m.fill(36, 0, 37, 1, "=")                    # salida norte a la Ruta 207
    closed_building(m, "H", 7, 10, 15)
    closed_building(m, "I", 15, 10, 15)
    closed_building(m, "Z", 26, 8, 15)           # gimnasio
    for x in (8, 14, 27, 33):
        closed_building(m, "L", x, 22, 27)
    # la mina, al sur
    m.fill(36, 28, 40, 29, "=")
    m.house(38, 25, "O")                         # boca de la mina
    m.fill(21, 30, 22, 30, "=")
    signs = {
        (3, 15): text("CIUDAD PIRITA", "«La ciudad de la energía.»"),
        (31, 13): text("GIMNASIO DE CIUDAD PIRITA", "Líder: Roco"),
        (11, 13): text("CENTRO POKÉMON"),
        (19, 13): text("TIENDA POKÉMON"),
        (37, 26): text("MINA PIRITA  →", "Cuidado al entrar."),
        (35, 3): text("RUTA 207  ↑", "Abierta cuando Vetusta esté en calma."),
    }
    npcs = [(19, 19, "Marta", "woman", "derecha", text("El gimnasio es el edificio grande de piedra.")),
            (24, 30, "Pepe", "worker", "arriba", text("La entrada de la mina está al sureste, junto a las casas."))]
    return finish_map(m, signs, npcs, border_trees(44, 36) + [(3, 4), (11, 4), (18, 4), (23, 20), (40, 20), (3, 24)],
                      (2, 16), (2, 17))


def link_gym_road(arena, r202, jub, r203, pirita, caves):
    def join(a, cells_a, b, cells_b, ab, ba):
        """Une dos bordes. Al cruzar se aparece una casilla hacia dentro del otro mapa."""
        def inward(m, x, y):
            return (1 if x == 0 else m.w - 2 if x == m.w - 1 else x), (1 if y == 0 else m.h - 2 if y == m.h - 1 else y)
        for (ax, ay), (bx, by) in zip(cells_a, cells_b):
            tx, ty = inward(b, bx, by)
            a.obj("door", ax, ay, destino=b.id, destino_x=tx, destino_y=ty, mira=ab)
            tx, ty = inward(a, ax, ay)
            b.obj("door", bx, by, destino=a.id, destino_x=tx, destino_y=ty, mira=ba)
    join(arena, [(19, 0), (20, 0)], r202, [(14, 39), (15, 39)], "arriba", "abajo")
    join(r202, [(14, 0), (15, 0)], jub, [(23, 37), (24, 37)], "arriba", "abajo")
    join(jub, [(47, 18), (47, 19)], r203, [(0, 10), (0, 11)], "derecha", "izquierda")
    g1, g2, m1, m2, g3 = caves
    join(r203, [(47, 10), (47, 11)], g1, [(0, 8), (0, 9)], "derecha", "izquierda")
    join(g1, [(29, 8), (29, 9)], pirita, [(0, 16), (0, 17)], "derecha", "izquierda")
    for i in (0, 1):
        pirita.obj("door", 39 + i, 27, destino=m1.id, destino_x=14 + i, destino_y=20, mira="arriba")
        m1.obj("door", 14 + i, 21, destino=pirita.id, destino_x=39 + i, destino_y=28, mira="abajo")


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
    for x0, y0, x1, y1 in ((6, 22, 22, 23), (28, 17, 33, 21), (28, 7, 33, 11)):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if m.at(x, y) == ".":
                    m.set(x, y, ",")
    m.mprops["encuentros"] = "bidoof:2-4:50,starly:2-4:50"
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
                   6: text("¿Un maletín? ¿Y deben llevarlo hasta Pueblo Arena?", "Es un viaje largo. Abríguense y cuídense mucho los dos.")})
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
    m.npc(6, 7, "Dante", "rival_m", "abajo", text("Hmpf."), desde=4, hasta=5)
    m.npc(9, 7, "Dalia", "rival_f", "abajo", text("¡Los alcanzaremos pronto!"), desde=4, hasta=5)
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


def link_outdoors(pueblo, ruta, lago, arena):
    for i in (0, 1):
        ruta.obj("door", 29, 7 + i, destino="pueblo_arena", destino_x=1, destino_y=14 + i, mira="derecha")
        arena.obj("door", 0, 14 + i, destino="ruta_201", destino_x=28, destino_y=7 + i, mira="izquierda")
        pueblo.obj("door", 20 + i, 0, destino="ruta_201", destino_x=14 + i, destino_y=44, mira="arriba")
        ruta.obj("door", 14 + i, 45, destino="pueblo", destino_x=20 + i, destino_y=1, mira="abajo")
        ruta.obj("door", 0, 18 + i, destino="lago_veraz", destino_x=34, destino_y=13 + i, mira="izquierda")
        lago.obj("door", 35, 13 + i, destino="ruta_201", destino_x=1, destino_y=18 + i, mira="derecha")


# ---------------------------------------------------------------- validacion
STEPS = range(0, 7)          # pasos de la historia (StoryData.INTRO .. GO_ARENA)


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
                if m.at(x, y) not in "#~" and not m.door_at(x, y):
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
                    if k.startswith("texto@") and not (0 <= int(k[6:]) <= 27):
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
                    if not any(n in seen for n in near) and not m.mprops.get("surf"):
                        errors.append("%s: %s %s inalcanzable (paso %d)" % (m.id, o["type"], o.get("name") or (x, y), step))
            for y in range(m.h):
                for x in range(m.w):
                    if m.walkable(x, y, step) and (x, y) not in seen and not m.mprops.get("surf") and not allowed_cut(m, step, x, y):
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


def free_npc(m, name, sprite, texto, near):
    """Pone un personaje en la casilla libre mas cercana a `near` sin cerrar pasos."""
    def ok(x, y):
        return all(m.at(x + dx, y + dy) in "._f=r" and not m.npc_at(x + dx, y + dy) and not m.door_at(x + dx, y + dy)
                   for dx in (-1, 0, 1) for dy in (-1, 0, 1))
    cells = sorted(((x, y) for y in range(1, m.h - 1) for x in range(1, m.w - 1)),
                   key=lambda c: (abs(c[0] - near[0]) + abs(c[1] - near[1]), c))
    for x, y in cells:
        if ok(x, y):
            m.npc(x, y, name, sprite, "abajo", texto)
            return
    raise AssertionError("sin sitio para %s en %s" % (name, m.id))


def life_extras(maps):
    """Subsuelo, bases, personajes de los sistemas de vida, parcelas, arboles de miel y rincones con Corte."""
    for mid, name, sprite, near in (("casa_vetusta_1", "Intercambista Charo", "woman", (4, 4)),
                                    ("casa_vetusta_2", "Juez de Nombres", "old_m", (7, 4)),
                                    ("casa_vetusta_3", "Herbolaria Salvia", "old_f", (4, 4)),
                                    ("casa_vetusta_4", "Vecina Rosa", "woman", (7, 4)),
                                    ("casa_pirita_2", "Dra. Fósil", "assistant", (4, 4)),
                                    ("ciudad_vetusta", "Montañero Subsuelo", "worker", (12, 28))):
        free_npc(maps[mid], name, sprite, "Hola a los dos.", near)
    for o in maps["casa_pirita_2"].objects:
        if o["type"] == "npc" and o["name"] == "Coleccionista Ema":
            o["props"]["texto"] = "Bienvenidos al Museo Minero de Pirita.\nLa doctora revive fósiles."

    ug = Map("subsuelo", "Subsuelo", "interior", 46, 36, "W", "cueva")
    ug.fill(2, 2, 43, 33, "_")
    for x in range(7, 40, 8):
        for y in range(7, 30, 7):
            ug.fill(x, y, x + 2, y + 1, "W")
            ug.fill(x + 1, y + 2, x + 2, y + 2, "W")
    for i in (0, 1):
        ug.obj("spawn", 22 + i, 31, jugador=i)
    free_npc(ug, "Tratante de Esferas", "worker", "Las paredes que brillan esconden tesoros.", (26, 31))
    maps[ug.id] = ug
    for n in (1, 2):
        base = Map("base_%d" % n, "Base secreta", "interior", 15, 11, "W", "cueva")
        base.fill(1, 2, 13, 9, "_")
        for i in (0, 1):
            base.obj("spawn", 6 + i, 8, jugador=i)
        maps[base.id] = base

    # rincones cerrados por un arbolito (ver WorldSave.TREES)
    for mid in ("ruta_205", "ruta_204_norte"):
        m = maps[mid]
        m.fill(2, 5, 6, 9, "#")
        m.fill(3, 6, 5, 8, ".")
        m.set(6, 7, ".")
        m.set(7, 7, ".")
        for y in (6, 8):
            m.set(7, y, "#")
        for x in (8, 9):
            for y in (6, 7, 8):
                m.set(x, y, ".")

    taken = set()

    def clear(m, x, y):
        return m.at(x, y) in ".f" and not m.npc_at(x, y) and not m.door_at(x, y)

    def rows(mid, count, near):
        m = maps[mid]
        cells = sorted(((x, y) for y in range(3, m.h - 3) for x in range(3, m.w - 3)),
                       key=lambda c: (abs(c[0] - near[0]) + abs(c[1] - near[1]), c))
        for x, y in cells:
            if all(clear(m, x + dx, y + dy) and (mid, x + dx, y + dy) not in taken
                   for dx in range(-1, count + 1) for dy in (-1, 0, 1)):
                taken.update((mid, x + dx, y) for dx in range(count))
                return [[mid, x + dx, y] for dx in range(count)]
        raise AssertionError("sin sitio para parcelas en " + mid)

    plots = []
    for mid, near in (("pueblo_aromaflor", (8, 24)), ("ruta_204", (20, 20)), ("ruta_205", (12, 40)), ("ciudad_vetusta", (18, 40))):
        plots += rows(mid, 4, near)
    trees = []
    for mid, near in (("ruta_204", (8, 30)), ("ruta_205", (30, 18)), ("valle_eolico", (16, 24)), ("ruta_205_norte", (24, 30))):
        m = maps[mid]
        cells = sorted(((x, y) for y in range(3, m.h - 4) for x in range(3, m.w - 4)),
                       key=lambda c: (abs(c[0] - near[0]) + abs(c[1] - near[1]), c))
        for x, y in cells:
            if all(clear(m, x + dx, y + dy) and (mid, x + dx, y + dy) not in taken for dx in range(-1, 3) for dy in range(-1, 3)):
                m.fill(x, y, x + 1, y + 1, "h")
                break
    for mid, m in maps.items():
        for y in range(m.h):
            for x in range(m.w):
                if m.at(x, y) == "h" and (mid, x, y) not in taken:
                    trees.append([mid, x, y])
                    taken.update((mid, x + dx, y + dy) for dx in (0, 1) for dy in (0, 1))
    return {"plots": plots, "trees": trees}


def main():
    pueblo, houses = build_pueblo()
    interiors = build_interiors()
    ruta = build_ruta()
    lago = build_lago()
    arena = build_arena()
    link_doors(pueblo, houses, interiors)
    link_outdoors(pueblo, ruta, lago, arena)
    road = [build_ruta_202(), build_jubileo(), build_ruta_203(), build_pirita()]
    caves = cave_maps.build(Map)
    link_gym_road(arena, *road, caves)
    city = interiors_city.build(room)
    outside = {"pueblo_arena": arena}
    outside.update({m.id: m for m in road})
    extra_rooms = interiors_city.open_doors(outside, city)
    north = outdoor_north.build(Map, road[1])
    north += interiors_city.open_doors({m.id: m for m in north}, interiors_north.build(room))
    interiors_city.decorate(outside)
    r207 = outdoor_north.ruta_207(Map)
    north.append(r207)
    for i in (0, 1):
        outside["ciudad_pirita"].obj("door", 36 + i, 0, destino="ruta_207", destino_x=14 + i, destino_y=34, mira="arriba", bloqueada_hasta=26)
    vetusta = next(m for m in north if m.id == "ciudad_vetusta")
    vetusta.npc(21, 15, "Ciclista Ramiro", "man", "abajo", "Mi tienda de bicicletas cerró por culpa de esos tipos.")
    vetusta.npc(33, 15, "Cintia", "cintia", "abajo", "La estatua de esta ciudad guarda muchos secretos.", desde=27)
    vetusta.npc(10, 23, "Ayudante Vera", "vera", "abajo", "El profesor quiere que sigamos llenando la Pokédex.", desde=27)
    maps = {"pueblo": pueblo, "ruta_201": ruta, "lago_veraz": lago, "pueblo_arena": arena}
    for extra in road:
        maps[extra.id] = extra
    for extra in extra_rooms + caves + north:
        maps[extra.id] = extra
    for k, (m, _) in interiors.items():
        maps[k] = m
    spots = life_extras(maps)
    # Tablas de encuentros de Platino (mandan sobre las escritas en cada mapa).
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "encuentros.json"), encoding="utf-8") as f:
        for mid, tables in json.load(f).items():
            if mid in maps:
                maps[mid].mprops.update(tables)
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
    with open(os.path.join(OUT, "life_spots.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(spots, f)
        f.write("\n")
    write_legend_png()
    print("mapas escritos en maps/: " + ", ".join(maps))
    return maps


if __name__ == "__main__":
    main()
