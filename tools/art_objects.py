"""art_objects: arboles, casas, arbustos, vallas, cartel, puente y mariposas.

Pixel art ORIGINAL dibujado con codigo (formas y paleta propias).
Las dimensiones estan en texels (1 casilla = 16x16 texels = 32x32 px de mundo).
"""
import math

from pixlib import C, Img, alpha, h2, mix, shade

NAVY = C("1b2233")
SHADOW = (24, 40, 36, 78)

# hojas / arboles
L_HI, L_LIGHT, L_MID, L_DARK, L_DEEP = C("b4e27a"), C("7cc457"), C("4f9d48"), C("367f3f"), C("205a36")
BARK, BARK_DARK, BARK_LIGHT = C("7c4f2d"), C("563520"), C("a2703f")
APPLE, APPLE_HI = C("d8453c"), C("f58b6e")

# casas
WALL, WALL_SHADE, WALL_DARK = C("f1e2ba"), C("d6c293"), C("a89468")
WOOD, WOOD_DARK, WOOD_LIGHT = C("8d5c34"), C("5e3c24"), C("b57e4a")
GLASS, GLASS_HI = C("8cc8ec"), C("e2f6ff")
STONE, STONE_DARK, STONE_LIGHT = C("9c9ca8"), C("6e6e7e"), C("c2c2ce")
ROOFS = {
    "red": (C("cb4a3d"), C("ea7d5a"), C("8e2d3b"), C("f29c78")),
    "blue": (C("466ab5"), C("6e96da"), C("2d4689"), C("9ab9ee")),
    "green": (C("3f9a5b"), C("66c07c"), C("27663d"), C("94dba2")),
    "ochre": (C("d6963a"), C("f0bb5c"), C("94601f"), C("f7d88f")),
}

# vallas y puente
FENCE, FENCE_DARK, FENCE_LIGHT = C("c99b63"), C("8b5f39"), C("e4be84")
PLANK, PLANK_DARK, PLANK_LIGHT = C("b98250"), C("85572f"), C("d9a470")

# --------------------------------------------------------------------------
# arbol: 32 x 40 (8 filas superiores se dibujan por encima del jugador)
LOBES = {
    0: [(16, 13, 11.2), (8.5, 19.5, 8.2), (23.5, 19.5, 8.2), (16, 21.5, 9.6)],
    1: [(15, 12.5, 10.6), (8, 18.5, 7.8), (24, 19.5, 8.6), (16, 22, 9.4)],
}


def tree(variant=0):
    im = Img(32, 40)
    im.ellipse(16, 36.4, 12.5, 3.3, SHADOW)
    # tronco
    for y in range(26, 38):
        flare = 1 if y >= 35 else 0
        x0, x1 = 13 - flare, 18 + flare
        for x in range(x0, x1 + 1):
            c = BARK
            if x <= x0 + 1:
                c = BARK_LIGHT
            elif x >= x1 - 1:
                c = BARK_DARK
            if (x + y * 3) % 7 == 0 and x0 < x < x1:
                c = BARK_DARK
            im.put(x, y, c)
    # copa: esfera iluminada desde arriba a la izquierda, con tramado entre tonos
    lobes = LOBES[variant]
    inside = set()
    for y in range(40):
        for x in range(32):
            for cx, cy, r in lobes:
                if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                    inside.add((x, y))
                    break
    bayer = ((0.0, 0.5), (0.75, 0.25))
    for (x, y) in inside:
        nx = (x + 0.5 - 16) / 15.0
        ny = (y + 0.5 - 17) / 13.0
        t = nx * 0.55 + ny * 0.85  # >0: hacia abajo-derecha (sombra)
        t += (bayer[y % 2][x % 2] - 0.4) * 0.22
        t += (h2(x, y, 90) - 0.5) * 0.18
        if t < -0.62:
            c = L_HI
        elif t < -0.22:
            c = L_LIGHT
        elif t < 0.30:
            c = L_MID
        elif t < 0.70:
            c = L_DARK
        else:
            c = L_DEEP
        if (x, y + 1) not in inside:  # borde inferior: sombra bajo la copa
            c = L_DEEP if t > 0.1 else L_DARK
        im.put(x, y, c)
    # mechones de hojas (rasgos de 2-3 px)
    for i in range(14):
        px = 5 + int(h2(i, variant, 11) * 22)
        py = 3 + int(h2(i, variant, 12) * 24)
        if (px, py) in inside and (px + 1, py) in inside and (px, py - 1) in inside:
            im.put(px, py, L_LIGHT)
            im.put(px + 1, py, L_MID)
            im.put(px, py + 1, L_DARK)
    if variant == 1:
        for i in range(6):
            px = 7 + int(h2(i, 3, 21) * 18)
            py = 8 + int(h2(i, 3, 22) * 16)
            if (px, py) in inside and (px + 1, py) in inside and (px, py + 1) in inside:
                im.put(px, py, APPLE_HI)
                im.put(px + 1, py, APPLE)
                im.put(px, py + 1, APPLE)
                im.put(px + 1, py + 1, APPLE)
    im.outline(color=None, factor=0.30)
    return im


def tree_parts(variant=0):
    full = tree(variant)
    return full.crop(0, 8, 32, 32), full.crop(0, 0, 32, 8)  # base (32x32), cima (32x8)


# --------------------------------------------------------------------------
def bush():
    im = Img(16, 16)
    im.ellipse(8, 13.6, 6.8, 2.0, SHADOW)
    for cx, cy, r in ((5.6, 9.6, 4.6), (10.4, 9.6, 4.6), (8, 7.6, 5.2)):
        im.disc(cx, cy, r, L_MID)
    for y in range(16):
        for x in range(16):
            if im.get(x, y)[3] == 0 or im.get(x, y) == SHADOW:
                continue
            t = ((x + 0.5 - 8) * 0.5 + (y + 0.5 - 9) * 0.85) / 6.0
            t += (h2(x, y, 5) - 0.5) * 0.25
            if t < -0.55:
                c = L_LIGHT
            elif t < 0.15:
                c = L_MID
            elif t < 0.6:
                c = L_DARK
            else:
                c = L_DEEP
            im.put(x, y, c)
    for px, py in ((5, 6), (9, 5), (11, 9)):
        im.put(px, py, L_HI)
    for px, py in ((7, 9), (10, 11)):
        im.put(px, py, APPLE)
    im.outline(color=None, factor=0.30)
    return im


def fence(kind):
    """kind: 'm' medio, 'l' extremo izquierdo, 'r' extremo derecho, 's' poste suelto."""
    im = Img(16, 16)
    im.hline(2, 14, 12, SHADOW)
    if kind == "s":
        post_xs = [6]
        x0, x1 = 6, 9
    elif kind == "l":
        post_xs = [2]
        x0, x1 = 2, 16
    elif kind == "r":
        post_xs = [11]
        x0, x1 = 0, 14
    else:
        post_xs = [6]
        x0, x1 = 0, 16
    if kind != "s":
        for ry in (5, 10):
            im.rect(x0, ry, x1 - x0, 2, FENCE)
            im.hline(x0, ry, x1 - x0, FENCE_LIGHT)
            im.hline(x0, ry + 2, x1 - x0, FENCE_DARK)
    for px in post_xs:
        im.rect(px, 3, 3, 11, FENCE)
        im.vline(px, 3, 11, FENCE_LIGHT)
        im.vline(px + 2, 3, 11, FENCE_DARK)
        im.hline(px, 3, 3, FENCE_LIGHT)
        im.hline(px, 13, 3, FENCE_DARK)
    im.outline(color=None, factor=0.30)
    return im


def sign():
    im = Img(16, 16)
    im.ellipse(8, 14, 5.5, 1.6, SHADOW)
    im.rect(7, 8, 2, 7, WOOD)
    im.vline(7, 8, 7, WOOD_LIGHT)
    im.vline(8, 8, 7, WOOD_DARK)
    im.rect(2, 2, 12, 8, PLANK)
    im.hline(2, 2, 12, PLANK_LIGHT)
    im.hline(2, 9, 12, PLANK_DARK)
    im.hline(4, 4, 8, WOOD_DARK)
    im.hline(4, 6, 6, WOOD_DARK)
    im.outline(color=None, factor=0.30)
    return im


# --------------------------------------------------------------------------
def house(roof_key):
    """Casa de 64x48 (4x3 casillas). La puerta queda en las columnas 26..37."""
    roof, roof_hi, roof_dk, roof_rim = ROOFS[roof_key]
    im = Img(64, 48)
    # pared
    im.rect(4, 26, 56, 22, WALL)
    for y in range(28, 44):
        for x in range(4, 60):
            if h2(x, y, 7) < 0.05:
                im.put(x, y, WALL_SHADE)
    im.rect(4, 26, 56, 3, WALL_DARK)         # sombra bajo el alero
    im.rect(4, 29, 56, 1, WALL_SHADE)
    # vigas laterales de madera
    for bx in (4, 58):
        im.rect(bx, 26, 2, 22, WOOD)
        im.vline(bx, 26, 22, WOOD_LIGHT)
        im.vline(bx + 1, 26, 22, WOOD_DARK)
    # zocalo de piedra
    im.rect(4, 44, 56, 4, STONE)
    for x in range(4, 60, 6):
        im.vline(x + (3 if (x // 6) % 2 else 0), 44, 4, STONE_DARK)
    im.hline(4, 44, 56, STONE_LIGHT)
    im.hline(4, 47, 56, STONE_DARK)
    # puerta
    im.rect(25, 31, 14, 17, WOOD_DARK)
    im.rect(26, 32, 12, 16, WOOD)
    im.vline(26, 32, 16, WOOD_LIGHT)
    im.vline(31, 32, 16, WOOD_DARK)
    im.vline(32, 32, 16, WOOD_DARK)
    im.hline(26, 32, 12, WOOD_LIGHT)
    im.rect(34, 40, 2, 2, C("f3d34f"))     # picaporte
    im.rect(23, 46, 18, 2, STONE_LIGHT)   # escalon
    im.hline(23, 47, 18, STONE_DARK)
    # ventanas con postigos y jardinera
    for wx in (9, 45):
        im.rect(wx - 3, 33, 3, 10, roof)
        im.rect(wx + 10, 33, 3, 10, roof)
        im.vline(wx - 3, 33, 10, roof_hi)
        im.vline(wx + 12, 33, 10, roof_dk)
        im.rect(wx, 32, 10, 12, WOOD_DARK)
        im.rect(wx + 1, 33, 8, 10, GLASS)
        im.rect(wx + 4, 33, 1, 10, WOOD_DARK)
        im.hline(wx + 1, 37, 8, WOOD_DARK)
        im.put(wx + 2, 34, GLASS_HI)
        im.put(wx + 2, 35, GLASS_HI)
        im.put(wx + 6, 38, GLASS_HI)
        im.rect(wx - 1, 43, 12, 3, WOOD)
        im.hline(wx - 1, 43, 12, WOOD_LIGHT)
        for i, fc in enumerate((C("f08aa8"), C("fbfbf2"), C("f6d44a"), C("f08aa8"), C("fbfbf2"))):
            im.put(wx + i * 2 + 0, 42, L_MID)
            im.put(wx + i * 2 + 0, 41, fc)
    # tejado trapezoidal con tejas
    for y in range(2, 27):
        left = 9 - 7 * (y - 2) / 24.0
        right = 55 + 7 * (y - 2) / 24.0
        band = (y - 2) // 4
        for x in range(int(math.floor(left)), int(math.ceil(right)) + 1):
            if x + 0.5 < left or x + 0.5 > right:
                continue
            c = roof
            ly = (y - 2) % 4
            off = 3 if band % 2 else 0
            if ly == 0:
                c = roof_hi
            elif ly == 3:
                c = roof_dk
            elif (x + off) % 6 == 0:
                c = roof_dk
            if y <= 3:
                c = roof_rim if y == 2 else roof_hi
            im.put(x, y, c)
    # alero
    for x in range(1, 63):
        if im.get(x, 26)[3] > 0 or True:
            pass
    im.rect(2, 25, 60, 2, roof_dk)
    im.hline(2, 25, 60, roof)
    # chimenea
    im.rect(44, 3, 7, 11, C("b0654f"))
    im.rect(44, 3, 7, 2, STONE_LIGHT)
    for yy in (7, 10):
        im.hline(44, yy, 7, C("8d4a3c"))
    im.vline(50, 5, 9, C("8d4a3c"))
    im.outline(color=NAVY)
    return im



# --------------------------------------------------------------------------
def lab_building():
    """Laboratorio de piedra de 96x64 (6x4 casillas): cupula central con antena, alas con tejado
    de pizarra, puerta doble de metal con arco y ventanas altas. La puerta ocupa las columnas 36..59."""
    im = Img(96, 64)
    ST, ST_D, ST_L = C("b9b9c6"), C("8a8a9c"), C("dcdce8")
    SLATE, SLATE_D, SLATE_L = C("4a5f8a"), C("34466a"), C("6f86b4")
    METAL, METAL_D, METAL_L = C("8c97ad"), C("5e6a82"), C("c4cde0")
    DOME, DOME_D, DOME_L = C("5d8fd0"), C("3a64a6"), C("9cc4f0")
    # alas laterales (pared de piedra con juntas)
    for x0, x1 in ((4, 34), (62, 92)):
        im.rect(x0, 30, x1 - x0, 34, ST)
        for y in range(32, 62, 6):
            im.hline(x0, y, x1 - x0, ST_D)
            for x in range(x0 + (3 if (y // 6) % 2 else 0), x1, 8):
                im.vline(x, y + 1, 5, ST_D)
        im.rect(x0, 30, x1 - x0, 2, ST_L)
        im.rect(x0, 58, x1 - x0, 6, ST_D)
        im.hline(x0, 58, x1 - x0, ST)
        # tejado de pizarra
        for y in range(18, 30):
            inset = (30 - y) // 3
            for x in range(x0 - 1 + inset, x1 + 1 - inset):
                c = SLATE
                if (y - 18) % 4 == 0:
                    c = SLATE_L
                elif (y - 18) % 4 == 3:
                    c = SLATE_D
                elif (x + (2 if ((y - 18) // 4) % 2 else 0)) % 6 == 0:
                    c = SLATE_D
                im.put(x, y, c)
        # ventana alta
        wx = x0 + 9
        im.rect(wx - 1, 36, 14, 20, METAL_D)
        im.rect(wx, 37, 12, 18, GLASS)
        im.vline(wx + 6, 37, 18, METAL_D)
        im.hline(wx, 45, 12, METAL_D)
        for k in range(0, 5):
            im.put(wx + 1 + k, 38 + k, GLASS_HI)
        im.rect(wx - 2, 55, 16, 2, STONE_LIGHT)
    # torre central
    im.rect(30, 22, 36, 42, ST)
    for y in range(24, 62, 6):
        im.hline(30, y, 36, ST_D)
        for x in range(30 + (3 if (y // 6) % 2 else 0), 66, 8):
            im.vline(x, y + 1, 5, ST_D)
    im.rect(30, 22, 36, 2, ST_L)
    im.rect(30, 58, 36, 6, ST_D)
    im.hline(30, 58, 36, ST)
    im.vline(30, 22, 42, ST_L)
    im.vline(65, 22, 42, ST_D)
    # cornisa metalica
    im.rect(28, 20, 40, 3, METAL)
    im.hline(28, 20, 40, METAL_L)
    im.hline(28, 22, 40, METAL_D)
    # cupula (semicirculo de radio 18 apoyado en la cornisa)
    for y in range(2, 20):
        dy = 20 - y - 0.5
        half = int((18.0 * 18.0 - dy * dy) ** 0.5)
        for x in range(48 - half, 48 + half):
            c = DOME
            if x < 48 - half * 0.35:
                c = DOME_L
            elif x > 48 + half * 0.45:
                c = DOME_D
            im.put(x, y, c)
    for y in (7, 14):
        for x in range(30, 66):
            if im.opaque(x, y):
                im.put(x, y, DOME_D)
    # rendija luminosa de la cupula
    im.rect(43, 9, 10, 3, C("ffe9a0"))
    im.hline(43, 9, 10, C("fff8d0"))
    # antena
    im.vline(47, 0, 4, METAL_D)
    im.vline(48, 0, 4, METAL_L)
    im.put(47, 0, C("e0503c"))
    im.put(48, 0, C("e0503c"))
    # placa con matraz sobre la puerta
    im.rect(40, 26, 16, 9, METAL_D)
    im.rect(41, 27, 14, 7, C("233a5e"))
    im.rect(46, 28, 4, 2, C("e8f4ff"))
    im.rect(45, 30, 6, 3, C("49d6b4"))
    im.hline(45, 30, 6, C("b8fff0"))
    # puerta doble con arco
    im.rect(35, 38, 26, 26, METAL_D)
    im.rect(36, 39, 24, 25, METAL)
    for y in range(39, 64):
        im.put(36, y, METAL_L)
        im.put(59, y, METAL_D)
    im.vline(47, 39, 25, METAL_D)
    im.vline(48, 39, 25, METAL_D)
    for dx in (38, 50):
        im.rect(dx, 42, 8, 8, GLASS)
        im.rect(dx, 42, 8, 1, METAL_D)
        im.put(dx + 1, 43, GLASS_HI)
        im.put(dx + 2, 44, GLASS_HI)
        im.rect(dx, 53, 8, 8, METAL_D)
        im.rect(dx + 1, 54, 6, 6, METAL)
    im.rect(45, 50, 2, 3, C("f3d34f"))
    im.rect(49, 50, 2, 3, C("f3d34f"))
    # escalon
    im.rect(33, 61, 30, 3, STONE_LIGHT)
    im.hline(33, 63, 30, STONE_DARK)
    im.outline(color=NAVY)
    return im


# --------------------------------------------------------------------------
def bridge(rail_n, rail_s, end_w, end_e):
    """Pieza de puente de 16x16 (tablones a lo ancho; barandas arriba/abajo)."""
    im = Img(16, 16)
    for y in range(16):
        for x in range(16):
            c = PLANK
            if x % 4 == 3:
                c = PLANK_DARK
            elif x % 4 == 0:
                c = PLANK_LIGHT
            elif h2(x, y, 33) < 0.07:
                c = PLANK_DARK
            im.put(x, y, c)
    if rail_n:
        im.rect(0, 0, 16, 4, WOOD)
        im.hline(0, 0, 16, WOOD_LIGHT)
        im.hline(0, 3, 16, WOOD_DARK)
        im.hline(0, 4, 16, SHADOW)
        for px in (2, 9):
            im.rect(px, 0, 2, 5, WOOD_LIGHT)
            im.vline(px + 1, 0, 5, WOOD_DARK)
    if rail_s:
        im.rect(0, 11, 16, 5, WOOD)
        im.hline(0, 11, 16, WOOD_LIGHT)
        im.hline(0, 15, 16, WOOD_DARK)
        for px in (2, 9):
            im.rect(px, 10, 2, 6, WOOD_LIGHT)
            im.vline(px + 1, 10, 6, WOOD_DARK)
    if end_w:
        im.rect(0, 0, 2, 16, WOOD_DARK)
        im.vline(2, 0, 16, SHADOW)
    if end_e:
        im.rect(14, 0, 2, 16, WOOD_DARK)
        im.vline(13, 0, 16, SHADOW)
    return im


def butterfly(frame):
    im = Img(7, 5)
    wing, wing_hi, body = C("f6c445"), C("fff1a8"), NAVY
    if frame == 0:     # alas abiertas
        for x, y in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (4, 1), (5, 1), (6, 1), (5, 0), (6, 0),
                     (1, 2), (2, 2), (4, 2), (5, 2), (2, 3), (4, 3)):
            im.put(x, y, wing)
        im.put(1, 1, wing_hi)
        im.put(5, 1, wing_hi)
    else:              # alas cerradas
        for x, y in ((2, 0), (4, 0), (2, 1), (4, 1), (2, 2), (4, 2), (3, 3)):
            im.put(x, y, wing)
        im.put(2, 1, wing_hi)
        im.put(4, 1, wing_hi)
    for y in range(1, 4):
        im.put(3, y, body)
    return im


# ------------------------------------------------------------------ catalogo
def build():
    out = {}
    for v in (0, 1):
        base, top = tree_parts(v)
        out["tree_base_%d" % v] = base
        out["tree_top_%d" % v] = top
    out["bush"] = bush()
    for k in ("m", "l", "r", "s"):
        out["fence_%s" % k] = fence(k)
    out["sign"] = sign()
    out["house_red"] = house("red")
    out["house_blue"] = house("blue")
    out["house_green"] = house("green")
    out["house_ochre"] = house("ochre")
    out["lab_building"] = lab_building()
    for n in (0, 1):
        for s in (0, 1):
            for w in (0, 1):
                for e in (0, 1):
                    out["bridge_%d%d%d%d" % (n, s, w, e)] = bridge(n, s, w, e)
    for f in (0, 1):
        out["butterfly_%d" % f] = butterfly(f)
    return out
