#!/usr/bin/env python3
"""Tileset del Mundo 6 «La Nube» por script (segunda parte del paso 7 de docs/propuesta-mundo-6.md §11 y §9.1).

Mismas piezas, mascaras y coordenadas de atlas que el del Mundo 1 (tools/gen_tileset_mundo1.py: el generador de
niveles y el TileSet usan las mismas reglas), repintadas con la paleta B «Cielo de servidor» (decidida por el
usuario el 2026-11-03): bloque de servidor en gris_jugable con juntas nube_noche, laterales y banda del canto en
gris_torre, el brillo del canto en plata_clara (1-2 px: la plata solo como filo, lejos del cuerpo de lo jugable),
la banda de una via «bandeja de servidor» en gris_torre con su LED azul_cable, pinchos con el rojo de dano
reservado y el decorado del fondo en los grises azulados del cielo. El cian de Isak y la esfera de Eco contrastan
>= 3:1 con el cuerpo de los bloques (lo mide tools/validate_world6_tiles.py).

Escribe assets/sprites/tiles/mundo6_tileset.png y data/tileset_mundo6.json (mismo formato que
data/tileset_mundo1.json, con su atlas, su TileSet res://assets/tilesets/mundo6.tres y su paleta). El TileSet se
construye con Godot: $GODOT --headless --path . -s tools/build_tileset_mundo1.gd -- --map res://data/tileset_mundo6.json
(tools/level_catalog.py usa data/tileset_mundo6.json para los niveles con "world": 6).

Uso: python3 -I tools/gen_world6_tiles.py [--check]   (--check: 1 si el atlas o el JSON no estan al dia)
"""
import json
import os
import site
import sys

sys.path.append(site.getusersitepackages())
TOOLS = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
from PIL import Image  # noqa: E402
import gen_tileset_mundo1 as t1  # noqa: E402
import gen_world5_objects as obj5  # noqa: E402  (binarize)
import gen_world6_objects as obj  # noqa: E402

ATLAS_REL = os.path.join("assets", "sprites", "tiles", "mundo6_tileset.png")
MAP_REL = os.path.join("data", "tileset_mundo6.json")
GPL_RES = "res://assets/palettes/mundo6_provisional.gpl"

## Color del Mundo 1 que pinta cada pieza del tileset -> color del Mundo 6 (por nombre).
REMAP = {
    "tile_base": "gris_jugable",      # cuerpo del bloque: chapa del servidor
    "tile_sombra": "nube_noche",      # juntas, remaches y sombra
    "tile_luz": "gris_torre",         # banda del canto y laterales (bandeja)
    "borde_luz": "plata_clara",       # filo de plata arriba (1-2 px)
    "banner_gris": "gris_torre",      # base de los pinchos
    "banner_blanco": "azul_cable",    # LED de la bandeja de una via
    "alerta": "alerta",               # pinchos: rojo de dano (reservado)
    "alerta_sombra": "alerta_sombra",
    "cielo": "cielo_fondo",           # decorado del fondo
    "fondo_medio": "cielo_medio",
    "resplandor": "azul_sombra",
}


def build():
    saved = dict(t1.P)
    t1.P.clear()
    t1.P.update({k: obj.P[v] for k, v in REMAP.items()})
    try:
        atlas, entries = t1.build()
    finally:
        t1.P.clear()
        t1.P.update(saved)
    return obj5.binarize(atlas), entries


def map_data(entries):
    path = os.path.join(REPO, "data", "tileset_mundo1.json")
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
    data["_notes"] = ("Tileset del Mundo 6 (generado por tools/gen_world6_tiles.py; no editar a mano). Mismas reglas, "
                      "mascaras y coordenadas de atlas que data/tileset_mundo1.json (ver sus _notes), con el atlas "
                      "assets/sprites/tiles/mundo6_tileset.png en la paleta B del Mundo 6 y el TileSet "
                      "res://assets/tilesets/mundo6.tres (tools/build_tileset_mundo1.gd -- --map "
                      "res://data/tileset_mundo6.json).")
    data["atlas_png"] = "res://" + ATLAS_REL
    data["tileset"] = "res://assets/tilesets/mundo6.tres"
    data["palette"] = GPL_RES
    if [e["atlas"] for e in data["tiles"]] != [e["atlas"] for e in entries]:
        raise SystemExit("gen_world6_tiles: data/tileset_mundo1.json no coincide con tools/gen_tileset_mundo1.py")
    return data


def map_text(entries):
    return json.dumps(map_data(entries), indent="\t", ensure_ascii=False) + "\n"


def main(argv):
    atlas, entries = build()
    text = map_text(entries)
    atlas_path, map_path = os.path.join(REPO, ATLAS_REL), os.path.join(REPO, MAP_REL)
    if "--check" in argv:
        errors = []
        if not os.path.exists(atlas_path) or Image.open(atlas_path).convert("RGBA").tobytes() != atlas.tobytes():
            errors.append("%s no esta al dia" % ATLAS_REL)
        if not os.path.exists(map_path) or open(map_path, encoding="utf-8").read() != text:
            errors.append("%s no esta al dia" % MAP_REL)
        for error in errors:
            print("gen_world6_tiles: %s (python3 -I tools/gen_world6_tiles.py)" % error, file=sys.stderr)
        return 1 if errors else 0
    atlas.save(atlas_path, optimize=True)
    with open(map_path, "w", encoding="utf-8") as fh:
        fh.write(text)
    print(ATLAS_REL)
    print(MAP_REL)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
