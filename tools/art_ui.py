"""art_ui: ventana de 9 porciones (marco ambar sobre azul marino) y vineta.

Pixel art ORIGINAL. La ventana mide 24x24 con margen de 8 texels.
"""
import math

from pixlib import C, Img, alpha

NAVY_OUT = C("151a2c")
AMBER = C("e9b856")
AMBER_HI = C("fbe29a")
AMBER_DK = C("a9742f")
INNER_DK = C("232c58")
FILL = C("2c3a78")
FILL_HI = C("41559c")


def window():
    n = 24
    im = Img(n, n)
    for y in range(n):
        for x in range(n):
            # esquinas redondeadas
            if (x, y) in ((0, 0), (1, 0), (0, 1), (n - 1, 0), (n - 2, 0), (n - 1, 1),
                          (0, n - 1), (1, n - 1), (0, n - 2), (n - 1, n - 1), (n - 2, n - 1), (n - 1, n - 2)):
                continue
            e = min(x, y, n - 1 - x, n - 1 - y)
            if e == 0:
                c = NAVY_OUT
            elif e == 1:
                c = AMBER_HI if (y == 1 or x == 1) and (x + y) < n else AMBER
                if y == n - 2 or x == n - 2:
                    c = AMBER_DK
            elif e == 2:
                c = INNER_DK
            elif e == 3 and y == 3:
                c = FILL_HI
            else:
                c = FILL
            im.put(x, y, c)
    # remaches en las esquinas
    for sx, sy in ((4, 4), (n - 5, 4), (4, n - 5), (n - 5, n - 5)):
        im.put(sx, sy, AMBER_HI)
        im.put(sx + (1 if sx < 12 else -1), sy, AMBER)
        im.put(sx, sy + (1 if sy < 12 else -1), AMBER)
    return im


def vignette():
    w, h = 160, 90
    im = Img(w, h)
    for y in range(h):
        for x in range(w):
            nx = (x + 0.5 - w / 2) / (w / 2)
            ny = (y + 0.5 - h / 2) / (h / 2)
            r = math.hypot(nx, ny) / 1.2
            t = max(0.0, min(1.0, (r - 0.55) / 0.55))
            t = t * t * (3 - 2 * t)
            im.put(x, y, (10, 14, 30, int(150 * t)))
    return im


def build():
    return {"ui_window": window(), "vignette": vignette()}
