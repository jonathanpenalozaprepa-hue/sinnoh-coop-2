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
SPRITES = ["kid_m", "kid_f", "old_m", "old_f", "man", "woman", "worker", "assistant", "prof", "rival_m", "rival_f"]
WALKABLE = ".,=fBD_rX"
HOUSES = {"H": "red", "I": "blue", "L": "ochre"}


class Map:
    def __init__(self, mid, name, kind, w, h, fill, theme=""):
        self.id, self.name, self.kind, self.w, self.h = mid, name, kind, w, h
        self.theme = theme
        self.g = [[fill] * w for _ in range(h)]
        self.objects = []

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

    def walkable(self, x, y):
        return self.at(x, y) in WALKABLE and not self.npc_at(x, y)

    def npc_at(self, x, y):
        return any(o["type"] == "npc" and (o["tx"], o["ty"]) == (x, y) for o in self.objects)

    def obj(self, kind, x, y, name="", **props):
        self.objects.append({"type": kind, "tx": x, "ty": y, "name": name, "props": props})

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
    # puerta de la Ruta 1 (cerrada por obras)
    m.fill(37, 10, 37, 11, "F")
    # arbustos frente a las casas
    for x, y in ((6, 8), (9, 8), (15, 8), (18, 8), (27, 8), (30, 8)):
        m.set(x, y, "b")
    # arboles 2x2 decorativos
    for x, y in ((3, 13), (3, 16), (3, 20), (11, 4), (21, 4), (24, 6), (33, 5), (35, 13), (20, 21), (17, 15)):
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
        (30, 9): text("LABORATORIO DEL PROF. ALMENDRA", "Estudio de criaturas y su entrenamiento."),
        (11, 18): text("Casa de la Abuela Rosa."),
        (21, 9): text("PUEBLO BRISA", "«Donde el viento trae aventuras.»"),
        (36, 9): text("RUTA 1  →", "Camino cerrado por obras.", "Muy pronto podrán seguir su viaje."),
        (29, 17): text("¡Cuidado! Hierba alta.", "Pueden aparecer criaturas salvajes."),
    }
    for (x, y), t in signs.items():
        m.set(x, y, "S")
        m.obj("sign", x, y, texto=t)
    # personajes
    m.obj("npc", 21, 13, "Lía", sprite="kid_f", mira="abajo", texto=text(
        "¡Hola, {jugador}!", "Dicen que en el estanque viven criaturas de agua.",
        "Pero la Ruta 1 está cerrada, así que por ahora solo podemos mirar."))
    m.obj("npc", 34, 12, "Tomás", sprite="worker", mira="izquierda", texto=text(
        "Estamos arreglando la Ruta 1.", "Cuando terminemos, podrán salir del pueblo.",
        "Mientras tanto, practiquen en la hierba alta del sur."))
    m.obj("npc", 12, 13, "Rafa", sprite="kid_m", mira="abajo", texto=text(
        "¡{companero} y tú forman buen equipo!", "Aquí los combates son de dos contra dos: coordínense."))
    m.obj("npc", 24, 12, "Don Mateo", sprite="old_m", mira="derecha", texto=text(
        "Hace cuarenta años que paseo junto a este estanque.",
        "Antes de que existieran los caminos, el viento guiaba a los viajeros.",
        "Cuídense mucho, muchachos."))
    m.obj("npc", 16, 13, "Dante", sprite="rival_m", mira="abajo", texto=text(
        "¡Ah, ustedes son los nuevos!", "Soy Dante, y ella es mi hermana Dalia.",
        "Somos gemelos y vamos a ser los mejores entrenadores de la región.",
        "Cuando salgan del pueblo, ¡nos veremos en combate!"))
    m.obj("npc", 18, 13, "Dalia", sprite="rival_f", mira="abajo", texto=text(
        "Yo soy Dalia.", "Dante y yo siempre vamos juntos: él ataca y yo lo cubro.",
        "Ustedes también son dos, ¿verdad? Veremos quién se coordina mejor."))
    # inicio de los jugadores (frente a su casa)
    m.obj("spawn", 7, 9, jugador=0)
    m.obj("spawn", 16, 9, jugador=1)
    return m, houses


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
    m.obj("npc", 9, 6, "Mamá", sprite="woman", mira="izquierda", texto=text(
        "¡Hola, {jugador}! Estás en tu casa.", "El Profesor Almendra quiere ver a {anfitrion} y a {invitado}.",
        "Está en el laboratorio, al otro lado de la calle."))
    out["casa_roja"] = (m, cx)

    m, cx = room("casa_azul", "Casa de {invitado}", 12, 9)
    m.bed(9, 2)
    m.set(2, 2, "K"); m.set(3, 2, "K"); m.set(6, 2, "P"); m.set(3, 5, "Q")
    m.fill(4, 5, 7, 6, "r")
    m.obj("npc", 2, 6, "Papá", sprite="man", mira="derecha", texto=text(
        "Buenas, {jugador}.", "Siempre digo que dos cabezas piensan mejor que una.",
        "Lleven a sus criaturas a descansar antes de salir."))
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
    m.obj("npc", 7, 3, "Prof. Almendra", sprite="prof", mira="abajo", texto=text(
        "¡Bienvenidos, {anfitrion} e {invitado}!", "Soy el Profesor Almendra. Estudio a las criaturas de esta región.",
        "Sus aventuras apenas comienzan, y deberán vivirlas juntos.",
        "Cuando la Ruta 1 abra, vuelvan por aquí. ¡Tendré trabajo para ustedes!"))
    m.obj("npc", 11, 7, "Nora", sprite="assistant", mira="izquierda", texto=text(
        "Soy Nora, la asistente del profesor.", "Estas máquinas registran todo lo que aprenden sus criaturas.",
        "¡No toquen los botones rojos!"))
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
            pueblo.obj("door", x + dx + i, y + dy, destino=inner.id, destino_x=cx + i, destino_y=inner.h - 2, mira="arriba")
            inner.obj("door", cx + i, inner.h - 1, destino="pueblo", destino_x=x + dx + i, destino_y=y + dy + 1, mira="abajo")
        inner.obj("spawn", cx, inner.h - 2, jugador=0)
        inner.obj("spawn", cx + 1, inner.h - 2, jugador=1)


# ---------------------------------------------------------------- validacion
def validate(maps):
    errors = []
    for m in maps.values():
        for row in m.g:
            for ch in row:
                if ch not in [c for c, _, _ in LEGEND]:
                    errors.append("%s: caracter desconocido %r" % (m.id, ch))
        if m.kind == "exterior":
            for x in range(m.w):
                if m.at(x, 0) != "#" or m.at(x, m.h - 1) != "#":
                    errors.append("%s: el borde no es bosque" % m.id)
        spawns = [o for o in m.objects if o["type"] == "spawn"]
        if len(spawns) < 2:
            errors.append("%s: faltan inicios" % m.id)
        for o in m.objects:
            x, y = o["tx"], o["ty"]
            if o["type"] == "door":
                if m.at(x, y) not in "DX":
                    errors.append("%s: la puerta %d,%d no esta sobre D/X" % (m.id, x, y))
                p = o["props"]
                dest = maps[p["destino"]]
                if not dest.walkable(p["destino_x"], p["destino_y"]):
                    errors.append("%s: destino de la puerta %d,%d no es transitable" % (m.id, x, y))
                if dest.at(p["destino_x"], p["destino_y"]) in "DX":
                    errors.append("%s: el destino de la puerta %d,%d cae sobre otra puerta" % (m.id, x, y))
            elif o["type"] == "npc":
                if m.at(x, y) not in WALKABLE or m.at(x, y) in "DX":
                    errors.append("%s: el NPC %s esta en una casilla no valida" % (m.id, o["name"]))
                if o["props"].get("sprite") not in SPRITES:
                    errors.append("%s: el NPC %s tiene un sprite desconocido" % (m.id, o["name"]))
            elif o["type"] == "sign":
                if m.at(x, y) != "S":
                    errors.append("%s: cartel %d,%d no esta sobre S" % (m.id, x, y))
            elif o["type"] == "spawn":
                if not m.walkable(x, y):
                    errors.append("%s: inicio %d,%d no transitable" % (m.id, x, y))
        for y in range(m.h):
            for x in range(m.w):
                ch = m.at(x, y)
                if ch in "DX" and not any(o["type"] == "door" and (o["tx"], o["ty"]) == (x, y) for o in m.objects):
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
        # alcanzabilidad: desde el inicio 0 se llega a todo lo interactuable y a todas las puertas
        s0 = [o for o in m.objects if o["type"] == "spawn"][0]
        seen = {(s0["tx"], s0["ty"])}
        q = deque(seen)
        while q:
            cx, cy = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (cx + dx, cy + dy)
                if n not in seen and m.walkable(*n):
                    seen.add(n)
                    q.append(n)
        for o in m.objects:
            if o["type"] in ("door",):
                if (o["tx"], o["ty"]) not in seen:
                    errors.append("%s: puerta %d,%d inalcanzable" % (m.id, o["tx"], o["ty"]))
            if o["type"] in ("npc", "sign"):
                near = [(o["tx"] + dx, o["ty"] + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                if not any(n in seen for n in near):
                    errors.append("%s: %s %s inalcanzable" % (m.id, o["type"], o.get("name") or (o["tx"], o["ty"])))
        # todas las casillas transitables (salvo NPC) se alcanzan
        for y in range(m.h):
            for x in range(m.w):
                if m.walkable(x, y) and (x, y) not in seen:
                    errors.append("%s: casilla transitable aislada %d,%d" % (m.id, x, y))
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
            "width": TILE, "height": TILE, "rotation": 0, "visible": True,
            "properties": [prop(k, v) for k, v in o["props"].items()],
        }
        objects.append(d)
    return {
        "compressionlevel": -1, "type": "map", "version": "1.10", "tiledversion": "1.10.2",
        "orientation": "orthogonal", "renderorder": "right-down", "infinite": False,
        "width": m.w, "height": m.h, "tilewidth": TILE, "tileheight": TILE,
        "nextlayerid": 3, "nextobjectid": len(objects) + 1,
        "properties": [prop("nombre", m.name), prop("tipo", m.kind)] + ([prop("tema", m.theme)] if m.theme else []),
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


def main():
    pueblo, houses = build_pueblo()
    interiors = build_interiors()
    link_doors(pueblo, houses, interiors)
    maps = {"pueblo": pueblo}
    for k, (m, _) in interiors.items():
        maps[k] = m
    errors = validate(maps)
    if errors:
        print("ERRORES EN LOS MAPAS:")
        for e in errors:
            print(" -", e)
        sys.exit(1)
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
