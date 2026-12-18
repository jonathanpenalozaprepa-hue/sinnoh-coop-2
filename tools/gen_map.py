"""gen_map: construye el mapa de prueba (aldea con rio, puente y rutas), lo valida
y escribe scripts/map_data.gd.

Leyenda:
  #  bosque (borde de 2 casillas, no transitable)   ~  agua (no transitable)
  .  hierba                                         ,  hierba alta (encuentros)
  =  camino                                         B  puente
  f  flores (transitable)                           b  arbusto (bloquea)
  T  arbol 2x2 (bloquea)                            H  casa 4x3 (bloquea)
  F  valla (bloquea)                                S  cartel (bloquea)

Uso:  python3 tools/gen_map.py        (escribe scripts/map_data.gd)
"""
import os
import sys
from collections import deque

W, H = 32, 20
WALKABLE = ".,=fB"

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def build():
    g = [["."] * W for _ in range(H)]

    def fill(x0, y0, x1, y1, ch):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                g[y][x] = ch

    # borde de bosque (2 casillas)
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 2 or y >= H - 2:
                g[y][x] = "#"
    # rio y camino principal con su puente
    fill(15, 2, 17, 17, "~")
    fill(2, 10, 29, 11, "=")
    fill(15, 10, 17, 11, "B")
    # casas y sus ramales hasta el camino
    fill(4, 3, 7, 5, "H")
    fill(10, 3, 13, 5, "H")
    fill(5, 6, 6, 9, "=")
    fill(11, 6, 12, 9, "=")
    # vallas de los jardines (las puertas quedan en los ramales)
    for x in (2, 3, 4, 7, 8, 9, 10, 13, 14):
        g[8][x] = "F"
    # cartel junto al camino
    g[12][13] = "S"
    # hierba alta: tres manchas irregulares
    for y, x0, x1 in ((13, 7, 12), (14, 6, 12), (15, 6, 12), (16, 6, 11),
                      (3, 21, 26), (4, 20, 27), (5, 20, 27), (6, 20, 27), (7, 20, 26), (8, 21, 25),
                      (13, 21, 26), (14, 20, 26), (15, 20, 26), (16, 20, 25)):
        fill(x0, y, x1, y, ",")
    # arboles 2x2 (origen = esquina superior izquierda)
    for x, y in ((8, 3), (2, 13), (2, 16), (18, 3), (28, 2), (28, 6), (28, 13), (18, 15)):
        fill(x, y, x + 1, y + 1, "T")
    # arbustos
    for x, y in ((3, 5), (8, 5), (9, 5), (14, 6), (18, 7), (14, 13), (18, 13), (14, 16)):
        if g[y][x] == ".":
            g[y][x] = "b"
    # flores
    for x, y in ((3, 6), (4, 6), (4, 7), (7, 6), (7, 7), (8, 6), (8, 7), (10, 6), (10, 7), (13, 6), (13, 7),
                 (14, 7), (2, 9), (3, 9), (9, 9), (10, 9), (13, 9), (22, 9), (23, 9), (26, 9),
                 (21, 12), (22, 12), (25, 12), (27, 12), (28, 12), (19, 6), (19, 7), (4, 12), (5, 12)):
        if g[y][x] == ".":
            g[y][x] = "f"
    return ["".join(r) for r in g]


SPAWNS = [(3, 10), (4, 10)]


def validate(rows):
    errs = []
    if len(rows) != H or any(len(r) != W for r in rows):
        errs.append("dimensiones incorrectas")
        return errs
    # bordes
    for x in range(W):
        if rows[0][x] != "#" or rows[H - 1][x] != "#":
            errs.append("borde superior/inferior sin bosque")
            break
    # bloques completos de casas y arboles
    used = set()
    for y in range(H):
        for x in range(W):
            ch = rows[y][x]
            if ch in "HT" and (x, y) not in used:
                bw, bh = (4, 3) if ch == "H" else (2, 2)
                for yy in range(y, y + bh):
                    for xx in range(x, x + bw):
                        if xx >= W or yy >= H or rows[yy][xx] != ch:
                            errs.append("bloque %s incompleto en (%d,%d)" % (ch, x, y))
                        used.add((xx, yy))
    # alcanzabilidad
    for sx, sy in SPAWNS:
        if rows[sy][sx] not in WALKABLE:
            errs.append("spawn bloqueado en (%d,%d)" % (sx, sy))
    seen = set()
    q = deque([SPAWNS[0]])
    seen.add(SPAWNS[0])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and rows[ny][nx] in WALKABLE:
                seen.add((nx, ny))
                q.append((nx, ny))
    unreachable = [(x, y) for y in range(H) for x in range(W)
                   if rows[y][x] in WALKABLE and (x, y) not in seen]
    if unreachable:
        errs.append("casillas transitables inalcanzables: %s" % unreachable[:12])
    return errs


GD_HEAD = '''class_name MapData
extends RefCounted
## Mapa de prueba: aldea con rio, puente y rutas (generado por tools/gen_map.py).
## Para cambiar el mapa, edita tools/gen_map.py y vuelve a ejecutarlo (o edita ROWS
## a mano respetando la leyenda; todas las filas deben medir lo mismo).
##   #  bosque (borde, no transitable)   ~  agua (no transitable)
##   .  hierba      ,  hierba alta (encuentros)    =  camino      B  puente
##   f  flores      b  arbusto (bloquea)           T  arbol 2x2 (bloquea)
##   H  casa 4x3 (bloquea)                         F  valla (bloquea)   S  cartel (bloquea)

const TILE := 32
const WALKABLE := ".,=fB"

const ROWS := [
'''

GD_TAIL = '''
static func width() -> int:
	var first: String = ROWS[0]
	return first.length()


static func height() -> int:
	return ROWS.size()


static func tile_at(t: Vector2i) -> String:
	if t.y < 0 or t.y >= ROWS.size():
		return "#"
	var row: String = ROWS[t.y]
	if t.x < 0 or t.x >= row.length():
		return "#"
	return row[t.x]


static func is_walkable(t: Vector2i) -> bool:
	return WALKABLE.contains(tile_at(t))
'''


def to_gd(rows):
    body = "".join('\t"%s",\n' % r for r in rows)
    spawns = ", ".join("Vector2i(%d, %d)" % s for s in SPAWNS)
    return GD_HEAD + body + "]\n\nconst SPAWNS := [%s]\n\n" % spawns + GD_TAIL


def main():
    rows = build()
    for i, r in enumerate(rows):
        print("%2d %s" % (i, r))
    errs = validate(rows)
    if errs:
        print("\nERRORES:")
        for e in errs:
            print(" -", e)
        sys.exit(1)
    n_tall = sum(r.count(",") for r in rows)
    print("\nOK: %dx%d, %d casillas de hierba alta, todo alcanzable." % (W, H, n_tall))
    out = os.path.join(ROOT, "scripts", "map_data.gd")
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(to_gd(rows))
    print("escrito", out)


if __name__ == "__main__":
    main()
