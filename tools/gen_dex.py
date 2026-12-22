"""gen_dex: genera scripts/battle/dex_data.gd con DATOS REALES de Pokemon (tipos, estadisticas base,
ataques de subida de nivel, tabla de tipos) a partir de los CSV publicos de PokeAPI en GitHub.

Uso (desde la raiz del proyecto):   python3 tools/gen_dex.py [--cache CARPETA]

- Si no existe la carpeta de cache, descarga los CSV de
  https://github.com/PokeAPI/pokeapi/tree/master/data/v2/csv (hacen falta ~12 MB en total).
- Los ataques de cada especie son los de la version Pokemon Platino (version_group 9),
  solo por subida de nivel y hasta el nivel MAX_LEVEL.
- Los valores de potencia, precision y tabla de tipos son los actuales (con tipo Hada).

Para anadir especies: agregalas a SPECIES (identificador de PokeAPI, en ingles y minusculas) y vuelve a ejecutar.
NO edites a mano scripts/battle/dex_data.gd: se sobrescribe.
"""
import argparse
import csv
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "scripts", "battle", "dex_data.gd")
BASE_URL = "https://raw.githubusercontent.com/PokeAPI/pokeapi/master/data/v2/csv/"

# Especies de la historia (orden = orden de la Pokedex nacional dentro de cada grupo).
SPECIES = [
    "bulbasaur", "charmander", "squirtle",
    "chikorita", "cyndaquil", "totodile",
    "treecko", "torchic", "mudkip",
    "turtwig", "chimchar", "piplup",
    "starly", "bidoof",
]
MAX_LEVEL = 10
VERSION_GROUP = 9          # Pokemon Platino
LANG_ES = "7"
FILES = ["pokemon", "pokemon_species_names", "pokemon_types", "types", "type_names", "type_efficacy",
         "pokemon_stats", "pokemon_moves", "moves", "move_names", "move_meta", "move_meta_stat_changes"]
STAT_KEYS = {"1": "hp", "2": "atk", "3": "def", "4": "spa", "5": "spd", "6": "spe"}
BATTLE_STATS = {"2", "3", "4", "5", "6"}
TARGETS = {"10": "foe", "11": "all_foes", "9": "all_others", "7": "self"}
CLASSES = {"1": "status", "2": "physical", "3": "special"}


def load(cache, name):
    path = os.path.join(cache, name + ".csv")
    if not os.path.exists(path):
        os.makedirs(cache, exist_ok=True)
        print("descargando", name + ".csv ...")
        urllib.request.urlretrieve(BASE_URL + name + ".csv", path)
    with open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def gd(v):
    """Valor de Python -> literal de GDScript."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(gd(x) for x in v) + "]"
    if isinstance(v, dict):
        return "{" + ", ".join("%s: %s" % (gd(k), gd(x)) for k, x in v.items()) + "}"
    raise TypeError(v)


def ident(s):
    return s.replace("-", "_")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default=os.path.join(HERE, "_dexcache"))
    args = ap.parse_args()
    t = {n: load(args.cache, n) for n in FILES}

    # --- tipos (los 18 normales: id <= 18)
    type_rows = [r for r in t["types"] if int(r["id"]) <= 18]
    type_id = {r["id"]: ident(r["identifier"]) for r in type_rows}
    type_order = [type_id[r["id"]] for r in sorted(type_rows, key=lambda r: int(r["id"]))]
    type_es = {}
    for r in t["type_names"]:
        if r["local_language_id"] == LANG_ES and r["type_id"] in type_id:
            type_es[type_id[r["type_id"]]] = r["name"]
    chart = {name: {} for name in type_order}
    for r in t["type_efficacy"]:
        a, d = r["damage_type_id"], r["target_type_id"]
        if a in type_id and d in type_id and r["damage_factor"] != "100":
            chart[type_id[a]][type_id[d]] = int(r["damage_factor"]) / 100.0

    # --- especies
    poke = {r["identifier"]: r for r in t["pokemon"]}
    es_name = {r["pokemon_species_id"]: r["name"] for r in t["pokemon_species_names"] if r["local_language_id"] == LANG_ES}
    types_of = {}
    for r in sorted(t["pokemon_types"], key=lambda r: (int(r["pokemon_id"]), int(r["slot"]))):
        types_of.setdefault(r["pokemon_id"], []).append(type_id[r["type_id"]])
    stats_of = {}
    for r in t["pokemon_stats"]:
        stats_of.setdefault(r["pokemon_id"], {})[STAT_KEYS[r["stat_id"]]] = int(r["base_stat"])
    moves_by_id = {r["id"]: r for r in t["moves"]}
    move_name = {r["move_id"]: r["name"] for r in t["move_names"] if r["local_language_id"] == LANG_ES}
    meta = {r["move_id"]: r for r in t["move_meta"]}
    stat_changes = {}
    for r in t["move_meta_stat_changes"]:
        stat_changes.setdefault(r["move_id"], []).append((r["stat_id"], int(r["change"])))

    species_out = {}
    used_moves = []
    for sid in SPECIES:
        if sid not in poke:
            sys.exit("Especie desconocida en PokeAPI: " + sid)
        p = poke[sid]
        pid = p["id"]
        learn = []
        for r in t["pokemon_moves"]:
            if r["pokemon_id"] == pid and r["version_group_id"] == str(VERSION_GROUP) and r["pokemon_move_method_id"] == "1":
                lvl = int(r["level"])
                if lvl <= MAX_LEVEL:
                    learn.append((lvl, int(r["order"] or 0), r["move_id"]))
        learn.sort()
        ls = []
        for lvl, _, mid in learn:
            mident = ident(moves_by_id[mid]["identifier"])
            ls.append([max(1, lvl), mident])
            if mid not in used_moves:
                used_moves.append(mid)
        species_out[ident(sid)] = {
            "dex": int(p["species_id"]),
            "name": es_name[p["species_id"]],
            "types": types_of[pid],
            "base": {k: stats_of[pid][k] for k in ("hp", "atk", "def", "spa", "spd", "spe")},
            "learnset": ls,
        }

    # --- ataques usados
    moves_out = {}
    for mid in used_moves:
        m = moves_by_id[mid]
        mt = meta.get(mid, {})
        cls = CLASSES[m["damage_class_id"]]
        target = TARGETS.get(m["target_id"], "other")
        changes = stat_changes.get(mid, [])
        stat = [[STAT_KEYS[s], c] for s, c in changes if s in BATTLE_STATS]
        implemented = False
        note = ""
        cat = mt.get("meta_category_id", "")
        if target == "other":
            note = "objetivo no soportado todavia"
        elif cls in ("physical", "special"):
            plain = (cat == "0" and m["effect_id"] in ("1", "104") and mt.get("crit_rate", "0") == "0"
                     and not mt.get("min_hits") and mt.get("flinch_chance", "0") == "0"
                     and mt.get("drain", "0") == "0" and not changes)
            implemented = plain
            if not plain:
                note = "efecto secundario pendiente"
        else:
            ok = (cat == "2" and changes and all(s in BATTLE_STATS for s, _ in changes) and m["target_id"] in ("7", "10", "11"))
            implemented = bool(ok)
            if not ok:
                note = "efecto de estado pendiente"
        moves_out[ident(m["identifier"])] = {
            "name": move_name[mid],
            "type": type_id[m["type_id"]],
            "category": cls,
            "power": int(m["power"] or 0),
            "acc": int(m["accuracy"] or 0),       # 0 = no falla nunca
            "prio": int(m["priority"] or 0),
            "target": target,
            "pp": int(m["pp"] or 0),
            "stat": stat,
            "implemented": implemented,
            "note": note,
        }

    # --- escritura
    lines = []
    lines.append("class_name DexData")
    lines.append("extends RefCounted")
    lines.append("## GENERADO por tools/gen_dex.py a partir de los CSV de PokeAPI (Pokemon Platino, ataques por nivel hasta Nv. %d)." % MAX_LEVEL)
    lines.append("## NO editar a mano: se sobrescribe. Para anadir especies, editar SPECIES en tools/gen_dex.py.")
    lines.append("")
    lines.append("const MAX_LEVEL := %d" % MAX_LEVEL)
    lines.append("const TYPES := %s" % gd(type_order))
    lines.append("")
    lines.append("const TYPE_NAMES := {")
    for k in type_order:
        lines.append("\t%s: %s," % (gd(k), gd(type_es[k])))
    lines.append("}")
    lines.append("")
    lines.append("## Multiplicadores de dano atacante -> defensor. Lo que no aparece vale 1.0.")
    lines.append("const TYPE_CHART := {")
    for k in type_order:
        lines.append("\t%s: %s," % (gd(k), gd(chart[k])))
    lines.append("}")
    lines.append("")
    lines.append("## category: physical | special | status. acc 0 = no falla. target: foe | all_foes | all_others | self.")
    lines.append("## stat: [[estadistica, cambio], ...] (se aplica al objetivo, o al usuario si target = self).")
    lines.append("## implemented = false: el motor de combate todavia no soporta su efecto; no se ofrece en combate.")
    lines.append("const MOVES := {")
    for k, v in moves_out.items():
        lines.append("\t%s: %s," % (gd(k), gd(v)))
    lines.append("}")
    lines.append("")
    lines.append("## base: hp, atk, def, spa, spd, spe. learnset: [[nivel, ataque], ...].")
    lines.append("const SPECIES := {")
    for k, v in species_out.items():
        lines.append("\t%s: %s," % (gd(k), gd(v)))
    lines.append("}")
    lines.append("")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print("escrito", OUT)
    print("especies:", ", ".join("%s(%s)" % (k, "/".join(v["types"])) for k, v in species_out.items()))
    for k, v in moves_out.items():
        print("  mov %-12s %-9s %-8s pot %-3d prec %-3d prio %d %-10s %s %s" % (
            k, v["type"], v["category"], v["power"], v["acc"], v["prio"], v["target"],
            "OK" if v["implemented"] else "PENDIENTE", v["stat"] or v["note"]))


if __name__ == "__main__":
    main()
