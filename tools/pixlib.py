"""pixlib: mini biblioteca de pixel art sin dependencias externas.

Contiene una imagen RGBA (lista de tuplas), un escritor PNG propio (zlib),
ruido determinista, primitivas de dibujo y las matematicas del autotiling
"blob" de 47 piezas que usa el mapa del juego.

Todo el arte del juego se dibuja con codigo (original, sin sprites de terceros).
"""
import math
import struct
import zlib

TRANSPARENT = (0, 0, 0, 0)


# ---------------------------------------------------------------- colores
def C(hexstr, a=255):
    h = hexstr.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3)) + (255,)


def shade(c, f):
    """f < 1 oscurece; f > 1 aclara hacia el blanco."""
    if f < 1:
        return tuple(int(c[i] * f) for i in range(3)) + (c[3],)
    t = f - 1.0
    return tuple(int(c[i] + (255 - c[i]) * t) for i in range(3)) + (c[3],)


def alpha(c, a):
    return (c[0], c[1], c[2], a)


# ------------------------------------------------------------------ ruido
def h2(x, y, s=0):
    """Hash determinista en [0, 1)."""
    n = (x * 374761393 + y * 668265263 + s * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n ^= n >> 16
    return (n & 0xFFFF) / 65536.0


# ----------------------------------------------------------------- imagen
class Img:
    def __init__(self, w, h, fill=TRANSPARENT):
        self.w = w
        self.h = h
        self.p = [fill] * (w * h)

    def inb(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.p[y * self.w + x]
        return TRANSPARENT

    def put(self, x, y, c):
        if c is not None and 0 <= x < self.w and 0 <= y < self.h:
            self.p[y * self.w + x] = c

    def over(self, x, y, c):
        """Pone el color c encima (mezcla alfa)."""
        if c is None or not (0 <= x < self.w and 0 <= y < self.h):
            return
        if c[3] == 255:
            self.p[y * self.w + x] = c
            return
        if c[3] == 0:
            return
        d = self.p[y * self.w + x]
        a = c[3] / 255.0
        if d[3] == 0:
            self.p[y * self.w + x] = c
            return
        r = int(round(c[0] * a + d[0] * (1 - a)))
        g = int(round(c[1] * a + d[1] * (1 - a)))
        b = int(round(c[2] * a + d[2] * (1 - a)))
        self.p[y * self.w + x] = (r, g, b, 255)

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.over(xx, yy, c)

    def hline(self, x, y, n, c):
        for i in range(n):
            self.over(x + i, y, c)

    def vline(self, x, y, n, c):
        for i in range(n):
            self.over(x, y + i, c)

    def disc(self, cx, cy, r, c):
        """Disco relleno (centro en coordenadas de pixel con .5 si se desea)."""
        r2 = r * r
        for yy in range(int(cy - r - 1), int(cy + r + 2)):
            for xx in range(int(cx - r - 1), int(cx + r + 2)):
                if (xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2 <= r2:
                    self.over(xx, yy, c)

    def ellipse(self, cx, cy, rx, ry, c):
        for yy in range(int(cy - ry - 1), int(cy + ry + 2)):
            for xx in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1.0:
                    self.over(xx, yy, c)

    def blit(self, src, dx, dy, flip=False):
        for y in range(src.h):
            for x in range(src.w):
                c = src.p[y * src.w + x]
                if c[3] == 0:
                    continue
                sx = (src.w - 1 - x) if flip else x
                self.over(dx + sx, dy + y, c)

    def crop(self, x, y, w, h):
        out = Img(w, h)
        for yy in range(h):
            for xx in range(w):
                out.p[yy * w + xx] = self.get(x + xx, y + yy)
        return out

    def flip_h(self):
        out = Img(self.w, self.h)
        for y in range(self.h):
            for x in range(self.w):
                out.p[y * self.w + (self.w - 1 - x)] = self.p[y * self.w + x]
        return out

    def copy(self):
        out = Img(self.w, self.h)
        out.p = list(self.p)
        return out

    def scaled(self, k):
        out = Img(self.w * k, self.h * k)
        for y in range(self.h):
            for x in range(self.w):
                c = self.p[y * self.w + x]
                for j in range(k):
                    for i in range(k):
                        out.p[(y * k + j) * out.w + (x * k + i)] = c
        return out

    def opaque(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.p[y * self.w + x][3] > 0

    def outline(self, color=None, factor=0.35, diagonals=False):
        """Contorno de 1 px alrededor de lo opaco. Si color es None, usa el color
        vecino oscurecido (contorno 'selectivo', mas suave que el negro puro)."""
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y * self.w + x][3] > 0:
                    continue
                best = None
                neigh = [(1, 0), (-1, 0), (0, 1), (0, -1)]
                if diagonals:
                    neigh += [(1, 1), (-1, 1), (1, -1), (-1, -1)]
                for dx, dy in neigh:
                    n = self.get(x + dx, y + dy)
                    if n[3] > 0:
                        best = n
                        break
                if best is not None:
                    add.append((x, y, color if color is not None else shade(best, factor)))
        for x, y, c in add:
            self.p[y * self.w + x] = c


# ------------------------------------------------------------------- PNG
def png_bytes(img):
    raw = bytearray()
    for y in range(img.h):
        raw.append(0)
        row = img.p[y * img.w:(y + 1) * img.w]
        for r, g, b, a in row:
            raw += bytes((r, g, b, a))

    def chunk(tag, data):
        body = struct.pack(">I", len(data)) + tag + data
        return body + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", img.w, img.h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
            + chunk(b"IEND", b""))


def write_png(path, img):
    with open(path, "wb") as f:
        f.write(png_bytes(img))


# ------------------------------------------------------- autotiling blob
N, E, S, W, NE, SE, SW, NW = 1, 2, 4, 8, 16, 32, 64, 128


def canon(mask):
    """Una diagonal solo cuenta si sus dos vecinos ortogonales estan presentes."""
    m = mask & 15
    if (mask & NE) and (mask & N) and (mask & E):
        m |= NE
    if (mask & SE) and (mask & S) and (mask & E):
        m |= SE
    if (mask & SW) and (mask & S) and (mask & W):
        m |= SW
    if (mask & NW) and (mask & N) and (mask & W):
        m |= NW
    return m


CANON_MASKS = sorted({canon(m) for m in range(256)})  # 47 piezas


def blob_dist(mask, T=16, corner_r=5, search=8):
    """Distancia (en pixeles) de cada pixel de la casilla central al borde de la
    forma 'blob' descrita por la mascara canonica. Los pixeles fuera de la forma
    (esquinas convexas redondeadas) reciben 0. Devuelve lista de T filas."""
    m = canon(mask)
    cells = [[False] * 3 for _ in range(3)]
    cells[1][1] = True
    cells[0][1] = bool(m & N)
    cells[1][2] = bool(m & E)
    cells[2][1] = bool(m & S)
    cells[1][0] = bool(m & W)
    cells[0][2] = bool(m & NE)
    cells[2][2] = bool(m & SE)
    cells[2][0] = bool(m & SW)
    cells[0][0] = bool(m & NW)

    def cut(x, y):
        """True si el pixel local (x, y) de la casilla central cae en una esquina
        convexa redondeada (queda fuera de la forma)."""
        r = corner_r
        px, py = x + 0.5, y + 0.5
        if not (m & N) and not (m & W) and px < r and py < r:
            if math.hypot(r - px, r - py) > r:
                return True
        if not (m & N) and not (m & E) and px > T - r and py < r:
            if math.hypot(px - (T - r), r - py) > r:
                return True
        if not (m & S) and not (m & W) and px < r and py > T - r:
            if math.hypot(r - px, py - (T - r)) > r:
                return True
        if not (m & S) and not (m & E) and px > T - r and py > T - r:
            if math.hypot(px - (T - r), py - (T - r)) > r:
                return True
        return False

    def inside(X, Y):
        cx, cy = X // T, Y // T
        if not (0 <= cx < 3 and 0 <= cy < 3):
            return False
        if not cells[cy][cx]:
            return False
        if cx == 1 and cy == 1 and cut(X - T, Y - T):
            return False
        return True

    out = []
    for y in range(T):
        row = []
        for x in range(T):
            if not inside(x + T, y + T):
                row.append(0.0)
                continue
            best = search + 1.0
            for dy in range(-search, search + 1):
                for dx in range(-search, search + 1):
                    dd = math.hypot(dx, dy)
                    if dd >= best:
                        continue
                    if not inside(x + T + dx, y + T + dy):
                        best = dd
            row.append(best)
        out.append(row)
    return out


_DIST_CACHE = {}


def dist_for(mask, corner_r=5):
    key = (canon(mask), corner_r)
    if key not in _DIST_CACHE:
        _DIST_CACHE[key] = blob_dist(key[0], corner_r=corner_r)
    return _DIST_CACHE[key]
