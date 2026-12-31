"""gen_art: genera TODO el arte del mundo (PNG + tabla de regiones para GDScript).

Uso (desde la raiz del proyecto):   python3 tools/gen_art.py

Escribe:
  assets/world_tiles.png    atlas de terreno y objetos (con 1 px de relleno extruido)
  assets/char_host.png      hoja del anfitrion  (3x4 fotogramas de 16x24)
  assets/char_guest.png     hoja del invitado
  assets/ui_window.png      marco de ventana de 9 porciones
  assets/vignette.png       vineta de pantalla
  scripts/world/tile_art.gd tabla nombre -> Rect2 del atlas (GENERADO, no editar)

Solo usa la biblioteca estandar de Python.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(HERE)

import art_buildings  # noqa: E402
import art_cave  # noqa: E402
import art_chars  # noqa: E402
import art_interior  # noqa: E402
import art_objects  # noqa: E402
import art_tiles  # noqa: E402
import art_ui  # noqa: E402
import pixlib as P  # noqa: E402

PAD = 1
ATLAS_W = 512


def pack(sprites):
    items = sorted(sprites.items(), key=lambda kv: (-kv[1].h, -kv[1].w, kv[0]))
    x = y = shelf_h = 0
    placed = {}
    for name, im in items:
        cw, ch = im.w + 2 * PAD, im.h + 2 * PAD
        if x + cw > ATLAS_W:
            x = 0
            y += shelf_h
            shelf_h = 0
        placed[name] = (x, y)
        x += cw
        shelf_h = max(shelf_h, ch)
    total_h = y + shelf_h
    total_h = (total_h + 15) // 16 * 16
    return placed, total_h


def blit_extruded(atlas, im, ox, oy):
    for yy in range(-PAD, im.h + PAD):
        for xx in range(-PAD, im.w + PAD):
            sx = min(max(xx, 0), im.w - 1)
            sy = min(max(yy, 0), im.h - 1)
            atlas.p[(oy + PAD + yy) * atlas.w + (ox + PAD + xx)] = im.p[sy * im.w + sx]


GD_HEAD = '''class_name TileArt
extends RefCounted
## GENERADO por tools/gen_art.py. No lo edites a mano: vuelve a ejecutar el script.
## Tabla de regiones del atlas de terreno y objetos (en texels del PNG).

const ATLAS_PATH := "res://assets/world_tiles.png"
const TILE_TEXELS := 16

const REGIONS := {
'''

GD_TAIL = '''}

static var _tex: Texture2D = null


## Devuelve el atlas, o null si el PNG no esta importado (el mapa usa entonces su respaldo).
static func texture() -> Texture2D:
	if _tex == null:
		_tex = load(ATLAS_PATH) as Texture2D
	return _tex


static func has_region(region_name: String) -> bool:
	return REGIONS.has(region_name)


static func region(region_name: String) -> Rect2:
	var r: Rect2 = REGIONS.get(region_name, Rect2())
	return r
'''


def main():
    sprites = {}
    sprites.update(art_tiles.build())
    sprites.update(art_objects.build())
    sprites.update(art_interior.build())
    sprites.update(art_cave.build())
    sprites.update(art_buildings.build())
    placed, total_h = pack(sprites)
    atlas = P.Img(ATLAS_W, total_h)
    for name, (x, y) in placed.items():
        blit_extruded(atlas, sprites[name], x, y)

    assets = os.path.join(ROOT, "assets")
    os.makedirs(assets, exist_ok=True)
    P.write_png(os.path.join(assets, "world_tiles.png"), atlas)
    for name, im in art_chars.build().items():
        P.write_png(os.path.join(assets, name + ".png"), im)
    for name, im in art_ui.build().items():
        P.write_png(os.path.join(assets, name + ".png"), im)

    lines = []
    for name in sorted(placed):
        x, y = placed[name]
        im = sprites[name]
        lines.append('\t"%s": Rect2(%d, %d, %d, %d),\n' % (name, x + PAD, y + PAD, im.w, im.h))
    out = os.path.join(ROOT, "scripts", "world")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "tile_art.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write(GD_HEAD + "".join(lines) + GD_TAIL)

    used = sum(im.w * im.h for im in sprites.values())
    print("sprites: %d | atlas %dx%d | ocupacion %.0f%%" % (
        len(sprites), ATLAS_W, total_h, 100.0 * used / (ATLAS_W * total_h)))


if __name__ == "__main__":
    main()
