"""preview_map: dibuja el mapa completo en un PNG (espejo en Python del renderizador de
Godot: mismas mascaras, capas y orden), para revisar el aspecto sin abrir el motor.

Uso:  python3 tools/preview_map.py [carpeta_salida]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import art_chars  # noqa: E402
import art_objects  # noqa: E402
import art_tiles  # noqa: E402
import gen_map  # noqa: E402
import pixlib as P  # noqa: E402

T = 16
DIRS = ((P.N, 0, -1), (P.E, 1, 0), (P.S, 0, 1), (P.W, -1, 0),
        (P.NE, 1, -1), (P.SE, 1, 1), (P.SW, -1, 1), (P.NW, -1, -1))


class World:
    def __init__(self, rows):
        self.rows = rows
        self.w = len(rows[0])
        self.h = len(rows)

    def ch(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.rows[y][x]
        return None

    def member(self, kind, x, y):
        c = self.ch(x, y)
        if c is None:
            return kind in ("water", "path", "forest")
        if kind == "water":
            return c in "~B#"
        if kind == "path":
            return c in "=B#H"
        if kind == "forest":
            return c == "#"
        if kind == "tgrass":
            return c == ","
        return False

    def mask(self, kind, x, y):
        m = 0
        for bit, dx, dy in DIRS:
            if self.member(kind, x + dx, y + dy):
                m |= bit
        return P.canon(m)


def compose(rows, frame_water, frame_grass, sprites, players):
    wd = World(rows)
    im = P.Img(wd.w * T, wd.h * T)

    def put(name, tx, ty):
        im.blit(sprites[name], tx, ty)

    # 1) suelo
    for y in range(wd.h):
        for x in range(wd.w):
            c = rows[y][x]
            v = int(P.h2(x, y, 3) * 4) % 4
            if c == "f":
                put("flowers_%d" % (int(P.h2(x, y, 4) * 3) % 3), x * T, y * T)
            elif c == "#" and any(wd.ch(x + dx, y + dy) == "=" for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                put("path_255", x * T, y * T)
            else:
                put("grass_%d" % v, x * T, y * T)
    # 2) agua
    for y in range(wd.h):
        for x in range(wd.w):
            if rows[y][x] == "~":
                put("water_%d_%d" % (wd.mask("water", x, y), frame_water), x * T, y * T)
    # 3) decorado: camino, bosque, puente y objetos
    for y in range(wd.h):
        for x in range(wd.w):
            c = rows[y][x]
            if c == "=":
                m = wd.mask("path", x, y)
                if m == 255:
                    k = int(P.h2(x, y, 5) * 4) % 4
                    put("path_255" if k == 0 else "path_255_v%d" % k, x * T, y * T)
                else:
                    put("path_%d" % m, x * T, y * T)
            elif c == "#":
                put("forest_%d" % wd.mask("forest", x, y), x * T, y * T)
            elif c == "B":
                n = 0 if wd.ch(x, y - 1) == "B" else 1
                s = 0 if wd.ch(x, y + 1) == "B" else 1
                w = 0 if wd.ch(x - 1, y) == "B" else 1
                e = 0 if wd.ch(x + 1, y) == "B" else 1
                put("bridge_%d%d%d%d" % (n, s, w, e), x * T, y * T)
    consumed = set()
    houses = 0
    over = []
    for y in range(wd.h):
        for x in range(wd.w):
            c = rows[y][x]
            if (x, y) in consumed:
                continue
            if c == "b":
                put("bush", x * T, y * T)
            elif c == "S":
                put("sign", x * T, y * T)
            elif c == "F":
                l = wd.ch(x - 1, y) == "F"
                r = wd.ch(x + 1, y) == "F"
                k = "m" if (l and r) else ("l" if r else ("r" if l else "s"))
                put("fence_" + k, x * T, y * T)
            elif c == "H":
                for yy in range(y, y + 3):
                    for xx in range(x, x + 4):
                        consumed.add((xx, yy))
                put("house_red" if houses % 2 == 0 else "house_blue", x * T, y * T)
                houses += 1
            elif c == "T":
                for yy in range(y, y + 2):
                    for xx in range(x, x + 2):
                        consumed.add((xx, yy))
                v = 1 if P.h2(x, y, 9) < 0.4 else 0
                put("tree_base_%d" % v, x * T, y * T)
                over.append(("tree_top_%d" % v, x * T, y * T - 8))
    # 4) hierba alta
    for y in range(wd.h):
        for x in range(wd.w):
            if rows[y][x] == ",":
                put("tgrass_%d_%d" % (wd.mask("tgrass", x, y), frame_grass), x * T, y * T)
    # 5) jugadores
    sheets = art_chars.build()
    for (tx, ty, who, row, col) in players:
        sheet = sheets[who]
        spr = sheet.crop(col * 16, row * 24, 16, 24)
        im.blit(spr, tx * T, ty * T - 8)
        if rows[ty][tx] == ",":
            im.blit(sprites["tgrass_feet_%d" % frame_grass], tx * T, ty * T + 9)
    # 6) capa superior: copas de los arboles
    for name, px, py in over:
        put(name, px, py)
    return im


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "build_preview")
    os.makedirs(out, exist_ok=True)
    rows = gen_map.build()
    sprites = {}
    sprites.update(art_tiles.build())
    sprites.update(art_objects.build())
    players = [(3, 10, "char_host", 2, 0), (4, 10, "char_guest", 1, 0),
               (8, 14, "char_host", 0, 1), (23, 5, "char_guest", 3, 2),
               (9, 5 + 0, "char_guest", 0, 0)]
    # (9,5) es un arbusto; lo quitamos para que no quede encima
    players = players[:4] + [(9, 9, "char_guest", 3, 0)]
    for f in (0, 1):
        im = compose(rows, f * 2, f, sprites, players)
        P.write_png(os.path.join(out, "mapa_f%d.png" % f), im.scaled(2))
    im = compose(rows, 0, 0, sprites, players)
    P.write_png(os.path.join(out, "aldea_x4.png"), im.crop(0, 0, 256, 224).scaled(4))
    P.write_png(os.path.join(out, "sur_x4.png"), im.crop(0, 160, 256, 160).scaled(4))
    print("listo ->", os.path.abspath(out))


if __name__ == "__main__":
    main()
