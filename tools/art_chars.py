"""art_chars: sprites de los dos entrenadores (16x24 texels por fotograma).

Personajes ORIGINALES. Se componen con formas simples y un pase de sombreado
(luz arriba-izquierda) y se les pone contorno automatico.

Hoja de cada personaje: 3 columnas x 4 filas = 48 x 96 texels.
  columnas: 0 = quieto, 1 = paso A, 2 = paso B
  filas:    0 = abajo, 1 = izquierda, 2 = derecha (espejo), 3 = arriba
"""
from pixlib import C, Img, shade

NAVY = C("1b2233")
NOSHADE = {"eye", "buckle", "skin_sh"}


class Sprite:
    def __init__(self):
        self.mat = {}

    def px(self, x, y, m):
        if 0 <= x < 16 and 0 <= y < 24:
            self.mat[(x, y)] = m

    def rect(self, x0, y0, w, h, m):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.px(x, y, m)

    def ell(self, cx, cy, rx, ry, m, ymax=None):
        for y in range(24):
            for x in range(16):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                    if ymax is None or y + 0.5 <= ymax:
                        self.px(x, y, m)

    def recolor(self, x0, y0, w, h, src, dst):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                if self.mat.get((x, y)) in src:
                    self.mat[(x, y)] = dst


def leg_cols(x0, shift, n, y0, bottom, mat_pants, mat_boots, sp, toe=0):
    """Pierna como paralelogramo de n filas; shift = desplazamiento horizontal total."""
    rows = bottom - y0 + 1
    for i in range(rows):
        y = y0 + i
        off = int(round(shift * i / max(1, rows - 1)))
        m = mat_boots if y >= bottom - 1 else mat_pants
        sp.rect(x0 + off, y, 4, 1, m)
        if toe and y == bottom:
            sp.px(x0 + off - 1, y, m)


def build_sprite(d, frame):
    """d: 'down' | 'left' | 'up'. frame: 0 quieto, 1 paso A, 2 paso B."""
    sp = Sprite()
    by = 1 if frame else 0                       # al caminar, cabeza y torso bajan 1 px
    ly0 = 18 + by
    step_fwd = {1: 0, 2: 1}.get(frame, -1)       # pierna adelantada (0 = izq/cercana)

    # ---------------------------------------------------------- piernas
    if d in ("down", "up"):
        for side, x0 in ((0, 4), (1, 8)):
            fwd = (side == step_fwd)
            bottom = 22 if (frame == 0 or fwd) else 21
            leg_cols(x0, 0, 4, ly0, bottom, "pants", "boots", sp)
    else:
        near_shift = {0: 0, 1: -3, 2: 3}[frame]
        far_shift = -near_shift
        far_bottom = 21 if frame in (1, 2) and far_shift > 0 else 22
        near_bottom = 21 if frame in (1, 2) and near_shift > 0 else 22
        leg_cols(7, far_shift, 4, ly0, far_bottom, "pants2", "boots2", sp, toe=1)
        leg_cols(6, near_shift, 4, ly0, near_bottom, "pants", "boots", sp, toe=1)

    ty = 12 + by
    ay = 13 + by
    # ----------------------------------------------------------- torso
    if d == "down":
        sp.rect(4, ty, 8, 6, "jacket")
        sp.rect(7, ty + 1, 2, 4, "shirt")
        sp.rect(4, ty, 8, 1, "accent")
        sp.rect(4, ty + 5, 8, 1, "belt")
        sp.rect(7, ty + 5, 2, 1, "buckle")
        swing = {0: 0, 1: 1, 2: -1}[frame]
        for side, x0 in ((0, 2), (1, 12)):
            dy = swing if side == 0 else -swing
            sp.rect(x0, ay + dy, 2, 4, "sleeve")
            sp.rect(x0, ay + dy + 4, 2, 1, "skin")
    elif d == "up":
        sp.rect(4, ty, 8, 6, "jacket")
        sp.rect(5, ty + 1, 6, 5, "pack")
        sp.rect(5, ty + 1, 6, 1, "pack_hi")
        sp.rect(4, ty, 8, 1, "accent")
        sp.rect(4, ty + 5, 8, 1, "belt")
        swing = {0: 0, 1: 1, 2: -1}[frame]
        for side, x0 in ((0, 2), (1, 12)):
            dy = swing if side == 0 else -swing
            sp.rect(x0, ay + dy, 2, 4, "sleeve")
            sp.rect(x0, ay + dy + 4, 2, 1, "skin")
    else:  # left
        sp.rect(10, ty + 1, 4, 5, "pack")
        sp.rect(10, ty + 1, 4, 1, "pack_hi")
        sp.rect(5, ty, 6, 6, "jacket")
        sp.rect(5, ty, 6, 1, "accent")
        sp.rect(5, ty + 5, 6, 1, "belt")
        adx = {0: 0, 1: 1, 2: -1}[frame]
        sp.rect(6 + adx, ay, 3, 4, "sleeve")
        sp.rect(6 + adx, ay + 4, 3, 1, "skin")

    # ---------------------------------------------------------- cabeza
    hy = by
    sp.ell(8, 6.5 + hy, 5.5, 5.4, "skin")
    sp.ell(8, 5.0 + hy, 5.9, 4.2, "cap", ymax=5.9 + hy)
    if d == "down":
        sp.rect(2, 6 + hy, 12, 1, "capd")
        sp.rect(4, 7 + hy, 8, 1, "skin_sh")
        sp.recolor(2, 7 + hy, 2, 4, {"skin"}, "hair")
        sp.recolor(12, 7 + hy, 2, 4, {"skin"}, "hair")
        for ex in (5, 10):
            sp.px(ex, 8 + hy, "eye")
            sp.px(ex, 9 + hy, "eye")
        sp.rect(7, 10 + hy, 2, 1, "skin_sh")
    elif d == "left":
        sp.rect(1, 6 + hy, 13, 1, "capd")
        sp.rect(1, 5 + hy, 3, 1, "cap")
        sp.rect(4, 7 + hy, 5, 1, "skin_sh")
        sp.recolor(9, 7 + hy, 5, 5, {"skin"}, "hair")
        sp.px(4, 8 + hy, "eye")
        sp.px(4, 9 + hy, "eye")
        sp.px(3, 10 + hy, "skin_sh")
    else:  # up
        sp.rect(2, 6 + hy, 12, 1, "capd")
        sp.rect(7, 3 + hy, 2, 3, "capd")
        sp.recolor(2, 7 + hy, 12, 5, {"skin"}, "hair")
    return sp


def palette(skin, hair, cap, jacket, accent, pants, boots, pack):
    return {
        "skin": skin, "skin_sh": shade(skin, 0.80), "hair": hair, "cap": cap,
        "capd": shade(cap, 0.66), "jacket": jacket, "sleeve": shade(jacket, 0.88),
        "shirt": C("f4efe4"), "accent": accent, "belt": C("3a3340"), "buckle": C("f3d34f"),
        "pack": pack, "pack_hi": shade(pack, 1.18), "pants": pants,
        "pants2": shade(pants, 0.78), "boots": boots, "boots2": shade(boots, 0.78),
        "eye": NAVY,
    }


PALETTES = {
    0: palette(C("f6d2ae"), C("7a4a2c"), C("d8453c"), C("e2603f"), C("f4cf4a"),
               C("2f3a63"), C("5a3a2a"), C("a8743c")),
    1: palette(C("e1ab7e"), C("2f2a3c"), C("3f6fd0"), C("2f9aa6"), C("f4f0e4"),
               C("6a5038"), C("3a3a4c"), C("c9a04c")),
    # NPC (la "gorra" hace de pelo o capucha)
    2: palette(C("e8c4a0"), C("c9c9d2"), C("c9c9d2"), C("8a5fb0"), C("f4f0e4"),
               C("4a3f5e"), C("3a3a4c"), C("8a5fb0")),
    3: palette(C("f0c9a4"), C("8a4a2a"), C("8a4a2a"), C("5aa469"), C("f4f0e4"),
               C("6a5038"), C("4a3a2a"), C("5aa469")),
    4: palette(C("e6bd96"), C("3a3a4a"), C("3a3a4a"), C("f4f4f6"), C("4e72b8"),
               C("46506e"), C("2c2c3c"), C("d9d9e2")),
    5: palette(C("d9a57a"), C("e8c24a"), C("e8c24a"), C("e0a03a"), C("f4f0e4"),
               C("5a6a3a"), C("4a3a2a"), C("b8802a")),
}


def render(sp, pal):
    im = Img(16, 24)
    for (x, y), m in sp.mat.items():
        base = pal[m]
        c = base
        if m not in NOSHADE:
            up = sp.mat.get((x, y - 1))
            dn = sp.mat.get((x, y + 1))
            rt = sp.mat.get((x + 1, y))
            if up != m:
                c = shade(base, 1.20)
            elif dn != m or rt != m:
                c = shade(base, 0.74)
        im.put(x, y, c)
    im.outline(color=None, factor=0.28)
    return im


def sheet(index):
    pal = PALETTES[index]
    out = Img(48, 96)
    for row, d in enumerate(("down", "left", "right", "up")):
        for col in range(3):
            if d == "right":
                frame = render(build_sprite("left", col), pal).flip_h()
            else:
                frame = render(build_sprite(d, col), pal)
            out.blit(frame, col * 16, row * 24)
    return out


def build():
    out = {"char_host": sheet(0), "char_guest": sheet(1)}
    for i in range(2, 6):
        out["char_npc_%d" % (i - 2)] = sheet(i)
    return out
