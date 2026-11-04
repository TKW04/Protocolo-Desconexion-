"""Catalogo de objetos y recursos por mundo de los niveles (2026-10-22, paso 2 de
docs/propuesta-mundo-2.md §8).

- load_catalog(root, world): data/world<N>_objects.json. Desde el Mundo 2, los tipos
  genericos del Mundo 1 (cargador, punto de sincronizacion, pared con glitch,
  vortices, recogidas...) mas los del mundo: se unen los `types` (gana el del mundo)
  y las demas secciones del mundo se anaden o sustituyen a las del Mundo 1. Desde el
  Mundo 3, tambien los de los mundos intermedios (1, 2, 3: gana el mas alto).
- load_level_catalog(root, level): el del mundo del nivel; en Kernel y Raiz (lap >= 2) el de
  todos los mundos unidos (catalog_world; paso 4 de docs/propuesta-kernel.md).
- tileset_json(root, world) y background_res(root, world): el tileset y el fondo del
  mundo; si aun no existen (el arte del Mundo 2 es el paso 10), los del Mundo 1 como
  PROVISIONALES.

La usan tools/build_level.py, tools/validate_level_schema.py y tools/validate_level.py.
"""
import copy
import json
import os

BASE_WORLD = 1


def _load(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def catalog_path(root, world):
    return os.path.join(root, "data", "world%d_objects.json" % int(world))


def load_catalog(root, world):
    """Catalogo del mundo `world`: los tipos del Mundo 1 debajo desde el Mundo 2 y, desde el
    Mundo 3 (2026-10-26, paso 0 de docs/propuesta-mundo-3.md §8), tambien los de los mundos
    intermedios (1, luego 2, luego 3...; gana el del mundo mas alto). Las demas secciones se
    anaden o sustituyen en el mismo orden. Sin catalogo propio, el del Mundo 1.
    Lanza OSError / ValueError si falta o no se puede leer el del Mundo 1."""
    world = int(world)
    base = _load(catalog_path(root, BASE_WORLD))
    if world == BASE_WORLD or not os.path.exists(catalog_path(root, world)):
        return base
    merged = copy.deepcopy(base)
    for layer in range(BASE_WORLD + 1, world + 1):
        if not os.path.exists(catalog_path(root, layer)):
            continue
        own = _load(catalog_path(root, layer))
        for key, value in own.items():
            if key == "types":
                merged.setdefault("types", {}).update(copy.deepcopy(value))
            else:
                merged[key] = copy.deepcopy(value)
    return merged


# Mundo mas alto con catalogo (La Nube).
MAX_WORLD = 6


def catalog_world(level):
    """Mundo del catalogo de un nivel: el suyo en Caché; en otra vuelta (lap >= 2; paso 4 de
    docs/propuesta-kernel.md, 2026-11-04) el de todos los mundos unidos (MAX_WORLD), porque los
    componentes de Kernel usan piezas de mundos posteriores (persiana del M5 en el 1-2k...)."""
    lap = level.get("lap", 1)
    if isinstance(lap, int) and not isinstance(lap, bool) and lap >= 2:
        return MAX_WORLD
    return int(level.get("world", 1))


def load_level_catalog(root, level):
    """Catalogo de objetos del nivel `level` (load_catalog con catalog_world)."""
    return load_catalog(root, catalog_world(level))


def tileset_json(root, world):
    path = os.path.join(root, "data", "tileset_mundo%d.json" % int(world))
    if os.path.exists(path):
        return path
    return os.path.join(root, "data", "tileset_mundo%d.json" % BASE_WORLD)


def background_res(root, world):
    res = "res://scenes/levels/world%d_background.tscn" % int(world)
    if os.path.exists(os.path.join(root, res[len("res://"):])):
        return res
    return "res://scenes/levels/world%d_background.tscn" % BASE_WORLD
