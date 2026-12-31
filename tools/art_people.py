"""art_people: personajes con DISENOS distintos (no solo colores).

Cada personaje se describe con una "ficha" (scale, female, hair, top, bottom, accs, paleta) y se dibuja
con piezas distintas: peinados (corto, de punta, coleta, largo, coletas, mono, trenzas, calvo, casco,
gorra, pelo loco), ropa (chaqueta, camisa, bata, vestido, delantal, chaleco, chal) y accesorios
(gafas, barba, bigote, bufanda, mochila, baston, cinta). La escala cambia las proporciones
(adulto / nino / anciano).

Hoja de cada personaje: 3 columnas x 4 filas de 16x24 texels = 48 x 96.
  columnas: 0 = quieto, 1 = paso A, 2 = paso B     filas: 0 abajo, 1 izquierda, 2 derecha (espejo), 3 arriba
Todo es ORIGINAL, dibujado con codigo.
"""
from art_chars import Sprite, render
import art_classes
import art_chars
from pixlib import C, Img, shade

art_chars.NOSHADE.update({"glass", "blush", "beard_ns", "tie", "lens", "rim"})

DEFAULTS = {
    "skin": C("f6d2ae"), "hair": C("5a3a2a"), "hair2": C("7a5a3a"),
    "hat": C("d8453c"), "jacket": C("e2603f"), "coat": C("f4f4f6"), "shirt": C("f4efe4"),
    "accent": C("f4cf4a"), "vest": C("3a4a6a"), "apron": C("f4efe4"), "skirt": C("6a4a8a"),
    "pants": C("2f3a63"), "boots": C("5a3a2a"), "sock": C("f4efe4"), "pack": C("a8743c"),
    "belt": C("3a3340"), "buckle": C("f3d34f"), "glass": C("2a2a3a"), "eye": C("1b2233"),
    "blush": C("f08a8a"), "beard": C("e8e8ee"), "cane": C("8d5c34"), "shawl": C("8a5fb0"),
    "scarf": C("e0703a"), "tie": C("f4cf4a"), "rim": C("9fb4d8"),
}


def make_pal(spec):
    p = dict(DEFAULTS)
    p.update(spec.get("pal", {}))
    primary = p["coat"] if spec["top"] == "coat" else p["jacket"]
    p["sleeve"] = p["skin"] if spec.get("bare") else shade(primary, 0.88)
    p["skin_sh"] = shade(p["skin"], 0.80)
    p["hatd"] = shade(p["hat"], 0.66)
    p["coatd"] = shade(p["coat"], 0.80)
    p["pants2"] = shade(p["pants"], 0.78)
    p["boots2"] = shade(p["boots"], 0.78)
    p["pack_hi"] = shade(p["pack"], 1.18)
    p["hair_d"] = shade(p["hair"], 0.75)
    return p


class G:
    pass


def geom(spec, frame):
    g = G()
    sc = spec["scale"]
    g.kid = sc == "kid"
    g.old = sc == "old"
    g.L = 3 if g.kid else 5                       # filas de pierna
    g.th = {"adult": 6, "kid": 4, "old": 5}[sc]   # filas de torso
    g.tw = 6 if (spec["female"] or g.kid or (g.old and spec["female"])) else 8
    g.by = 1 if frame else 0
    g.leg_top = 23 - g.L + g.by
    g.ty = 23 - g.L - g.th + g.by
    g.hcy = g.ty - (5.6 if g.kid else (5.1 if g.old else 5.5))
    g.x0 = 8 - g.tw // 2
    g.lw = 4 if g.tw == 8 else 3
    g.lx = [8 - g.lw, 8]
    g.frame = frame
    g.swing = {0: 0, 1: 1, 2: -1}[frame]
    return g


def fy(g, off):
    return int(g.hcy + off)


# -------------------------------------------------------------------- piernas
def legs(sp, spec, g, d):
    bottom_kind = spec["bottom"]
    frame = g.frame
    step_fwd = {1: 0, 2: 1}.get(frame, -1)

    def matfn(r, rows):
        if bottom_kind == "pants":
            return ("boots", "boots2")[0] if r >= rows - 2 else "pants"
        if bottom_kind == "shorts":
            top_rows = 1 if g.kid else 2
            if r < top_rows:
                return "pants"
            if r >= rows - (1 if g.kid else 2):
                return "boots"
            return "sock" if spec.get("socks") and r >= rows - 3 else "skin"
        # falda / vestido: piernas de piel con botas
        if r >= rows - 1:
            return "boots"
        return "sock" if spec.get("socks") and r >= rows - 2 else "skin"

    def col(x0, shift, y0, bottom, mat_override=None, toe=0):
        rows = bottom - y0 + 1
        for i in range(rows):
            y = y0 + i
            off = int(round(shift * i / max(1, rows - 1)))
            m = matfn(i, rows)
            if mat_override and m == "pants":
                m = mat_override[0]
            elif mat_override and m == "boots":
                m = mat_override[1]
            sp.rect(x0 + off, y, g.lw, 1, m)
            if toe and y == bottom:
                sp.px(x0 + off - 1, y, m)

    ly0 = g.leg_top
    if d in ("down", "up"):
        for side in (0, 1):
            fwd = side == step_fwd
            bottom = 22 if (frame == 0 or fwd) else 21
            col(g.lx[side], 0, ly0, bottom)
    else:
        near = {0: 0, 1: -3, 2: 3}[frame]
        far = -near
        far_b = 21 if frame in (1, 2) and far > 0 else 22
        near_b = 21 if frame in (1, 2) and near > 0 else 22
        col(7, far, ly0, far_b, ("pants2", "boots2"), 1)
        col(6, near, ly0, near_b, None, 1)


def skirt(sp, spec, g, d):
    kind = spec["bottom"]
    if kind not in ("skirt", "longskirt") and spec["top"] != "dress":
        return
    long_ = kind == "longskirt"
    y0 = g.ty + g.th
    n = (22 - y0) if long_ else (3 if not g.kid else 2)
    if spec["top"] == "dress" and not long_:
        n = 3 if not g.kid else 3
    mat = "skirt" if kind in ("skirt", "longskirt") else "jacket"
    if spec["top"] == "dress" and kind not in ("skirt", "longskirt"):
        mat = "jacket"
    for i in range(n):
        y = y0 + i
        grow = 1 + (i * 2 // max(1, n - 1) if n > 1 else 0)
        if d == "left":
            sp.rect(5 - grow + 1, y, 6 + grow, 1, mat)
        else:
            sp.rect(g.x0 - grow, y, g.tw + grow * 2, 1, mat)
    # dobladillo
    yb = y0 + n - 1
    if d == "left":
        sp.rect(5 - 1 + 1 - 0, yb, 7, 1, "accent" if spec.get("hem") else mat)
    elif spec.get("hem"):
        sp.rect(g.x0 - 2, yb, g.tw + 4, 1, "accent")
    if long_:
        # los pies asoman bajo la falda larga
        pass


# --------------------------------------------------------------------- torso
def torso(sp, spec, g, d):
    top = spec["top"]
    main = "coat" if top == "coat" else "jacket"
    x0, tw, ty, th = g.x0, g.tw, g.ty, g.th
    ay = ty + 1
    arm_len = 3 if g.kid else 4
    sw = g.swing
    if d == "down":
        sp.rect(x0, ty, tw, th, main)
        if top in ("jacket", "vest", "coat"):
            sp.rect(7, ty + 1, 2, th - 2, "shirt")
        if top in ("jacket", "vest"):
            sp.rect(x0, ty, tw, 1, "accent")
        if top == "vest":
            sp.rect(x0, ty + 1, 2, th - 1, "vest")
            sp.rect(x0 + tw - 2, ty + 1, 2, th - 1, "vest")
        if top == "coat":
            sp.rect(x0 - 1, ty + th, tw + 2, 3, "coat")
            sp.vline_m(8, ty + 1, th + 2, "coatd") if hasattr(sp, "vline_m") else None
            for yy in range(ty + 1, ty + th + 3):
                sp.px(8, yy, "coatd")
            sp.px(x0 + 1, ty + th, "coatd")
            sp.px(x0 + tw - 2, ty + th, "coatd")
            sp.px(7, ty, "shirt")
            sp.px(8, ty, "shirt")
        if spec.get("belt"):
            sp.rect(x0, ty + th - 1, tw, 1, "belt")
            sp.rect(7, ty + th - 1, 2, 1, "buckle")
        if top == "shawl":
            sp.rect(x0 - 1, ty, tw + 2, 3, "shawl")
            sp.rect(x0, ty + 3, tw, 1, "shawl")
            sp.rect(7, ty + 4, 2, 1, "shawl")
            sp.px(7, ty + 1, "accent")
            sp.px(8, ty + 1, "accent")
        for side, ax in ((0, x0 - 2), (1, x0 + tw)):
            dy = sw if side == 0 else -sw
            sp.rect(ax, ay + dy, 2, arm_len, "sleeve")
            sp.rect(ax, ay + dy + arm_len, 2, 1, "skin")
    elif d == "up":
        sp.rect(x0, ty, tw, th, main)
        if top in ("jacket", "vest"):
            sp.rect(x0, ty, tw, 1, "accent")
        if top == "vest":
            sp.rect(x0 + 1, ty + 1, tw - 2, th - 1, "vest")
        if top == "coat":
            sp.rect(x0 - 1, ty + th, tw + 2, 3, "coat")
            for yy in range(ty + 1, ty + th + 3):
                sp.px(8, yy, "coatd")
        if top == "shawl":
            sp.rect(x0 - 1, ty, tw + 2, 4, "shawl")
            sp.rect(x0 + 1, ty + 4, tw - 2, 1, "shawl")
        if spec.get("pack"):
            sp.rect(x0 + 1, ty + 1, tw - 2, th - 1, "pack")
            sp.rect(x0 + 1, ty + 1, tw - 2, 1, "pack_hi")
        if top == "apron":
            sp.px(7, ty + th - 2, "apron")
            sp.px(8, ty + th - 2, "apron")
            sp.px(6, ty + th - 1, "apron")
            sp.px(9, ty + th - 1, "apron")
        if spec.get("belt"):
            sp.rect(x0, ty + th - 1, tw, 1, "belt")
        for side, ax in ((0, x0 - 2), (1, x0 + tw)):
            dy = sw if side == 0 else -sw
            sp.rect(ax, ay + dy, 2, arm_len, "sleeve")
            sp.rect(ax, ay + dy + arm_len, 2, 1, "skin")
    else:  # left
        lx = 5 if tw == 8 or g.kid is False else 5
        w = 6
        sp.rect(lx, ty, w, th, main)
        if top in ("jacket", "vest"):
            sp.rect(lx, ty, w, 1, "accent")
        if top == "vest":
            sp.rect(lx, ty + 1, 2, th - 1, "vest")
        if top == "coat":
            sp.rect(lx - 1, ty + th, w + 2, 3, "coat")
            sp.px(lx + 1, ty + th + 1, "coatd")
        if top == "shawl":
            sp.rect(lx - 1, ty, w + 2, 3, "shawl")
            sp.rect(lx, ty + 3, w, 1, "shawl")
        if spec.get("pack"):
            sp.rect(10, ty + 1, 4, th - 1, "pack")
            sp.rect(10, ty + 1, 4, 1, "pack_hi")
        if spec.get("belt"):
            sp.rect(lx, ty + th - 1, w, 1, "belt")
        adx = {0: 0, 1: 1, 2: -1}[g.frame]
        sp.rect(6 + adx, ay, 3, arm_len, "sleeve")
        sp.rect(6 + adx, ay + arm_len, 3, 1, "skin")


def apron(sp, spec, g, d):
    if spec["top"] != "apron" or d != "down":
        return
    y1 = g.ty + g.th + (2 if spec["bottom"] in ("skirt", "longskirt") else 0)
    sp.rect(6, g.ty + 2, 4, y1 - g.ty - 1, "apron")
    sp.px(6, g.ty + 1, "apron")
    sp.px(9, g.ty + 1, "apron")
    sp.px(7, g.ty + 4, "accent")
    sp.px(8, g.ty + 4, "accent")


def scarf(sp, spec, g, d):
    if not spec.get("scarf"):
        return
    y = g.ty
    if d == "down":
        sp.rect(g.x0 - 1, y - 1, g.tw + 2, 2, "scarf")
        sp.rect(g.x0 + g.tw - 3, y + 1, 2, 4, "scarf")
        sp.px(g.x0 + g.tw - 3, y + 4, "accent")
    elif d == "up":
        sp.rect(g.x0 - 1, y - 1, g.tw + 2, 2, "scarf")
        sp.rect(g.x0 + 1, y + 1, 2, 4, "scarf")
    else:
        sp.rect(5, y - 1, 6, 2, "scarf")
        sp.rect(10, y + 1, 3, 4, "scarf")
        sp.px(11, y + 4, "accent")


def cane(sp, spec, g, d):
    if not spec.get("cane"):
        return
    if d == "left":
        for y in range(g.ty + 3, 23):
            sp.px(3, y, "cane")
        sp.px(4, g.ty + 3, "cane")
        sp.px(3, g.ty + 3, "cane")
        sp.px(5, g.ty + 4, "skin")
    elif d == "down":
        for y in range(g.ty + 4, 23):
            sp.px(g.x0 - 2, y, "cane")
        sp.px(g.x0 - 3, g.ty + 4, "cane")
    else:
        for y in range(g.ty + 4, 23):
            sp.px(g.x0 + g.tw + 1, y, "cane")


# -------------------------------------------------------------------- cabeza
def head(sp, spec, g, d):
    hcy = g.hcy
    sp.ell(8, hcy + 1.0, 5.5, 5.4 if not g.kid else 5.2, "skin") if False else None
    ry = 5.2 if g.kid else 5.4
    sp.ell(8, hcy, 5.5, ry, "skin")
    style = spec["hair"]
    hair_mat = "hair"
    e0 = fy(g, 1.6 if g.kid else 1.5)          # fila de los ojos
    mouth = fy(g, 3.5)
    top = int(hcy - ry)

    def cap_dome(mat, rx=5.9, rtop=4.2, ymax_off=-0.6, cy_off=-1.5):
        sp.ell(8, hcy + cy_off, rx, rtop, mat, ymax=hcy + ymax_off)

    fringe_y = int(hcy - 0.5)

    if style in ("short", "spiky", "ponytail", "long", "pigtails", "braids", "bun", "bob"):
        extra = 1 if style in ("pigtails", "braids", "long", "bob") else 0
        cap_dome("hair", ymax_off=-0.6 + extra)
        if d == "down":
            sp.rect(2, fringe_y, 12, 1, "hair_d") if extra == 0 else None
            if extra:
                sp.rect(3, fringe_y + 1, 10, 1, "hair")
                sp.px(5, fringe_y + 1, "hair_d")
                sp.px(10, fringe_y + 1, "hair_d")
            sp.rect(4, fy(g, 0.5) + (1 if extra else 0), 8, 1, "skin_sh")
            for sx in (2, 12):
                for yy in range(fy(g, 0.5), fy(g, 0.5) + (4 if style in ("short", "spiky", "bob") else 3)):
                    if sp.mat.get((sx, yy)) == "skin" or sp.mat.get((sx + 1, yy)) == "skin":
                        sp.px(sx, yy, "hair")
                        sp.px(sx + 1, yy, "hair")
        elif d == "left":
            sp.rect(1, fringe_y, 13, 1, "hair_d")
            sp.rect(1, fringe_y - 1, 3, 1, "hair")
            sp.rect(4, fringe_y + 1, 5, 1, "skin_sh")
            sp.recolor(9, fringe_y + 1, 5, 5, {"skin"}, "hair")
        else:
            sp.rect(2, fringe_y, 12, 1, "hair_d")
            sp.recolor(2, fringe_y + 1, 12, 6, {"skin"}, "hair")
    elif style == "cap":
        sp.ell(8, hcy - 1.5, 5.9, 4.2, "hat", ymax=hcy - 0.6)
        if d == "down":
            sp.rect(2, fringe_y, 12, 1, "hatd")
            sp.rect(4, fringe_y + 1, 8, 1, "skin_sh")
            sp.recolor(2, fringe_y + 1, 2, 4, {"skin"}, "hair")
            sp.recolor(12, fringe_y + 1, 2, 4, {"skin"}, "hair")
        elif d == "left":
            sp.rect(1, fringe_y, 13, 1, "hatd")
            sp.rect(1, fringe_y - 1, 3, 1, "hat")
            sp.rect(4, fringe_y + 1, 5, 1, "skin_sh")
            sp.recolor(9, fringe_y + 1, 5, 5, {"skin"}, "hair")
        else:
            sp.rect(2, fringe_y, 12, 1, "hatd")
            sp.rect(7, fringe_y - 3, 2, 3, "hatd")
            sp.recolor(2, fringe_y + 1, 12, 5, {"skin"}, "hair")
    elif style == "helmet":
        sp.ell(8, hcy - 1.2, 6.0, 4.6, "hat", ymax=hcy - 0.4)
        sp.rect(1, fringe_y, 14, 1, "hatd")
        if d == "down":
            sp.rect(7, top, 2, 2, "accent")
            sp.rect(4, fringe_y + 1, 8, 1, "skin_sh")
        elif d == "left":
            sp.rect(0, fringe_y, 3, 1, "hatd")
            sp.recolor(10, fringe_y + 1, 4, 4, {"skin"}, "hair")
        else:
            sp.recolor(3, fringe_y + 1, 10, 3, {"skin"}, "hair")
    elif style == "wild":
        sp.ell(8, hcy - 1.0, 6.8, 5.4, "hair", ymax=hcy + 0.5)
        if d == "down":
            sp.rect(3, fringe_y + 1, 10, 1, "hair_d")
            for sx in (1, 14):
                sp.rect(sx, fy(g, 0.5), 1, 4, "hair")
            sp.recolor(2, fy(g, 0.5), 2, 4, {"skin"}, "hair")
            sp.recolor(12, fy(g, 0.5), 2, 4, {"skin"}, "hair")
            sp.px(0, top + 2, "hair")
            sp.px(15, top + 2, "hair")
        elif d == "left":
            sp.rect(1, fringe_y + 1, 13, 1, "hair_d")
            sp.recolor(8, fringe_y + 2, 7, 5, {"skin"}, "hair")
        else:
            sp.recolor(1, fringe_y + 1, 14, 6, {"skin"}, "hair")
    elif style == "bald":
        # calvo con pelo blanco a los lados
        if d == "down":
            for sx in (2, 12):
                sp.rect(sx, fy(g, 0.0), 2, 3, "hair")
            sp.rect(5, top, 6, 1, "skin_sh")
        elif d == "left":
            sp.rect(9, fy(g, 0.0), 5, 4, "hair")
        else:
            sp.rect(2, fy(g, 0.0), 12, 4, "hair")
    if style == "spiky":
        for sx, so in ((3, 0), (6, -1), (9, -1), (12, 0)):
            sp.px(sx, top + so, "hair")
            sp.px(sx + 1, top + so + 1, "hair")
        if d != "up":
            sp.px(8, top - 1, "hair")
    if style == "bun":
        by_ = top if d != "up" else top + 2
        sp.ell(8, by_ + 0.2, 2.0, 1.7, "hair")
        sp.px(7, by_, "hair_d")
    if style == "bob":
        # media melena a la altura de la barbilla
        if d == "down":
            for sx in (1, 2, 13, 14):
                sp.rect(sx, fy(g, 0.5), 1, 5, "hair")
        elif d == "up":
            sp.rect(2, fringe_y + 1, 12, 7, "hair")
        else:
            sp.rect(9, fringe_y + 1, 5, 7, "hair")

    # coletas, trenzas y melenas largas que caen por detras / delante
    if style == "ponytail":
        if d == "down":
            sp.rect(12, fy(g, 0.5), 2, 5, "hair")
            sp.px(12, fy(g, 0.5), "accent")
        elif d == "left":
            sp.rect(11, fy(g, 0.5), 3, 6, "hair")
            sp.px(11, fy(g, 0.5), "accent")
        else:
            sp.rect(7, fy(g, 3.5), 2, 7, "hair")
            sp.px(7, fy(g, 3.5), "accent")
            sp.px(8, fy(g, 3.5), "accent")
    elif style == "long":
        if d == "down":
            for sx in (2, 12):
                sp.rect(sx, fy(g, 0.5), 2, 9, "hair")
        elif d == "left":
            sp.rect(9, fy(g, 0.5), 5, 10, "hair")
        else:
            sp.rect(2, fy(g, 0.5), 12, 10, "hair")
    elif style == "pigtails":
        if d == "left":
            sp.rect(11, fy(g, 1.0), 3, 5, "hair")
            sp.px(12, fy(g, 1.0), "accent")
        else:
            for sx in (0, 13):
                sp.rect(sx, fy(g, 1.0), 3, 5, "hair")
                sp.px(sx + 1, fy(g, 1.0), "accent")
    elif style == "braids":
        if d == "down":
            for sx in (3, 12):
                for i, yy in enumerate(range(fy(g, 1.0), g.ty + g.th - 1)):
                    sp.px(sx, yy, "hair" if i % 2 == 0 else "hair_d")
                sp.px(sx, g.ty + g.th - 1, "accent")
        elif d == "left":
            for i, yy in enumerate(range(fy(g, 1.0), g.ty + g.th)):
                sp.px(12, yy, "hair" if i % 2 == 0 else "hair_d")
            sp.px(12, g.ty + g.th, "accent")
        else:
            for i, yy in enumerate(range(fy(g, 1.0), g.ty + g.th)):
                sp.px(7, yy, "hair" if i % 2 == 0 else "hair_d")
                sp.px(8, yy, "hair_d" if i % 2 == 0 else "hair")
            sp.px(7, g.ty + g.th, "accent")
            sp.px(8, g.ty + g.th, "accent")

    if spec.get("headband"):
        yb = fringe_y + (1 if style in ("ponytail", "long") else 0)
        if d == "down":
            sp.rect(2, yb, 12, 1, "accent")
        elif d == "left":
            sp.rect(1, yb, 13, 1, "accent")
        else:
            sp.rect(2, yb, 12, 1, "accent")

    if spec.get("nursecap"):
        # cofia blanca con un corazon
        sp.rect(4, top - 1, 8, 3, "cap_w")
        if d != "up":
            x = 7 if d == "down" else 4
            sp.rect(x, top - 1, 2, 1, "heart")
            sp.px(x, top, "heart")
            sp.px(x + 1, top, "heart")

    # cara
    if d == "down":
        for ex in (5, 10):
            sp.px(ex, e0, "eye")
            sp.px(ex, e0 + 1, "eye")
        sp.rect(7, mouth, 2, 1, "skin_sh")
        if spec["female"] or g.kid:
            sp.px(4, e0 + 2, "blush")
            sp.px(11, e0 + 2, "blush")
    elif d == "left":
        sp.px(4, e0, "eye")
        sp.px(4, e0 + 1, "eye")
        sp.px(3, mouth, "skin_sh")
        if spec["female"] or g.kid:
            sp.px(5, e0 + 2, "blush")
    # barba y bigote
    if spec.get("beard") and d != "up":
        if d == "down":
            sp.recolor(4, mouth - 1, 8, 4, {"skin", "skin_sh"}, "beard")
        else:
            sp.recolor(2, mouth - 1, 6, 4, {"skin", "skin_sh"}, "beard")
    if spec.get("mustache") and d != "up":
        if d == "down":
            sp.rect(5, mouth - 1, 6, 1, "beard")
        else:
            sp.rect(2, mouth - 1, 4, 1, "beard")
    # gafas
    if spec.get("glasses") and d != "up":
        if d == "down":
            for gx in (4, 9):
                sp.rect(gx, e0 - 1, 3, 1, "rim")
                sp.rect(gx, e0 + 2, 3, 1, "rim")
                sp.px(gx, e0, "rim")
                sp.px(gx, e0 + 1, "rim")
                sp.px(gx + 2, e0, "rim")
                sp.px(gx + 2, e0 + 1, "rim")
            sp.rect(7, e0, 2, 1, "rim")
        else:
            sp.rect(3, e0 - 1, 3, 1, "rim")
            sp.rect(3, e0 + 2, 3, 1, "rim")
            sp.px(5, e0, "rim")
            sp.px(5, e0 + 1, "rim")
            sp.rect(6, e0, 4, 1, "rim")


def build_sprite(spec, d, frame):
    sp = Sprite()
    g = geom(spec, frame)
    legs(sp, spec, g, d)
    skirt(sp, spec, g, d)
    torso(sp, spec, g, d)
    apron(sp, spec, g, d)
    cane(sp, spec, g, d)
    head(sp, spec, g, d)
    scarf(sp, spec, g, d)
    art_classes.extras(sp, spec, g, d)
    return sp


def sheet(spec):
    pal = make_pal(spec)
    out = Img(48, 96)
    for row, d in enumerate(("down", "left", "right", "up")):
        for col in range(3):
            if d == "right":
                frame = render(build_sprite(spec, "left", col), pal).flip_h()
            else:
                frame = render(build_sprite(spec, d, col), pal)
            out.blit(frame, col * 16, row * 24)
    return out


# ------------------------------------------------------------------ catalogo
def protagonist(slot, female):
    if slot == 0:
        pal = {"hat": C("d8453c"), "jacket": C("e2603f"), "accent": C("f4cf4a"), "pants": C("2f3a63"),
               "boots": C("5a3a2a"), "pack": C("a8743c"), "skin": C("f6d2ae"), "hair": C("7a4a2c"), "skirt": C("2f3a63")}
    else:
        pal = {"hat": C("3f6fd0"), "jacket": C("2f9aa6"), "accent": C("f4f0e4"), "pants": C("6a5038"),
               "boots": C("3a3a4c"), "pack": C("c9a04c"), "skin": C("e1ab7e"), "hair": C("2f2a3c"), "skirt": C("6a5038")}
    if not female:
        return {"scale": "adult", "female": False, "hair": "cap", "top": "jacket", "bottom": "pants",
                "pack": True, "belt": True, "pal": pal}
    pal = dict(pal)
    pal["hair"] = C("8a3f2a") if slot == 0 else C("1f3a6a")
    return {"scale": "adult", "female": True, "hair": "ponytail", "headband": True, "top": "jacket",
            "bottom": "shorts", "socks": True, "pack": True, "pal": pal}


def people():
    d = {}
    for slot, tag in ((0, "host"), (1, "guest")):
        d["char_%s_m" % tag] = protagonist(slot, False)
        d["char_%s_f" % tag] = protagonist(slot, True)
    # --- exclusivos
    d["char_prof"] = {"scale": "old", "female": False, "hair": "wild", "top": "coat", "bottom": "pants",
                      "glasses": True, "mustache": True,
                      "pal": {"hair": C("d6d6e0"), "coat": C("f6f6fa"), "shirt": C("4e72b8"), "pants": C("4a4a5e"),
                              "boots": C("3a2a2a"), "beard": C("d6d6e0"), "skin": C("efc9a2")}}
    twin = {"hair": C("3a8f8a"), "scarf": C("e0703a"), "accent": C("f4cf4a"), "jacket": C("f4efe4"),
            "vest": C("3a3a58"), "pants": C("3a3a58"), "boots": C("2c2c3c"), "skin": C("efc9a2")}
    d["char_rival_m"] = {"scale": "adult", "female": False, "hair": "spiky", "top": "vest", "bottom": "pants",
                         "scarf": True, "pal": dict(twin)}
    d["char_rival_f"] = {"scale": "adult", "female": True, "hair": "braids", "top": "vest", "bottom": "shorts",
                         "scarf": True, "socks": True, "pal": dict(twin)}
    # --- NPC
    d["char_kid_m"] = {"scale": "kid", "female": False, "hair": "short", "top": "shirt", "bottom": "shorts",
                       "pal": {"hair": C("8a4a2a"), "jacket": C("e8b83a"), "pants": C("4a6ab0"), "boots": C("c0603c"),
                               "skin": C("f0c9a4")}}
    d["char_kid_f"] = {"scale": "kid", "female": True, "hair": "pigtails", "top": "dress", "bottom": "skirt",
                       "hem": True, "pal": {"hair": C("e8c24a"), "jacket": C("e8789a"), "accent": C("ffffff"),
                                            "boots": C("c0603c"), "skin": C("f0c9a4")}}
    d["char_old_m"] = {"scale": "old", "female": False, "hair": "bald", "top": "vest", "bottom": "pants",
                       "mustache": True, "beard": True, "cane": True,
                       "pal": {"hair": C("e6e6ee"), "jacket": C("c9b28a"), "vest": C("6a4a30"), "pants": C("5a5a6a"),
                               "boots": C("4a3a2a"), "beard": C("e6e6ee"), "accent": C("c9b28a"), "skin": C("e6bd96")}}
    d["char_old_f"] = {"scale": "old", "female": True, "hair": "bun", "top": "shawl", "bottom": "longskirt",
                       "cane": False, "pal": {"hair": C("d0d0da"), "jacket": C("c9a0d8"), "shawl": C("8a5fb0"),
                                             "skirt": C("6a4a8a"), "boots": C("4a3a2a"), "skin": C("e8c4a0")}}
    d["char_man"] = {"scale": "adult", "female": False, "hair": "short", "top": "shirt", "bottom": "pants",
                     "belt": True, "pal": {"hair": C("3a2a22"), "jacket": C("5aa469"), "pants": C("6a5038"),
                                          "boots": C("4a3a2a"), "skin": C("e6bd96")}}
    d["char_woman"] = {"scale": "adult", "female": True, "hair": "bob", "top": "apron", "bottom": "skirt",
                       "pal": {"hair": C("8a5a2a"), "jacket": C("7aa8d8"), "apron": C("f4efe4"), "skirt": C("4e72b8"),
                                "boots": C("5a3a2a"), "skin": C("f0c9a4")}}
    d["char_assistant"] = {"scale": "adult", "female": True, "hair": "long", "top": "coat", "bottom": "skirt",
                           "glasses": True, "pal": {"hair": C("2a2a3e"), "coat": C("f6f6fa"), "shirt": C("49d6b4"),
                                                  "skirt": C("46506e"), "boots": C("2c2c3c"), "skin": C("e1ab7e")}}
    d["char_nurse"] = {"scale": "adult", "female": True, "hair": "bun", "top": "apron", "bottom": "skirt",
                       "nursecap": True, "pal": {"hair": C("b06a3a"), "jacket": C("f49ab4"), "apron": C("fdfdfd"),
                                                "skirt": C("f49ab4"), "boots": C("f4f4f8"), "skin": C("f6d2b0"),
                                                "cap_w": C("fdfdfd"), "heart": C("e85a88")}}
    d["char_worker"] = {"scale": "adult", "female": False, "hair": "helmet", "top": "vest", "bottom": "pants",
                        "belt": True, "pal": {"hat": C("f2b72e"), "hair": C("3a2a22"), "jacket": C("d9d9e2"),
                                             "vest": C("f08a2e"), "pants": C("4a5a6a"), "boots": C("3a2a22"),
                                             "skin": C("d9a57a"), "accent": C("f4f4f6")}}
    d["char_vera"] = {"scale": "adult", "female": True, "hair": "braids", "top": "dress", "bottom": "longskirt",
                      "hem": True, "pal": {"hair": C("5fa35a"), "jacket": C("e9e2cf"), "accent": C("d9773f"),
                                           "skirt": C("c9bfa6"), "boots": C("6a4a30"), "skin": C("f3ccaa")}}
    # diseño propio y exclusivo de Cintia
    d["char_cintia"] = {"scale": "adult", "female": True, "hair": "bob", "top": "coat", "bottom": "pants",
                        "headband": True, "belt": True,
                        "pal": {"hair": C("cfe4dc"), "coat": C("1f5c66"), "shirt": C("f0e3c2"), "pants": C("5a2f4e"),
                                "boots": C("3a2436"), "scarf": C("e8a33a"), "accent": C("e8c25a"), "skin": C("f0c9a4")}}
    for key, spec in art_classes.classes().items():
        d["char_" + key] = spec
    return d


def build():
    return {name: sheet(spec) for name, spec in people().items()}
