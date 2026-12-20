"""art_interior: suelos, paredes y muebles de los interiores (casas y laboratorio).

Pixel art ORIGINAL de 16x16 texels por casilla, dibujado con codigo.
Los muebles tienen fondo transparente (el suelo de madera se dibuja debajo).
"""
from pixlib import C, Img, h2, shade, mix

T = 16
NAVY = C("1b2233")
SHADOW = (24, 30, 40, 70)

FLOOR, FLOOR_DK, FLOOR_LT = C("c9915b"), C("a8723f"), C("dcaa72")
WALL_CAP, WALL_CAP_LT = C("4a3a52"), C("6a5876")
PAPER, PAPER_DK, PAPER_LT = C("e9d9b4"), C("cdb98c"), C("f6ebd0")
BASE, BASE_DK = C("8d5c34"), C("5e3c24")
WOOD, WOOD_DK, WOOD_LT = C("a56b3a"), C("6e4527"), C("cf9358")


def floor_wood(v=0):
    im = Img(T, T, FLOOR)
    for row in range(2):
        y0 = row * 8
        im.hline(0, y0 + 7, T, FLOOR_DK)
        im.hline(0, y0, T, FLOOR_LT)
        seam = 4 + (7 if (row + v) % 2 else 0)
        im.vline(seam, y0 + 1, 6, FLOOR_DK)
    for y in range(T):
        for x in range(T):
            if h2(x, y, 300 + v) < 0.05:
                im.put(x, y, FLOOR_DK)
            elif h2(x, y, 310 + v) > 0.96:
                im.put(x, y, FLOOR_LT)
    return im


def wall_top():
    im = Img(T, T, WALL_CAP)
    im.hline(0, 0, T, WALL_CAP_LT)
    im.hline(0, T - 1, T, shade(WALL_CAP, 0.7))
    for y in range(T):
        for x in range(T):
            if h2(x, y, 330) < 0.06:
                im.put(x, y, shade(WALL_CAP, 0.85))
    return im


def wall_face():
    im = Img(T, T, PAPER)
    im.hline(0, 0, T, PAPER_DK)
    im.hline(0, 1, T, PAPER_DK)
    for x in range(0, T, 4):
        im.vline(x, 2, 9, PAPER_LT)
    for y in range(2, 11):
        for x in range(T):
            if h2(x, y, 340) < 0.04:
                im.put(x, y, PAPER_DK)
    im.rect(0, 11, T, 5, BASE)
    im.hline(0, 11, T, C("b57e4a"))
    im.hline(0, 15, T, BASE_DK)
    return im


def exit_mat():
    im = floor_wood(0)
    im.rect(2, 3, 12, 11, C("b9473c"))
    im.rect(3, 4, 10, 9, C("d9695a"))
    for x in range(4, 12, 2):
        im.vline(x, 5, 7, C("f0a487"))
    im.hline(2, 13, 12, C("7e2f2c"))
    im.hline(2, 3, 12, C("e88f7a"))
    return im


def rug():
    im = Img(T, T, C("4e72b8"))
    for y in range(T):
        for x in range(T):
            d = abs(x - 7.5) + abs(y - 7.5)
            if int(d) % 4 == 0:
                im.put(x, y, C("e9c64e"))
            elif int(d) % 4 == 2:
                im.put(x, y, C("2f4a8c"))
    return im


def _shadow(im):
    im.ellipse(8, 14, 7, 2, SHADOW)


def bed(head):
    im = Img(T, T)
    im.rect(1, 0, 14, 16, WOOD_DK)
    im.rect(2, 0, 12, 16, C("f0e8d8"))
    if head:
        im.rect(1, 0, 14, 3, WOOD_DK)
        im.rect(3, 3, 10, 5, C("ffffff"))
        im.hline(3, 7, 10, C("d9d2c2"))
        im.rect(2, 8, 12, 8, C("d9534f"))
        im.hline(2, 8, 12, C("f08a80"))
    else:
        im.rect(2, 0, 12, 12, C("d9534f"))
        for x in range(3, 13, 3):
            im.vline(x, 1, 10, C("b23a3a"))
        im.rect(1, 12, 14, 4, WOOD_DK)
        im.hline(1, 12, 14, WOOD)
        im.rect(1, 14, 14, 2, WOOD_DK)
    im.outline(color=NAVY)
    return im


def table():
    im = Img(T, T)
    _shadow(im)
    im.rect(2, 4, 12, 5, WOOD_LT)
    im.hline(2, 4, 12, C("e8b57f"))
    im.hline(2, 8, 12, WOOD_DK)
    im.rect(3, 9, 2, 5, WOOD)
    im.rect(11, 9, 2, 5, WOOD)
    im.rect(6, 1, 4, 3, C("f6f0e0"))       # jarron
    im.rect(7, 0, 2, 2, C("e0607a"))
    im.outline(color=NAVY)
    return im


def bookshelf():
    im = Img(T, T)
    im.rect(1, 0, 14, 15, WOOD_DK)
    im.rect(2, 1, 12, 13, C("3b2616"))
    colors = [C("d9534f"), C("4e72b8"), C("e9c64e"), C("5aa469"), C("9a6bc4"), C("e8e0cc")]
    for row in range(3):
        y0 = 2 + row * 4
        x = 3
        i = row
        while x < 13:
            w = 2 if (x + row) % 3 else 1
            h = 3 if h2(x, row, 400) > 0.3 else 2
            im.rect(x, y0 + (3 - h), w, h, colors[i % len(colors)])
            x += w
            i += 1
        im.hline(2, y0 + 3, 12, WOOD)
    im.outline(color=NAVY)
    return im


def plant():
    im = Img(T, T)
    _shadow(im)
    im.rect(5, 9, 6, 5, C("c0603c"))
    im.hline(4, 9, 8, C("e08a5c"))
    im.hline(5, 13, 6, C("8a3f26"))
    for (cx, cy, r) in ((8, 4, 3.4), (5, 6, 2.6), (11, 6, 2.6), (8, 7, 2.6)):
        im.disc(cx, cy, r, C("4fa457"))
    for (x, y) in ((7, 3), (6, 5), (10, 5), (8, 6)):
        im.put(x, y, C("8fd36e"))
    im.outline(color=NAVY)
    return im


def counter():
    im = Img(T, T)
    im.rect(0, 3, T, 13, WOOD)
    im.rect(0, 3, T, 4, WOOD_LT)
    im.hline(0, 3, T, C("e8b57f"))
    im.hline(0, 6, T, WOOD_DK)
    im.hline(0, 15, T, WOOD_DK)
    im.rect(3, 9, 10, 4, WOOD_DK)
    im.rect(4, 10, 8, 2, shade(WOOD, 1.05))
    im.outline(color=NAVY)
    return im


def machine():
    im = Img(T, T)
    _shadow(im)
    im.rect(2, 1, 12, 13, C("8c93a8"))
    im.rect(2, 1, 12, 2, C("b6bdd0"))
    im.rect(4, 3, 8, 6, C("1d2a3f"))
    im.rect(5, 4, 6, 4, C("49d6b4"))
    im.hline(5, 5, 4, C("b8fff0"))
    im.hline(6, 7, 4, C("2c9c86"))
    im.rect(4, 10, 3, 2, C("d9534f"))
    im.rect(8, 10, 4, 2, C("e9c64e"))
    im.hline(2, 13, 12, C("5c6378"))
    im.outline(color=NAVY)
    return im


# ------------------------------------------------------------------ cama doble 2x2 (32x32)
def bed_double():
    im = Img(32, 32)
    im.ellipse(16, 30, 15, 2, SHADOW)
    # marco
    im.rect(1, 0, 30, 31, WOOD_DK)
    im.rect(1, 0, 30, 5, WOOD)
    im.hline(1, 0, 30, WOOD_LT)
    # colchon y sabana
    im.rect(3, 5, 26, 24, C("f0e8d8"))
    # dos almohadas
    for px in (5, 17):
        im.rect(px, 6, 10, 7, C("ffffff"))
        im.hline(px, 12, 10, C("d9d2c2"))
        im.vline(px + 9, 6, 7, C("e4ded0"))
    # manta con franja
    im.rect(3, 15, 26, 14, C("d9534f"))
    im.hline(3, 15, 26, C("f08a80"))
    im.rect(3, 18, 26, 2, C("b23a3a"))
    for x in range(4, 28, 4):
        im.vline(x, 21, 7, C("b23a3a"))
    # pie de cama
    im.rect(1, 28, 30, 3, WOOD_DK)
    im.hline(1, 28, 30, WOOD)
    im.rect(1, 25, 3, 6, WOOD)
    im.rect(28, 25, 3, 6, WOOD)
    im.outline(color=NAVY)
    return im


# ------------------------------------------------------------------ laboratorio
LAB_FLOOR, LAB_FLOOR_DK, LAB_FLOOR_LT = C("dfe6f0"), C("b9c6da"), C("f6f9ff")
LAB_WALL, LAB_WALL_DK = C("cfdaea"), C("98a8c4")
LAB_ACC = C("4e72b8")


def lab_floor(v=0):
    im = Img(T, T, LAB_FLOOR)
    im.hline(0, 0, T, LAB_FLOOR_DK)
    im.vline(0, 0, T, LAB_FLOOR_DK)
    im.hline(1, 1, T - 1, LAB_FLOOR_LT)
    im.vline(1, 1, T - 1, LAB_FLOOR_LT)
    if v:
        for x in range(3, 13, 3):
            im.put(x, 8, LAB_FLOOR_DK)
    return im


def lab_wall_top():
    im = Img(T, T, C("5e6f90"))
    im.hline(0, 0, T, C("8a9cc0"))
    im.hline(0, T - 1, T, C("3a4868"))
    return im


def lab_wall_face():
    im = Img(T, T, LAB_WALL)
    im.hline(0, 0, T, LAB_WALL_DK)
    im.vline(0, 1, 10, LAB_WALL_DK)
    im.vline(8, 1, 10, LAB_WALL_DK)
    for y in (3, 7):
        im.hline(1, y, 7, C("e4ecf8"))
        im.hline(9, y, 7, C("e4ecf8"))
    im.rect(0, 11, T, 5, LAB_ACC)
    im.hline(0, 11, T, C("7c9ee0"))
    im.hline(0, 15, T, C("2f4a8c"))
    return im


def board(v):
    im = lab_wall_face()
    im.rect(1, 1, 14, 10, C("5a4630"))
    im.rect(2, 2, 12, 8, C("f4f7fb"))
    if v == 0:
        im.hline(3, 4, 8, C("4e72b8"))
        im.hline(3, 6, 6, C("d9534f"))
        im.disc(11, 7, 1.6, C("49a06a"))
    else:
        for i in range(4):
            im.put(3 + i * 2, 8 - i, C("d9534f"))
        im.hline(3, 8, 9, C("4e72b8"))
        im.vline(3, 3, 6, C("4e72b8"))
    im.hline(2, 10, 12, C("c9a04c"))
    im.outline(color=None, factor=0.5) if False else None
    return im


def lab_bench():
    im = Img(T, T)
    im.rect(0, 5, T, 11, C("c4cde0"))
    im.rect(0, 5, T, 3, C("eef2fa"))
    im.hline(0, 5, T, C("ffffff"))
    im.hline(0, 7, T, C("8a9cc0"))
    im.rect(0, 12, T, 4, C("6f7fa0"))
    im.vline(7, 12, 4, C("4a5a7a"))
    im.vline(8, 12, 4, C("4a5a7a"))
    # matraz y probeta
    im.rect(3, 1, 4, 4, C("e8f4ff"))
    im.rect(4, 3, 2, 2, C("49d6b4"))
    im.rect(10, 0, 2, 5, C("e8f4ff"))
    im.rect(10, 2, 2, 3, C("e0607a"))
    im.outline(color=NAVY)
    return im


def lab_micro():
    im = Img(T, T)
    im.ellipse(8, 14, 7, 2, SHADOW)
    im.rect(1, 8, 14, 3, C("c4cde0"))
    im.hline(1, 8, 14, C("ffffff"))
    im.rect(3, 11, 2, 4, C("6f7fa0"))
    im.rect(11, 11, 2, 4, C("6f7fa0"))
    im.rect(5, 6, 6, 2, C("5e6a82"))
    im.rect(6, 1, 3, 6, C("333c52"))
    im.rect(6, 1, 3, 1, C("8c97ad"))
    im.rect(9, 5, 2, 2, C("8c97ad"))
    im.outline(color=NAVY)
    return im


def lab_shelf():
    im = Img(T, T)
    im.rect(1, 0, 14, 15, C("6f7fa0"))
    im.rect(2, 1, 12, 13, C("2a3350"))
    for row in range(3):
        y0 = 2 + row * 4
        for i, col in enumerate((C("49d6b4"), C("e0607a"), C("f4cf4a"), C("7c9ee0"))):
            x = 3 + i * 3
            im.rect(x, y0, 2, 3, col)
            im.put(x, y0, shade(col, 1.4))
        im.hline(2, y0 + 3, 12, C("8c97ad"))
    im.outline(color=NAVY)
    return im


def lab_tube():
    im = Img(T, T)
    im.ellipse(8, 14, 6, 2, SHADOW)
    im.rect(3, 12, 10, 3, C("5e6a82"))
    im.rect(3, 1, 10, 3, C("5e6a82"))
    im.rect(4, 4, 8, 8, C("a8f0d8"))
    im.rect(4, 4, 2, 8, C("d4fff0"))
    im.rect(10, 4, 2, 8, C("49c4a0"))
    for (x, y) in ((7, 9), (8, 7), (7, 5), (9, 10)):
        im.put(x, y, C("ffffff"))
    im.outline(color=NAVY)
    return im


def lab_machine():
    im = Img(T, T)
    im.ellipse(8, 14, 7, 2, SHADOW)
    im.rect(1, 0, 14, 14, C("5e6a82"))
    im.rect(1, 0, 14, 2, C("8c97ad"))
    im.rect(3, 3, 10, 6, C("101a2e"))
    im.rect(4, 4, 8, 4, C("2f6fd0"))
    for x in range(4, 12, 2):
        im.vline(x, 5 + (x // 2) % 3, 3 - (x // 2) % 3, C("b8e0ff"))
    im.rect(3, 10, 2, 2, C("e0503c"))
    im.rect(6, 10, 2, 2, C("49d6b4"))
    im.rect(9, 10, 4, 2, C("f4cf4a"))
    im.hline(1, 13, 14, C("3a4868"))
    im.outline(color=NAVY)
    return im


def build():
    out = {
        "floor_wood_0": floor_wood(0),
        "floor_wood_1": floor_wood(1),
        "wall_top": wall_top(),
        "wall_face": wall_face(),
        "exit_mat": exit_mat(),
        "rug": rug(),
        "bed_head": bed(True),
        "bed_foot": bed(False),
        "table": table(),
        "bookshelf": bookshelf(),
        "plant": plant(),
        "counter": counter(),
        "machine": machine(),
        "bed": bed_double(),
        "lab_floor_0": lab_floor(0),
        "lab_floor_1": lab_floor(1),
        "lab_wall_top": lab_wall_top(),
        "lab_wall_face": lab_wall_face(),
        "board_0": board(0),
        "board_1": board(1),
        "lab_bench": lab_bench(),
        "lab_micro": lab_micro(),
        "lab_shelf": lab_shelf(),
        "lab_tube": lab_tube(),
        "lab_machine": lab_machine(),
    }
    del out["bed_head"], out["bed_foot"]
    return out
