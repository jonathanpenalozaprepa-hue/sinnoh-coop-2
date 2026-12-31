"""art_classes: disenos de clases de entrenador y vecinos (ropa y accesorios ORIGINALES)."""
from pixlib import C

SKINS = [C("f6d2ae"), C("e1ab7e"), C("f0c9a4"), C("c08a60")]


def S(scale, female, hair, top, bottom, pal, x=(), **extra):
    d = {"scale": scale, "female": female, "hair": hair, "top": top, "bottom": bottom, "x": list(x)}
    d.update(extra)
    p = {"skin": SKINS[sum(map(ord, "".join(pal))) % 3]}
    p.update({k: C(v) for k, v in pal.items()})
    d["pal"] = p
    return d


def classes():
    swim = {"sock": "f0c9a4", "skin": "f0c9a4", "boots": "f0c9a4"}
    return {
        "youngster": S("kid", False, "cap", "shirt", "shorts", {"hat": "d8453c", "jacket": "4a86c8", "pants": "d9b25a", "boots": "c0603c", "hair": "5a3a2a"}),
        "lass": S("adult", True, "bob", "shirt", "skirt", {"jacket": "f4efe4", "skirt": "c8486a", "hair": "8a4a2a", "boots": "5a3a2a", "accent": "c8486a"}, ["ribbon"], socks=True),
        "schoolkid": S("kid", False, "short", "jacket", "shorts", {"jacket": "2f4a86", "shirt": "ffffff", "pants": "4a4a5e", "hair": "2f2a3c", "accent": "d8453c"}, ["randoseru"], socks=True, x2=1),
        "schoolkid_f": S("kid", True, "pigtails", "jacket", "skirt", {"jacket": "2f4a86", "shirt": "ffffff", "skirt": "4a4a5e", "hair": "6a3a2a", "accent": "d8453c"}, ["randoseru", "tie"], socks=True),
        "preschooler": S("kid", True, "pigtails", "dress", "skirt", {"jacket": "f6d44a", "hair": "5a3a2a", "hat": "f6d44a", "pack": "e0503c", "accent": "ffffff"}, ["randoseru", "yellowcap"]),
        "ace_m": S("adult", False, "spiky", "jacket", "pants", {"jacket": "24283c", "shirt": "e0503c", "accent": "e8c25a", "pants": "e8e8f0", "hair": "c8c8d8", "cape": "b83248", "boots": "24283c"}, ["cape"], belt=True),
        "ace_f": S("adult", True, "ponytail", "jacket", "shorts", {"jacket": "f4f4f8", "shirt": "24283c", "accent": "3fb0c8", "pants": "24283c", "hair": "c8486a", "cape": "3f70c0", "boots": "3f70c0"}, ["cape"], socks=True, belt=True),
        "lady": S("adult", True, "long", "dress", "longskirt", {"jacket": "f4d8ec", "skirt": "f4d8ec", "hair": "e8c24a", "hat": "ffffff", "accent": "c8486a"}, ["sunhat", "parasol"], hem=True),
        "gentleman": S("adult", False, "short", "coat", "pants", {"coat": "3a3448", "shirt": "f4efe4", "pants": "3a3448", "hair": "9a9aaa", "hat": "24202e", "accent": "c8486a", "boots": "1c1824"}, ["tophat", "tie"], mustache=True),
        "hiker": S("adult", False, "short", "shirt", "shorts", {"jacket": "a8643c", "pants": "5a6a40", "hair": "6a4a2a", "beard": "6a4a2a", "hat": "8a7a4a", "pack": "4e7a4a", "boots": "4a3020"}, ["bushhat", "bigpack"], beard=True, belt=True, socks=True),
        "fisher": S("adult", False, "short", "vest", "pants", {"jacket": "8ab0c8", "vest": "f08a2e", "pants": "4a5a6a", "hat": "d9c890", "hair": "3a2a22", "boots": "2f5a44", "cane": "8d5c34"}, ["bushhat", "rod"]),
        "fisher_f": S("adult", True, "ponytail", "vest", "pants", {"jacket": "f4efe4", "vest": "f08a2e", "pants": "3a5a7a", "hat": "5a8a6a", "hair": "6a3a2a", "boots": "2f5a44"}, ["bushhat", "rod"]),
        "bug_catcher": S("kid", False, "cap", "shirt", "shorts", {"hat": "e8c860", "jacket": "f4f4ec", "pants": "4e8c46", "hair": "3a2a22", "boots": "6a4a30"}, ["net"], socks=True),
        "camper": S("adult", False, "cap", "shirt", "shorts", {"hat": "4e7a4a", "jacket": "b8a870", "pants": "6a5a3a", "scarf": "e0503c", "hair": "7a4a2c"}, pack=True, socks=True, scarf=True),
        "picnicker": S("adult", True, "braids", "shirt", "shorts", {"jacket": "c8c080", "pants": "7a6a46", "scarf": "3f9a5b", "hat": "3f9a5b", "hair": "c07a3a"}, ["bushhat"], pack=True, socks=True, scarf=True),
        "swimmer_m": S("adult", False, "short", "shirt", "shorts", dict(swim, jacket="f0c9a4", pants="2f6ab0", hair="2f2a3c", hat="2f6ab0"), ["goggles"], bare=True),
        "swimmer_f": S("adult", True, "short", "shirt", "shorts", dict(swim, jacket="e0487a", pants="e0487a", hat="ffffff", hair="8a4a2a"), ["swimcap", "goggles"], bare=True),
        "cyclist": S("adult", False, "short", "jacket", "shorts", {"jacket": "35b07a", "shirt": "ffffff", "accent": "ffffff", "pants": "24283c", "hat": "f6d44a", "hair": "3a2a22", "boots": "e0503c"}, ["helmet"]),
        "roughneck": S("adult", False, "spiky", "vest", "pants", {"jacket": "2a2630", "vest": "3a3442", "pants": "3a4a6a", "hair": "d8453c", "boots": "1c1824", "accent": "c2c2ce"}, ["shades", "studs"], belt=True),
        "scientist": S("adult", False, "wild", "coat", "pants", {"coat": "f6f6fa", "shirt": "6ab0d8", "pants": "4a4a5e", "hair": "6a5a4a", "boots": "3a2a2a"}, glasses=True),
        "officer": S("adult", False, "short", "jacket", "pants", {"jacket": "2f4a86", "shirt": "8ab0e0", "accent": "e8c25a", "pants": "24305a", "hat": "2f4a86", "hair": "3a2a22", "boots": "1c1824"}, ["officercap"], belt=True),
        "black_belt": S("adult", False, "short", "shirt", "pants", {"jacket": "f4f4ec", "pants": "f4f4ec", "hair": "24202e", "belt": "24202e", "boots": "f0c9a4", "skin": "e1ab7e", "accent": "d8453c"}, ["gi"]),
        "worker_f": S("adult", True, "helmet", "vest", "pants", {"hat": "f2b72e", "hair": "8a3f2a", "jacket": "d9d9e2", "vest": "f08a2e", "pants": "4a5a6a"}, ["tail"], belt=True),
        "chef": S("adult", False, "short", "coat", "pants", {"coat": "fdfdfd", "shirt": "fdfdfd", "pants": "4a4a5e", "hair": "3a2a22", "hat": "fdfdfd", "scarf": "d8453c"}, ["chefhat"], mustache=True, scarf=True),
        "waiter": S("adult", False, "short", "vest", "pants", {"jacket": "f4f4f8", "vest": "24202e", "pants": "24202e", "hair": "6a3a2a", "accent": "d8453c"}, ["tie", "tray"]),
        "hex_maniac": S("adult", True, "long", "dress", "longskirt", {"jacket": "4a2e66", "skirt": "4a2e66", "hair": "24202e", "hat": "34204a", "accent": "8ae0a0"}, ["witchhat"], hem=True),
        "channeler": S("adult", True, "bun", "shawl", "longskirt", {"jacket": "e8e4f4", "shawl": "6a5a9a", "skirt": "e8e4f4", "hair": "b8b0d0", "accent": "8ad0e8"}, ["gem"]),
        "psychic": S("adult", False, "bob", "coat", "pants", {"coat": "7a4aa8", "shirt": "f0e3c2", "pants": "34204a", "hair": "3a2e66", "accent": "f6d44a"}, ["gem"]),
        "veteran": S("old", False, "short", "coat", "pants", {"coat": "6a4a30", "shirt": "d9c890", "pants": "3a3a48", "hair": "c8c8d4", "beard": "c8c8d4", "scarf": "a83240"}, beard=True, scarf=True, belt=True),
        "veteran_f": S("old", True, "bun", "coat", "pants", {"coat": "2f5a5a", "shirt": "f0e3c2", "pants": "3a3a48", "hair": "c8c8d4", "scarf": "e8a33a"}, scarf=True, glasses=True),
        "bird_keeper": S("adult", False, "spiky", "vest", "shorts", {"jacket": "bfe0f0", "vest": "4a86c8", "pants": "f4efe4", "hair": "3a8a6a", "accent": "f6d44a"}, ["whistle", "feather"]),
        "painter": S("adult", True, "bob", "apron", "skirt", {"jacket": "e8d8b0", "apron": "8ab0a0", "skirt": "6a4a8a", "hair": "c8486a", "hat": "b83248"}, ["beret", "palette"]),
        "musician": S("adult", False, "long", "vest", "pants", {"jacket": "e8b83a", "vest": "6a3a5a", "pants": "3a4a6a", "hair": "6a3a2a", "hat": "24283c", "cane": "3a2a22", "pack": "c0703c"}, ["beret", "guitar"]),
        "grunt_m": S("adult", False, "short", "shirt", "pants", {"jacket": "c4c8d8", "pants": "4a4e68", "hair": "3fb8b0", "boots": "24283c", "belt": "24283c", "accent": "f6d44a"}, ["emblem"], belt=True),
        "grunt_f": S("adult", True, "bob", "shirt", "skirt", {"jacket": "c4c8d8", "skirt": "4a4e68", "hair": "3fb8b0", "boots": "24283c", "belt": "24283c", "accent": "f6d44a"}, ["emblem"], belt=True),
        "commander_venus": S("adult", True, "spiky", "coat", "skirt", {"coat": "e4e6f0", "shirt": "b83248", "skirt": "34384e", "hair": "d8453c", "accent": "f6d44a", "boots": "34384e"}, ["emblem", "tail"], belt=True),
        "commander_ceres": S("adult", True, "bun", "coat", "pants", {"coat": "34384e", "shirt": "c4c8d8", "pants": "e4e6f0", "hair": "8a5ab0", "accent": "f6d44a", "boots": "24283c"}, ["emblem"], glasses=True),
        "clown": S("adult", False, "wild", "shirt", "pants", {"jacket": "f6d44a", "pants": "3f70c0", "hair": "e0503c", "boots": "d8453c", "accent": "d8453c", "skin": "fbeee4"}, ["clown"]),
        "pokemaniac": S("adult", False, "short", "shirt", "pants", {"jacket": "5aa469", "pants": "3f7a4a", "hair": "3a2a22", "hat": "5aa469", "accent": "f4f0c0", "boots": "3f7a4a"}, ["monsterhood"], glasses=True),
        "cosplayer": S("adult", True, "bob", "dress", "skirt", {"jacket": "8a70d0", "skirt": "8a70d0", "hair": "f08ab0", "hat": "8a70d0", "accent": "fbd9e8", "boots": "6a50a8"}, ["monsterhood"], hem=True),
    }


def extras(sp, spec, g, d):
    """Accesorios por encima del cuerpo. `d` es down, up o left (derecha es el espejo)."""
    x = spec.get("x", [])
    top = max(1, int(g.hcy - 5.4))
    ty, th = g.ty, g.th
    side = d == "left"
    brim = int(g.hcy - 1.5)

    def vline(cx, y0, y1, m):
        for y in range(y0, min(y1, 23)):
            sp.px(cx, y, m)

    if "cape" in x:
        if d == "up":
            sp.rect(g.x0 - 1, ty, g.tw + 2, th + 4, "cape")
        elif side:
            sp.rect(10, ty, 3, th + 4, "cape")
        else:
            vline(g.x0 - 3, ty, ty + th + 3, "cape")
            vline(g.x0 + g.tw + 2, ty, ty + th + 3, "cape")
    if "bigpack" in x:
        if d == "up":
            sp.rect(2, ty - 1, 12, th + 2, "pack")
            sp.rect(2, ty - 2, 12, 2, "accent")
        elif side:
            sp.rect(10, ty - 1, 5, th + 1, "pack")
            sp.rect(10, ty - 2, 5, 2, "accent")
        else:
            for cx in (g.x0, g.x0 + g.tw - 1):
                vline(cx, ty, ty + th - 1, "pack")
            sp.rect(1, ty - 1, 2, 5, "pack")
            sp.rect(13, ty - 1, 2, 5, "pack")
    if "randoseru" in x and d != "down":
        sp.rect(4 if d == "up" else 10, ty, 8 if d == "up" else 4, th, "pack")
    if "yellowcap" in x or "swimcap" in x:
        sp.rect(3, top, 10, 3, "hat")
    if "bushhat" in x:
        sp.rect(4, top - 1, 8, 3, "hat")
        sp.rect(1, top + 2, 14, 1, "hat")
    if "sunhat" in x:
        sp.rect(4, top - 1, 8, 3, "hat")
        sp.rect(4, top + 1, 8, 1, "accent")
        sp.rect(0, top + 2, 16, 1, "hat")
    if "tophat" in x:
        sp.rect(4, 0, 8, 4, "hat")
        sp.rect(4, 2, 8, 1, "accent")
        sp.rect(2, 4, 12, 1, "hat")
    if "officercap" in x:
        sp.rect(3, top - 1, 10, 3, "hat")
        sp.rect(2 if not side else 1, top + 2, 12, 1, "boots")
        if d != "up":
            sp.rect(7 if d == "down" else 4, top, 2, 2, "accent")
    if "chefhat" in x:
        sp.rect(3, 0, 10, 2, "hat")
        sp.rect(4, 2, 8, 3, "hat")
    if "witchhat" in x:
        for i, w in enumerate((2, 4, 6, 8)):
            sp.rect(8 - w // 2 + (1 if i == 0 else 0), i, w, 1, "hat")
        sp.rect(1, 4, 14, 1, "hat")
        sp.rect(4, 3, 8, 1, "accent")
    if "beret" in x:
        sp.rect(3, top, 10, 2, "hat")
        sp.rect(5, top - 1, 7, 1, "hat")
        sp.px(11 if not side else 12, max(0, top - 2), "hat")
    if "helmet" in x:
        sp.rect(3, top - 1, 10, 4, "hat")
        sp.rect(2, top + 1, 12, 2, "hat")
        sp.rect(7, top - 1, 2, 3, "accent")
    if "monsterhood" in x:
        # capucha de un monstruo inventado: orejas puntiagudas, ojos y colmillos
        sp.rect(2, top - 1, 12, 4, "hat")
        for cx in (2, 3, 12, 13):
            sp.px(cx, max(0, top - 2), "hat")
        sp.px(2, max(0, top - 3), "hat")
        sp.px(13, max(0, top - 3), "hat")
        vline(2, top + 3, ty, "hat")
        vline(13, top + 3, ty, "hat")
        if d == "down":
            for cx in (5, 10):
                sp.px(cx, top, "eye")
            for cx in (4, 6, 9, 11):
                sp.px(cx, top + 2, "accent")
        if d != "down":
            sp.rect(11 if side else 7, ty + th - 1, 3 if side else 2, 4, "hat")
    if "goggles" in x and d != "up":
        y = int(g.hcy - 1.5)
        if d == "down":
            sp.rect(3, y, 10, 1, "glass")
            sp.rect(4, y, 3, 2, "accent")
            sp.rect(9, y, 3, 2, "accent")
        else:
            sp.rect(2, y, 9, 1, "glass")
            sp.rect(3, y, 3, 2, "accent")
    if "shades" in x and d != "up":
        y = int(g.hcy + 1.5)
        sp.rect(4 if d == "down" else 3, y, 8 if d == "down" else 4, 1, "glass")
    if "ribbon" in x:
        sp.rect(11 if not side else 9, top, 3, 2, "accent")
    if "tail" in x and d != "down":
        sp.rect(7 if d == "up" else 11, ty - 3, 2 if d == "up" else 3, 6, "hair")
    if "feather" in x:
        vline(12, max(0, top - 2), top + 2, "accent")
    if d == "down":
        if "tie" in x:
            vline(7, ty + 1, ty + th - 1, "accent")
            vline(8, ty + 1, ty + th - 1, "accent")
        if "whistle" in x:
            sp.px(6, ty + 1, "boots")
            sp.px(7, ty + 2, "accent")
            sp.px(8, ty + 2, "accent")
        if "gi" in x:
            for i in range(3):
                sp.px(6 + i, ty + i, "belt")
                sp.px(10 - i, ty + i, "belt")
            sp.rect(g.x0, ty + th - 1, g.tw, 1, "belt")
            vline(7, ty + th, ty + th + 2, "belt")
        if "emblem" in x:
            sp.rect(7, ty + 2, 2, 2, "accent")
        if "studs" in x:
            for cx in (g.x0, g.x0 + g.tw - 1):
                sp.px(cx, ty + 1, "accent")
        if "gem" in x:
            sp.rect(7, ty, 2, 2, "accent")
            sp.rect(7, top + 2, 2, 1, "accent")
        if "clown" in x:
            sp.rect(7, int(g.hcy + 2.5), 2, 1, "accent")
            for yy in (ty + 1, ty + 3):
                sp.rect(7, yy, 2, 1, "accent")
    # siluetas propias
    if "randoseru" in x and d == "down" and spec["female"] is False:
        vline(g.x0 - 3, ty + 1, ty + th - 1, "pack")
        vline(g.x0 + g.tw + 2, ty + 1, ty + th - 1, "pack")
    if "emblem" in x:
        # hombreras del uniforme
        for cx in ((g.x0 - 3, g.x0 + g.tw + 2) if not side else (10,)):
            sp.rect(cx, ty, 1, 2, "accent")
    if "goggles" in x and "swimcap" not in x:
        sp.px(2, int(g.hcy - 1.5), "accent")
        sp.px(13, int(g.hcy - 1.5), "accent")
        sp.rect(1, int(g.hcy - 1.5), 1, 2, "accent")
        sp.rect(14, int(g.hcy - 1.5), 1, 2, "accent")
    if "gi" in x:
        # cinta en la frente con las puntas sueltas
        sp.rect(3, brim, 10, 1, "accent")
        sp.rect(14 if not side else 12, brim, 2, 1, "accent")
        sp.px(15 if not side else 14, brim + 1, "accent")
    hand = ty + 4
    if "rod" in x:
        cx = 3 if side else 15
        vline(cx, 1, hand + 3, "cane")
        sp.px(cx - 1, 1, "cane")
        vline(cx - 2, 2, 6, "glass")
    if "net" in x:
        cx = 2 if side else 14
        vline(cx, ty - 2, hand + 3, "cane")
        for dx, dy in ((-1, -6), (0, -6), (1, -5), (1, -4), (0, -3), (-1, -3), (-2, -4), (-2, -5)):
            sp.px(min(15, max(0, cx + dx)), ty + dy, "sock")
    if "parasol" in x:
        cx = 2 if side else 14
        vline(cx, ty - 3, hand + 1, "cane")
        sp.rect(cx - 2, ty - 4, 4, 1, "accent")
        sp.rect(cx - 1, ty - 5, 2, 1, "accent")
    if "guitar" in x:
        if d == "up":
            sp.rect(6, ty + 1, 5, 5, "pack")
            vline(10, ty - 3, ty + 1, "cane")
        else:
            gx = 5 if side else 6
            sp.rect(gx, ty + 2, 5, 4, "pack")
            sp.px(gx + 2, ty + 3, "glass")
            for i in range(4):
                sp.px(gx + 5 + i, ty + 2 - i, "cane")
    if "palette" in x and d != "up":
        px0 = 2 if side else 11
        sp.rect(px0, hand - 1, 4, 3, "cane")
        for i, m in enumerate(("accent", "apron", "skirt")):
            sp.px(px0 + i, hand - 1 + (i % 2), m)
    if "tray" in x and d != "up":
        px0 = 0 if side else 11
        sp.rect(px0, hand - 1, 5, 1, "boots")
        sp.rect(px0 + 1, hand - 3, 2, 2, "accent")
