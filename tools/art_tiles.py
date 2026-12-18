"""art_tiles: terreno del mundo (hierba, camino, agua, bosque, hierba alta).

Pixel art ORIGINAL de 16x16 texels por casilla, dibujado con codigo.
Las piezas de borde se generan con autotiling blob (47 mascaras) a partir de un
campo de distancias, asi cualquier forma (rios, caminos, bosques) encaja sola.
"""
import math

from pixlib import (C, Img, canon, CANON_MASKS, dist_for, h2, N, E, S, W)

T = 16
TAU = math.pi * 2

# ------------------------------------------------------------ paleta propia
G_BASE, G_LIGHT, G_DARK, G_DEEP = C("68ac4a"), C("89c860"), C("529844"), C("3d7b3b")

DIRT, DIRT_MID, DIRT_DARK, DIRT_LIGHT, DIRT_RIM = (
    C("dcb883"), C("caa36d"), C("b38859"), C("efd5a1"), C("8d6541"))

WATER, WATER_LIGHT, WATER_DEEP, FOAM = C("4e90dc"), C("8cc4f3"), C("3a72c1"), C("e8f6ff")
SAND, SAND_DARK = C("efdca2"), C("cfb278")

F_DARK, F_MID, F_LIGHT, F_DEEP = C("2d6a3e"), C("3d8749"), C("5ca65a"), C("173a2b")

TG_BASE, TG_LIGHT, TG_DARK, TG_TIP = C("3b8a3b"), C("84ca58"), C("2a6832"), C("b6e882")


# ------------------------------------------------------------------ hierba
def tuft(im, x, y):
    im.put(x - 1, y - 1, G_DARK)
    im.put(x + 1, y - 1, G_DARK)
    im.put(x, y - 1, G_LIGHT)
    im.put(x, y, G_DARK)


def flower(im, x, y, petal, center):
    im.put(x, y - 1, petal)
    im.put(x - 1, y, petal)
    im.put(x + 1, y, petal)
    im.put(x, y + 1, petal)
    im.put(x, y, center)
    im.put(x, y + 2, G_DEEP)


def grass_tile(v, flowers=None):
    im = Img(T, T, G_BASE)
    for y in range(T):
        for x in range(T):
            r = h2(x, y, 100 + v)
            if r < 0.05:
                im.put(x, y, G_LIGHT)
            elif r < 0.13:
                im.put(x, y, G_DARK)
    for i in range(2 + v % 2):
        tuft(im, 2 + int(h2(i, v, 7) * 12), 3 + int(h2(i, v, 8) * 11))
    if flowers is not None:
        petals = [(C("fbfbf2"), C("f6cf3f")), (C("f08aa8"), C("fbe27a")), (C("f6d44a"), C("e8872e"))]
        petal, center = petals[flowers % 3]
        for i in range(3):
            fx = 2 + int(h2(i, flowers, 17) * 11)
            fy = 2 + int(h2(i, flowers, 18) * 10)
            flower(im, fx, fy, petal, center)
    return im


# ------------------------------------------------------------------ camino
def path_interior(v=0):
    im = Img(T, T)
    for y in range(T):
        for x in range(T):
            r = h2(x, y, 200 + v)
            c = DIRT
            if r < 0.06:
                c = DIRT_DARK
            elif r < 0.17:
                c = DIRT_MID
            elif r > 0.94:
                c = DIRT_LIGHT
            im.put(x, y, c)
    for i in range(3):
        px = int(h2(i, v, 51) * T)
        py = int(h2(i, v, 52) * T)
        for dx, dy, c in ((0, 0, DIRT_LIGHT), (1, 0, DIRT_LIGHT), (0, 1, DIRT_DARK), (1, 1, DIRT_DARK)):
            im.put((px + dx) % T, (py + dy) % T, c)
    return im


def path_piece(mask, variant=0):
    d = dist_for(mask, corner_r=6)
    inter = path_interior(variant)
    im = Img(T, T)
    for y in range(T):
        for x in range(T):
            dd = d[y][x]
            if dd == 0:
                continue
            j = max(0.0, h2(x, y, 31 + canon(mask)) * 1.7 - 0.75)
            e = dd - j
            if e < 1.0:
                continue
            if e < 2.0:
                im.put(x, y, DIRT_RIM)
            elif e < 3.0:
                im.put(x, y, DIRT_DARK)
            else:
                im.put(x, y, inter.get(x, y))
    return im


# -------------------------------------------------------------------- agua
def water_tex(x, y, frame):
    c = WATER
    if h2(x, y, 300) < 0.07:
        c = WATER_DEEP
    for ry, off in ((2, 0), (7, 9), (12, 4)):
        xx = (x - off - frame * 4) % T
        if y == ry and xx < 4:
            c = WATER_LIGHT
        elif y == ry + 1 and 1 <= xx < 3:
            c = WATER_DEEP
    return c


def water_piece(mask, frame):
    d = dist_for(mask, corner_r=6)
    im = Img(T, T)
    for y in range(T):
        for x in range(T):
            dd = d[y][x]
            if dd == 0:
                continue
            j = max(0.0, h2(x, y, 41 + canon(mask)) * 1.6 - 0.7)
            e = dd - j
            if e < 1.0:
                continue
            if e < 2.0:
                im.put(x, y, SAND_DARK)
            elif e < 3.4:
                im.put(x, y, SAND)
            elif e < 4.4:
                im.put(x, y, FOAM if (x + y + frame * 2) % 4 < 2 else WATER_LIGHT)
            else:
                im.put(x, y, water_tex(x, y, frame))
    return im


# ------------------------------------------------------------------ bosque
def _tdisc(im, cx, cy, r, c):
    for oy in (-T, 0, T):
        for ox in (-T, 0, T):
            im.disc(cx + ox, cy + oy, r, c)


_FOREST_CACHE = []


def forest_interior():
    if _FOREST_CACHE:
        return _FOREST_CACHE[0]
    im = Img(T, T, F_DARK)
    lobes = []
    for gy in range(4):
        for gx in range(4):
            lobes.append((gy * 4 + 2 + (h2(gx, gy, 41) * 3 - 1.5), gx * 4 + 2 + (h2(gx, gy, 42) * 3 - 1.5)))
    lobes.sort()
    for cy, cx in lobes:
        _tdisc(im, cx + 0.7, cy + 1.0, 3.1, F_DEEP)
        _tdisc(im, cx, cy, 3.1, F_MID)
        _tdisc(im, cx - 0.8, cy - 0.9, 1.6, F_LIGHT)
    _FOREST_CACHE.append(im)
    return im


def forest_piece(mask):
    d = dist_for(mask, corner_r=7)
    inter = forest_interior()
    im = Img(T, T)
    for y in range(T):
        for x in range(T):
            dd = d[y][x]
            if dd == 0:
                continue
            j = (1.5 + 0.9 * math.sin(TAU * 2 * x / T + 0.8) + 0.9 * math.sin(TAU * 2 * y / T + 2.1)) * 0.8
            e = dd - max(0.0, j)
            if e < 1.0:
                continue
            if e < 2.2:
                im.put(x, y, F_DEEP)
            elif e < 3.4:
                im.put(x, y, F_DARK)
            else:
                im.put(x, y, inter.get(x, y))
    return im


# ------------------------------------------------------------- hierba alta
_SPRIG = (  # (dx, dy, color) de un brote de hierba; origen en la punta central
    (-2, 0, TG_TIP), (0, 0, TG_LIGHT), (2, 0, TG_TIP),
    (-1, 1, TG_LIGHT), (0, 1, TG_LIGHT), (1, 1, TG_LIGHT),
    (0, 2, TG_DARK),
)
_SPRIG_SPOTS = ((2, 1), (6, 5))  # dos brotes por celda de 8x8 (periodo que divide 16)


def tg_tex(x, y, frame):
    """Hierba alta: brotes en 'V' escalonados. El fotograma 1 mece la fila superior."""
    for ox, oy in _SPRIG_SPOTS:
        for dx, dy, col in _SPRIG:
            sway = 1 if (frame == 1 and dy == 0) else 0
            if (x - ox - dx - sway) % 8 == 0 and (y - oy - dy) % 8 == 0:
                return col
    return TG_DARK if h2(x, y, 400) < 0.16 else TG_BASE


def tgrass_piece(mask, frame):
    d = dist_for(mask, corner_r=4)
    im = Img(T, T)
    for y in range(T):
        for x in range(T):
            dd = d[y][x]
            if dd == 0:
                continue
            j = 2.4 * (0.5 * h2(x, 0, 60 + canon(mask) % 7) + 0.5 * h2(0, y, 61))
            e = dd - j
            if e < 1.0:
                continue
            if e < 2.0:
                im.put(x, y, TG_TIP if (x + frame) % 2 == 0 else TG_LIGHT)
            else:
                im.put(x, y, tg_tex(x, y, frame))
    return im


def tgrass_feet(frame):
    """Cubre los pies del jugador cuando camina dentro de hierba alta (16x7)."""
    im = Img(T, 7)
    for y in range(7):
        for x in range(T):
            top = 1.0 + 1.6 * h2(x, 0, 70)
            if y < top:
                continue
            im.put(x, y, tg_tex(x, y + 9, frame))
    return im


# ------------------------------------------------------------------ catalogo
def build():
    out = {}
    for v in range(4):
        out["grass_%d" % v] = grass_tile(v)
    for k in range(3):
        out["flowers_%d" % k] = grass_tile(k, flowers=k)
    for m in CANON_MASKS:
        out["path_%d" % m] = path_piece(m)
        out["forest_%d" % m] = forest_piece(m)
        for f in range(4):
            out["water_%d_%d" % (m, f)] = water_piece(m, f)
        for f in range(2):
            out["tgrass_%d_%d" % (m, f)] = tgrass_piece(m, f)
    for v in (1, 2, 3):
        out["path_255_v%d" % v] = path_piece(255, v)
    for f in range(2):
        out["tgrass_feet_%d" % f] = tgrass_feet(f)
    return out
