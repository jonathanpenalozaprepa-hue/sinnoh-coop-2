"""art_buildings: casas variadas, edificios con diseno propio, adornos del exterior e interiores tematicos.

Pixel art ORIGINAL dibujado con codigo.
"""
import math

import art_objects as O
from pixlib import C, Img, h2, shade, mix

NAVY = O.NAVY
GLASS, GLASS_HI = O.GLASS, O.GLASS_HI
WOOD, WOOD_DARK, WOOD_LIGHT = O.WOOD, O.WOOD_DARK, O.WOOD_LIGHT
STONE, STONE_DARK, STONE_LIGHT = O.STONE, O.STONE_DARK, O.STONE_LIGHT
WHITE, CREAM = C("f6f8fc"), C("f1e2ba")
YELLOW = C("f6d44a")


def door(im, cx, base, color=WOOD, w=12, h=16):
    x = cx - w // 2
    im.rect(x - 1, base - h - 1, w + 2, h + 1, shade(color, 0.6))
    im.rect(x, base - h, w, h, color)
    im.vline(x, base - h, h, shade(color, 1.3))
    im.put(x + w - 3, base - h // 2, YELLOW)
    im.rect(x - 2, base - 2, w + 4, 2, STONE_LIGHT)


def win(im, x, y, w=10, h=10, frame=WOOD_DARK):
    O._window(im, x, y, w, h, frame)


def gable(im, x0, x1, y_top, y_base, color):
    cx = (x0 + x1) / 2.0
    for y in range(y_top, y_base):
        half = (x1 - x0) / 2.0 * (y - y_top + 1) / float(y_base - y_top)
        for x in range(int(cx - half), int(cx + half + 0.5)):
            c = color
            if (y - y_top) % 4 == 3:
                c = shade(color, 0.75)
            if x < cx - half + 2 or x > cx + half - 3:
                c = shade(color, 1.3)
            im.put(x, y, c)


# ---------------------------------------------------------------- casas 64x48 (puerta centrada en 32)
def house_gable(k):
    """A dos aguas, con el frente triangular y una buhardilla redonda."""
    roof = O.ROOFS[k][0]
    im = Img(64, 48)
    im.rect(8, 24, 48, 24, CREAM)
    gable(im, 2, 62, 1, 28, roof)
    im.disc(32, 17, 5, WOOD_DARK)
    im.disc(32, 17, 3.6, GLASS)
    door(im, 32, 48)
    for wx in (12, 42):
        win(im, wx, 31)
    im.outline(color=NAVY)
    return im


def house_cottage(k):
    """Cabana baja de tejado redondeado y ventanas redondas."""
    roof = O.ROOFS[k][0]
    im = Img(64, 48)
    im.rect(7, 26, 50, 22, C("d9c3a0"))
    for y in range(27, 47, 5):
        for x in range(8 + (y % 10), 55, 9):
            im.rect(x, y, 4, 2, C("b89c78"))
    for y in range(5, 29):
        half = 31 * math.sqrt(max(0.0, 1 - ((28 - y) / 24.0) ** 2))
        for x in range(int(32 - half), int(32 + half)):
            c = shade(roof, 0.8) if h2(x, y // 2, 41) < 0.25 else roof
            if y >= 26:
                c = shade(roof, 0.65)
            im.put(x, y, c)
    door(im, 32, 48, C("6e8f4a"))
    for cx in (16, 48):
        im.disc(cx, 37, 6, WOOD_DARK)
        im.disc(cx, 37, 4.5, GLASS)
        im.hline(cx - 4, 37, 8, WOOD_DARK)
        im.vline(cx, 33, 8, WOOD_DARK)
    im.outline(color=NAVY)
    return im


def house_modern(k):
    """Azotea plana con barandal y ventanal."""
    roof = O.ROOFS[k][0]
    im = Img(64, 48)
    im.rect(4, 12, 56, 36, WHITE)
    im.rect(2, 10, 60, 5, roof)
    for x in range(5, 61, 5):
        im.vline(x, 4, 6, STONE_DARK)
    im.hline(4, 4, 56, STONE)
    im.rect(4, 27, 56, 3, shade(roof, 0.8))
    win(im, 9, 17, 24, 9, STONE_DARK)
    win(im, 41, 17, 14, 9, STONE_DARK)
    win(im, 8, 33, 14, 11, STONE_DARK)
    win(im, 43, 33, 14, 11, STONE_DARK)
    door(im, 32, 48, roof)
    im.outline(color=NAVY)
    return im


def house_tall(k):
    """Dos pisos de ladrillo con balcon."""
    roof = O.ROOFS[k][0]
    im = Img(64, 48)
    im.rect(10, 9, 44, 39, C("c4765a"))
    for y in range(11, 47, 4):
        im.hline(10, y, 44, C("a05a46"))
        for x in range(12 + (y % 8), 54, 8):
            im.vline(x, y, 4, C("a05a46"))
    gable(im, 5, 59, 1, 11, roof)
    for wx in (15, 39):
        win(im, wx, 14, 10, 10, WHITE)
    im.rect(8, 26, 48, 2, STONE_LIGHT)
    for x in range(9, 56, 4):
        im.vline(x, 21, 5, STONE_DARK)
    im.hline(8, 21, 48, STONE_DARK)
    for wx in (13, 43):
        win(im, wx, 33, 8, 10, WHITE)
    door(im, 32, 48)
    im.outline(color=NAVY)
    return im


def house_porch(k):
    """Toldo a rayas, ancho porche y macetas."""
    roof = O.ROOFS[k][0]
    im = Img(64, 48)
    im.rect(3, 16, 58, 32, C("cfe0d4"))
    im.rect(1, 6, 62, 12, roof)
    for x in range(4, 62, 6):
        im.vline(x, 7, 10, shade(roof, 0.8))
    im.hline(1, 6, 62, shade(roof, 1.35))
    for x in range(6, 58):
        col = WHITE if (x // 5) % 2 else roof
        im.vline(x, 26, 5 + (1 if x % 5 in (1, 2, 3) else 0), col)
    for x in (7, 55):
        im.rect(x, 31, 2, 17, WOOD)
    door(im, 32, 48, C("9a6a4a"))
    for wx in (11, 43):
        win(im, wx, 33, 10, 9)
        im.rect(wx + 2, 44, 6, 4, C("b0654f"))
        im.disc(wx + 5, 43, 2.5, O.L_MID)
    im.outline(color=NAVY)
    return im


def house_cabin(k):
    """Cabana de troncos con chimenea de piedra."""
    roof = O.ROOFS[k][0]
    im = Img(64, 48)
    im.rect(8, 22, 46, 26, WOOD)
    for y in range(24, 48, 5):
        im.hline(8, y, 46, WOOD_DARK)
        im.hline(8, y + 1, 46, WOOD_LIGHT)
        im.disc(8, y + 3, 2, C("d9a470"))
        im.disc(53, y + 3, 2, C("d9a470"))
    im.rect(50, 8, 10, 40, STONE)
    for y in range(10, 47, 4):
        im.hline(50, y, 10, STONE_DARK)
    gable(im, 1, 57, 4, 26, roof)
    door(im, 32, 48, C("7a4a2a"))
    for wx in (13, 41):
        win(im, wx, 32)
    im.outline(color=NAVY)
    return im


HOUSES = {"gable": house_gable, "cottage": house_cottage, "modern": house_modern, "tall": house_tall,
          "porch": house_porch, "cabin": house_cabin}


# ---------------------------------------------------------------- edificios especiales
def school():
    """96x80: ladrillo, torre con reloj, campana y bandera. Puerta en 32..63."""
    im = Img(96, 80)
    brick, mortar, roof = C("b8503f"), C("93392f"), C("4c5874")
    im.rect(3, 36, 90, 44, brick)
    for y in range(40, 76, 4):
        im.hline(3, y, 90, mortar)
    im.rect(1, 30, 94, 8, roof)
    im.rect(34, 14, 28, 24, CREAM)
    gable(im, 30, 66, 3, 15, roof)
    im.disc(48, 25, 8, NAVY)
    im.disc(48, 25, 6.5, WHITE)
    im.vline(48, 20, 6, NAVY)
    im.hline(48, 25, 4, NAVY)
    im.vline(80, 6, 24, STONE_DARK)
    im.rect(81, 7, 11, 7, C("e0503c"))
    for x in (7, 19, 67, 79):
        win(im, x, 42, 10, 12, WHITE)
        win(im, x, 60, 10, 12, WHITE)
    im.rect(33, 42, 30, 6, WHITE)
    for x in range(36, 60, 4):
        im.rect(x, 44, 2, 2, NAVY)
    door(im, 41, 80, C("6e4527"), 12, 24)
    door(im, 55, 80, C("6e4527"), 12, 24)
    im.rect(3, 76, 26, 4, STONE)
    im.rect(67, 76, 26, 4, STONE)
    im.outline(color=NAVY)
    return im


def rock_gym():
    """96x64: fortaleza de roca tallada. Puerta en 32..63."""
    im = Img(96, 64)
    rock, dk, lt = C("a08a72"), C("6e5c4c"), C("c4b096")
    for x in range(2, 94):
        top = 14 + int(8 * h2(x // 9, 0, 77)) - (8 if 30 < x < 66 else 0)
        im.vline(x, top, 64 - top, rock)
        im.vline(x, top, 2, lt)
    for y in range(20, 64, 7):
        im.hline(2, y, 92, dk)
        for x in range(4 + (y % 14), 92, 13):
            im.vline(x, y, 7, dk)
    for y in range(9, 27):
        half = 9 - abs(y - 18)
        im.rect(48 - half, y, 2 * half + 1, 1, C("d98a3a"))
        if half > 3:
            im.rect(48 - half + 3, y, 2 * (half - 3) + 1, 1, C("f4bc62"))
    im.rect(32, 32, 32, 32, dk)
    im.disc(48, 42, 13, NAVY)
    im.rect(35, 42, 26, 22, NAVY)
    im.rect(38, 46, 20, 18, C("4a3c34"))
    im.vline(48, 46, 18, NAVY)
    for x in (10, 74):
        im.rect(x, 40, 12, 12, dk)
        im.rect(x + 2, 42, 8, 8, C("f4bc62"))
    for x in (28, 66):
        im.rect(x, 30, 3, 34, lt)
    im.outline(color=NAVY)
    return im


def poketch_building():
    """64x72: torre de la compania de relojes, con un reloj digital gigante."""
    im = Img(64, 72)
    body, dk = C("e2e8f2"), C("8a96b4")
    band = C("2f4a86")
    im.rect(4, 36, 56, 36, body)
    im.rect(2, 32, 60, 6, band)
    im.rect(22, 0, 20, 10, dk)
    im.rect(14, 8, 36, 30, band)
    im.rect(17, 11, 30, 24, C("9fd8a8"))
    seg = C("23452f")
    for x0 in (20, 28, 35, 41):
        im.rect(x0, 17, 4, 2, seg)
        im.rect(x0, 22, 4, 2, seg)
        im.rect(x0, 27, 4, 2, seg)
        im.vline(x0 + 3, 17, 12, seg)
    im.rect(48, 18, 4, 8, STONE_DARK)
    for x in (7, 15, 45, 53):
        for y in (42, 54):
            win(im, x - 1, y, 7, 9, dk)
    im.rect(22, 46, 20, 4, band)
    door(im, 32, 72, C("5a8fd0"), 14, 20)
    im.outline(color=NAVY)
    return im


def tv_station():
    """64x80: antena de emision, pantalla gigante y parabolica."""
    im = Img(64, 80)
    wall, dk, red = C("5a6a8c"), C("3a4664"), C("e0503c")
    for y in range(2, 32):
        half = 1 + (y - 2) // 5
        im.put(46 - half, y, STONE_LIGHT)
        im.put(46 + half, y, STONE_LIGHT)
        if y % 5 == 0:
            im.hline(46 - half, y, 2 * half + 1, red)
    im.disc(46, 3, 2.5, red)
    for r in (6, 9):
        for a in range(-40, 41, 8):
            dx, dy = math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r
            im.put(int(46 + dx), int(3 + dy), YELLOW)
            im.put(int(46 - dx), int(3 + dy), YELLOW)
    im.disc(13, 24, 9, STONE_LIGHT)
    im.disc(14, 23, 6, WHITE)
    im.vline(13, 24, 9, STONE_DARK)
    im.rect(3, 32, 58, 48, wall)
    im.rect(1, 30, 62, 5, dk)
    im.rect(10, 38, 44, 20, NAVY)
    for x in range(12, 52):
        col = [C("f08aa8"), YELLOW, C("66c07c"), C("6e96da")][(x - 12) // 10]
        im.vline(x, 40, 16, col)
    for y in range(42, 55):
        im.hline(27, y, max(1, 12 - abs(y - 48) * 2), WHITE)
    door(im, 32, 80, C("aab4c8"), 14, 19)
    for x in (6, 48):
        win(im, x, 64, 10, 11, dk)
    im.outline(color=NAVY)
    return im


# ---------------------------------------------------------------- adornos del suelo (transparentes)
def decor(v):
    im = Img(16, 16)
    pts = [(3, 4), (10, 9), (6, 12)]
    if v == 0:          # piedritas
        for (x, y) in pts[:2]:
            im.ellipse(x + 1, y + 1, 2.4, 1.6, STONE)
            im.put(x, y, STONE_LIGHT)
    elif v == 1:        # matas
        for (x, y) in pts:
            for dx, hgt in ((0, 3), (1, 5), (2, 3)):
                im.vline(x + dx, y + 3 - hgt, hgt, O.L_DARK if dx != 1 else O.L_LIGHT)
    elif v in (2, 3):   # florecillas blancas o lilas
        col = WHITE if v == 2 else C("c9a0e8")
        for (x, y) in pts:
            for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
                im.put(x + dx + 1, y + dy, col)
            im.put(x + 1, y, YELLOW)
    elif v == 4:        # setas
        for (x, y) in pts[:2]:
            im.rect(x + 1, y + 1, 2, 3, CREAM)
            im.ellipse(x + 2, y + 1, 3, 1.8, C("d8453c"))
            im.put(x + 1, y, WHITE)
    else:               # treboles
        for (x, y) in pts:
            for dx, dy in ((0, 0), (2, 0), (1, -2)):
                im.disc(x + dx + 0.5, y + dy + 0.5, 1.2, O.L_LIGHT)
    return im


def pine():
    im = Img(32, 40)
    im.ellipse(16, 36.4, 11, 3, O.SHADOW)
    im.rect(14, 30, 4, 8, O.BARK_DARK)
    for y0, half in ((1, 8), (9, 11), (18, 13)):
        for y in range(y0, y0 + 14):
            w = int(1 + half * (y - y0) / 13.0)
            for x in range(16 - w, 16 + w):
                im.put(x, y, C("2f7a52") if x < 16 else C("225c44"))
            im.put(16 - w, y, C("56a870"))
    im.outline(color=NAVY)
    return im


def blossom():
    im = O.tree(0)
    for y in range(3, 28):
        for x in range(3, 29):
            if im.get(x, y)[3] > 200 and im.get(x, y) != NAVY and h2(x, y, 91) < 0.11:
                im.put(x, y, C("f6a8c4"))
                if im.get(x + 1, y)[3] > 200:
                    im.put(x + 1, y, C("fcd4e2"))
    return im


# ---------------------------------------------------------------- interiores tematicos
def floor(a, b, kind, v):
    im = Img(16, 16, C(a))
    a, b = C(a), C(b)
    if kind == "check":
        im.rect(0, 0, 8, 8, b)
        im.rect(8, 8, 8, 8, b)
    elif kind == "grid":
        im.hline(0, 15, 16, b)
        im.vline(15, 0, 16, b)
    elif kind == "plank":
        for y in (3, 7, 11, 15):
            im.hline(0, y, 16, b)
        im.vline(5 + 6 * v, 0, 16, b)
    else:               # "speck": tierra, roca o hierba
        for y in range(16):
            for x in range(16):
                if h2(x, y, 500 + v) < 0.14:
                    im.put(x, y, b)
                elif h2(x, y, 520 + v) > 0.95:
                    im.put(x, y, shade(a, 1.2))
    return im


def wall(base, trim, motif, face):
    base, trim = C(base), C(trim)
    im = Img(16, 16, shade(base, 0.55))
    if not face:
        im.hline(0, 0, 16, shade(base, 0.8))
        return im
    im = Img(16, 16, base)
    im.rect(0, 0, 16, 2, shade(base, 0.6))
    im.rect(0, 13, 16, 3, trim)
    if motif == "brick":
        for y in (4, 8, 12):
            im.hline(0, y, 16, shade(base, 0.75))
            im.vline(4 if y == 8 else 11, y - 4, 4, shade(base, 0.75))
    elif motif == "stripe":
        im.vline(3, 2, 11, shade(base, 1.15))
        im.vline(11, 2, 11, shade(base, 1.15))
    elif motif == "leaf":
        for x, y in ((3, 6), (11, 9)):
            im.disc(x, y, 2, trim)
            im.put(x, y - 1, shade(trim, 1.4))
    else:               # "band"
        im.rect(0, 6, 16, 2, trim)
    return im


# tema: suelo (color, detalle, tipo) y pared (color, zocalo, motivo)
THEMES = {
    "gymrock": (("a89078", "7c6854", "speck"), ("8c7866", "5a4a3c", "brick")),
    "gymgrass": (("6fae58", "4e8c46", "speck"), ("7a9c5c", "3f6a3a", "leaf")),
    "school": (("d8b27a", "b58c58", "plank"), ("e8e0c0", "5c8a5e", "band")),
    "tv": (("4a5070", "3a3f5c", "grid"), ("6a3f5c", "e0a83c", "stripe")),
    "watch": (("dfe6f0", "b4c0d6", "grid"), ("7f9ccc", "2f4a86", "band")),
    "center": (("f7efec", "efc9cc", "check"), ("fbd9d6", "d85a64", "band")),
    "mart": (("e4eef8", "c4d8ee", "check"), ("cfe0f6", "3f6fc0", "stripe")),
    "flower": (("e8d6b4", "c9b088", "plank"), ("d6ecd0", "d97a9c", "leaf")),
    "galaxy": (("565a72", "3e4258", "grid"), ("7c80a0", "f0c030", "band")),
    "power": (("aab2bc", "888f9c", "grid"), ("c8d0d8", "e0a02c", "brick")),
}


def furniture():
    out = {}
    desk = Img(16, 16)
    desk.rect(2, 5, 12, 6, C("cf9358"))
    desk.rect(2, 10, 12, 2, C("8d5c34"))
    for x in (3, 12):
        desk.vline(x, 12, 3, NAVY)
    desk.rect(5, 6, 5, 3, WHITE)
    desk.outline(color=NAVY)
    out["school_desk"] = desk
    cam = Img(16, 16)
    cam.vline(7, 9, 5, NAVY)
    cam.hline(4, 14, 8, NAVY)
    cam.rect(3, 3, 9, 6, C("42485c"))
    cam.disc(13, 6, 2.5, GLASS)
    cam.put(4, 4, C("e0503c"))
    cam.outline(color=NAVY)
    out["tv_camera"] = cam
    stand = Img(16, 16)
    stand.rect(2, 9, 12, 6, STONE_LIGHT)
    stand.disc(8, 6, 5, C("2f4a86"))
    stand.disc(8, 6, 3.4, C("9fd8a8"))
    stand.vline(8, 4, 3, NAVY)
    stand.hline(8, 6, 3, NAVY)
    stand.outline(color=NAVY)
    out["watch_stand"] = stand
    boulder = Img(16, 16)
    boulder.ellipse(8, 9, 6.8, 5.6, C("8c7866"))
    boulder.ellipse(6, 7, 3, 2, C("c4b096"))
    boulder.put(10, 11, C("5a4a3c"))
    boulder.outline(color=NAVY)
    out["gym_boulder"] = boulder
    bed = Img(16, 16)
    bed.rect(1, 7, 14, 8, C("8d5c34"))
    bed.ellipse(8, 7, 7, 4, O.L_MID)
    for x, y, c in ((4, 6, "f08aa8"), (9, 4, "f6d44a"), (12, 7, "fbfbf2")):
        bed.disc(x, y, 1.6, C(c))
    bed.outline(color=NAVY)
    out["gym_flowerbed"] = bed
    return out


def build():
    out = {}
    for style, fn in HOUSES.items():
        for color in O.ROOFS:
            out["house_%s_%s" % (style, color)] = fn(color)
    for name, fn, footprint in (("school", school, 64), ("rock_gym", rock_gym, 64),
                                ("poketch_building", poketch_building, 48), ("tv_station", tv_station, 48)):
        im = fn()
        extra = im.h - footprint
        out[name] = im.crop(0, extra, im.w, footprint)
        if extra:
            out[name + "_top"] = im.crop(0, 0, im.w, extra)
    for v in range(6):
        out["decor_%d" % v] = decor(v)
    for i, fn in ((2, pine), (3, blossom)):
        im = fn()
        out["tree_base_%d" % i] = im.crop(0, 8, 32, 32)
        out["tree_top_%d" % i] = im.crop(0, 0, 32, 8)
    for theme, (fl, wl) in THEMES.items():
        for v in (0, 1):
            out["%s_floor_%d" % (theme, v)] = floor(*fl, v)
        out["%s_wall_top" % theme] = wall(*wl, False)
        out["%s_wall_face" % theme] = wall(*wl, True)
    out.update(furniture())
    return out
