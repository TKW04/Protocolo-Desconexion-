#!/usr/bin/env python3
"""Generador de la escena de Godot de un nivel desde data/levels/<id>.json (paso 15).

Escribe scenes/levels/<id>.tscn como texto (sin abrir Godot), asi que es
reproducible: el mismo JSON produce byte a byte el mismo .tscn (las pruebas lo
comprueban con un hash). No hay que editar la escena a mano: se regenera.

Contenido de la escena (raiz GeneratedLevel, scripts/levels/generated_level.gd):
  - Background: scenes/levels/world<N>_background.tscn.
  - Tiles: TileMapLayer con el TileSet del mundo (data/tileset_mundo<N>.json):
    '#' solido con auto-tile por vecinos (las celdas de glitch_wall cuentan como
    solidas para los bordes), '-' una via, '^' pinchos (solo dibujo).
  - Hazards: un Area2D (scripts/levels/spike_hazard.gd) por tramo horizontal de
    '^', forma y capas de data/hazards.json.
  - Burbujas del Mundo 4 (chat_bubble, typing_bubble, autocorrect_bubble; 2026-10-28, paso 3 de
    docs/propuesta-mundo-4.md §3.1): width_tiles (y corrected_width_tiles) salen del texto
    (bubble_width: 1 tile por cada 6 caracteres, entre 1 y 8).
  - Filtros del Mundo 3 (filter_zone, 2026-10-26, paso 3 de docs/propuesta-mundo-3.md §3.2):
    los '^' dentro de un filtro (de cualquiera de sus positions) no van en Tiles sino en un
    hijo «HiddenSpikes» del filtro (TileMapLayer que el filtro dibuja a su manera) y su
    Area de dano lleva hidden_by_filter, el dano de filter_zone.spike_hidden_damage y
    knockback_direction hacia la entrada del filtro; fake_floor genera un hijo «Cover»
    (terreno sin colision, como el cover de glitch_wall).
  - HiddenPlatforms: scenes/levels/hidden_platform.tscn por cada 'h'.
  - AttentionPoints: scenes/levels/attention_point.tscn en el centro de cada 'o'.
  - Checkpoints: Marker2D Checkpoint (grupo "checkpoint") por cada C, en los
    pies de Isak (abajo-centro de la celda). La logica es del paso 16.
  - Secrets: Marker2D (grupo "secret") por cada S; los secretos con `object` son
    el propio objeto.
  - Objects: la escena del catalogo (data/world<N>_objects.json) en (x, y) * tile
    (esquina superior izquierda de la celda), con cada param asignado a su
    propiedad (`fields`); arrays de 2 numeros -> Vector2, ids -> StringName.
    exit_door y exit_terminal reciben level_id; glitch_wall recibe solid_neighbors calculado del grid.
  - Enemies: scenes/enemies/<type>.tscn en los pies (abajo-centro de la celda E);
    `params` va como metadata "params" y GeneratedLevel lo aplica tras _ready
    (patrol_range_px tambien como propiedad; params.health -> max_health, la vida
    de esa instancia, 2026-10-15).
  - Goal: Marker2D (grupo "goal") en la G (la puerta de salida la contiene). Una arena de jefe (kind
    "boss", 2026-10-21) no tiene G ni Goal.
  - Arena de jefe: objetos y enemigos con active_in_phase llevan metadata/active_in_phase (Array de
    fases); GeneratedLevel los deja inactivos al empezar y el jefe (BossBase.apply_phase_nodes) los
    activa en sus fases.
  - Isak (P, pies abajo-centro de la celda) con camera_limits = tamano del grid,
    Hud y EcoTextBox.
  - Niveles verticales (camera.vertical "tower", 2026-10-16, paso 2 de
    docs/propuesta-1-2.md §10): Isak con camera_mode = &"tower" y camera_bands
    (bandas de los tramos con y_from/y_to, en px: arriba, abajo) y el fondo con
    vertical = true. Con camera.vertical "simple" (1-1) la escena no cambia.
  - Scroll forzado (camera.vertical "autoscroll", 2026-10-22, paso 2 de
    docs/propuesta-mundo-2.md §8): Isak con camera_mode = &"autoscroll" y
    scroll_config = la seccion scroll del nivel tal cual; el fondo con vertical = true.
  - Camara por secciones (camera.vertical "sections", 2026-11-03, paso 5 de
    docs/propuesta-mundo-6.md §11): Isak con camera_mode = &"sections", camera_bands
    y scroll_config (con scroll.section); el fondo con vertical = true.
  - Mundo 2 y siguientes: catalogo con los tipos del Mundo 1 debajo y, mientras no
    exista el arte del mundo, el tileset y el fondo del Mundo 1 (tools/level_catalog.py).
  - Help: HelpSystem (scripts/levels/help_system.gd), la ayuda de Eco con Q
    (2026-10-15 (3)). Los objetos, puntos de atencion, checkpoints y enemigos con
    tipo de ayuda van en el grupo "help_target" con metadata/help_id: el help_id
    del tipo del catalogo (types.<tipo>.help_id, attention_point.help_id,
    checkpoint.help_id) o del enemigo (data/enemies/<tipo>.json); un objeto o
    enemigo del nivel lo sustituye con su propio "help_id" ("" = sin Q).

Uso:
  python3 tools/build_level.py data/levels/1-1.json        # escribe scenes/levels/1-1.tscn
  python3 tools/build_level.py --check data/levels/1-1.json  # 1 si el .tscn no esta al dia
  python3 tools/build_level.py --stdout data/levels/1-1.json
"""

import argparse
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import level_catalog  # noqa: E402

LEVEL_SCRIPT = "res://scripts/levels/generated_level.gd"
SPIKE_SCRIPT = "res://scripts/levels/spike_hazard.gd"
CHECKPOINT_SCRIPT = "res://scripts/levels/checkpoint.gd"
ISAK_SCENE = "res://scenes/player/isak.tscn"
HUD_SCENE = "res://scenes/ui/hud.tscn"
ECO_SCENE = "res://scenes/ui/eco_text_box.tscn"
POINT_SCENE = "res://scenes/levels/attention_point.tscn"
HIDDEN_SCENE = "res://scenes/levels/hidden_platform.tscn"
KERNEL_GLITCH_SCRIPT = "res://scripts/levels/kernel_glitch.gd"
HELP_SCRIPT = "res://scripts/levels/help_system.gd"
HELP_GROUP = "help_target"
HAZARDS_JSON = "data/hazards.json"
# Propiedades de los objetos que son StringName (ids que enlazan objetos).
STRING_NAME_PROPERTIES = {"object_id", "target_id", "ability", "trigger_event", "secret_id", "unless_ability",
                          "done_if_ally", "door_when", "power_source", "switch_id", "dock_id", "guide_id",
                          "memory_id", "art", "skin", "icon_side", "author_side",
                          "friend_id", "anchor_side", "trigger_id"}
# Propiedades que son listas aunque tengan dos numeros (no un Vector2): los ciclos del metronomo
# (rhythm_zone, 2026-10-19, paso 5 de docs/propuesta-1-3.md).
ARRAY_PROPERTIES = {"tempo_steps_s", "contacts", "cover_tiles", "band_rows"}
# Bits de vecinos de data/tileset_mundo1.json (solid.cardinal_bits).
N, E, S, W = 1, 2, 4, 8


def res_to_path(res):
    return os.path.join(ROOT, res[len("res://"):])


def load_json(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


# --- Formato .tscn ---

def fmt_number(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    text = repr(float(value))
    return text if text != "-0.0" else "0.0"


def fmt_string(text):
    return '"%s"' % text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def fmt_coord(value):
    """Coordenada en px: entera sin decimales si lo es (Vector2(288, 256))."""
    value = float(value)
    return str(int(value)) if value.is_integer() else fmt_number(value)


def fmt_vector2(x, y):
    return "Vector2(%s, %s)" % (fmt_coord(x), fmt_coord(y))


def fmt_value(value, string_name=False):
    if isinstance(value, bool) or isinstance(value, (int, float)):
        return fmt_number(value)
    if isinstance(value, str):
        return ("&" if string_name else "") + fmt_string(value)
    if isinstance(value, list):
        if len(value) == 2 and all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in value):
            return fmt_vector2(value[0], value[1])
        return "[" + ", ".join(fmt_value(v) for v in value) + "]"
    if isinstance(value, dict):
        items = ", ".join("%s: %s" % (fmt_string(k), fmt_value(value[k])) for k in sorted(value))
        return "{" + items + "}"
    if value is None:
        return "null"
    raise ValueError("valor no soportado en .tscn: %r" % (value,))


class Scene:
    """Acumula ext_resources, sub_resources y nodos en orden fijo."""

    def __init__(self):
        self.ext = []  # (id, type, path)
        self.ext_ids = {}
        self.sub = []  # (id, type, [(prop, value)])
        self.sub_ids = {}
        self.nodes = []

    def ext_resource(self, kind, path):
        if path not in self.ext_ids:
            rid = "%d_%s" % (len(self.ext) + 1, os.path.splitext(os.path.basename(path))[0])
            self.ext_ids[path] = rid
            self.ext.append((rid, kind, path))
        return 'ExtResource("%s")' % self.ext_ids[path]

    def sub_resource(self, kind, props):
        key = (kind, tuple(props))
        if key not in self.sub_ids:
            rid = "%s_%d" % (kind, len(self.sub) + 1)
            self.sub_ids[key] = rid
            self.sub.append((rid, kind, props))
        return 'SubResource("%s")' % self.sub_ids[key]

    def node(self, name, kind=None, parent=None, instance=None, props=None, groups=None):
        header = '[node name="%s"' % name
        if kind:
            header += ' type="%s"' % kind
        if parent is not None:
            header += ' parent="%s"' % parent
        if instance:
            header += " instance=%s" % instance
        if groups:
            header += " groups=[%s]" % ", ".join(fmt_string(g) for g in groups)
        header += "]"
        self.nodes.append((header, props or []))

    def text(self):
        out = ["[gd_scene load_steps=%d format=3]" % (len(self.ext) + len(self.sub) + 1), ""]
        for rid, kind, path in self.ext:
            out.append('[ext_resource type="%s" path="%s" id="%s"]' % (kind, path, rid))
        if self.ext:
            out.append("")
        for rid, kind, props in self.sub:
            out.append('[sub_resource type="%s" id="%s"]' % (kind, rid))
            for prop, value in props:
                out.append("%s = %s" % (prop, value))
            out.append("")
        for header, props in self.nodes:
            out.append(header)
            for prop, value in props:
                out.append("%s = %s" % (prop, value))
            out.append("")
        return "\n".join(out)


# --- Tiles ---

def solid_grid(level, catalog):
    """Grid con las celdas de glitch_wall marcadas como '#' (cuentan como solidas para los bordes)."""
    grid = [list(row) for row in level["grid"]]
    for obj in level.get("objects", []):
        if obj["type"] != "glitch_wall":
            continue
        params = dict(catalog["types"]["glitch_wall"].get("defaults", {}))
        params.update(obj.get("params", {}))
        for dy in range(int(params["height_tiles"])):
            for dx in range(int(params["width_tiles"])):
                grid[obj["y"] + dy][obj["x"] + dx] = "#"
    return ["".join(row) for row in grid]


def select_tile(grid, r, c, m):
    """Reglas de data/tileset_mundo<N>.json (igual que select_tile de tools/gen_tileset_mundo1.py)."""
    rows, cols = len(grid), len(grid[0])

    def at(rr, cc):
        if 0 <= rr < rows and 0 <= cc < cols:
            return grid[rr][cc]
        return "#" if m["outside_is_solid"] else "."

    ch = grid[r][c]
    if ch == "#":
        solid = lambda dr, dc: at(r + dr, c + dc) == "#"
        mask = (N if solid(-1, 0) else 0) | (E if solid(0, 1) else 0) | (S if solid(1, 0) else 0) | \
               (W if solid(0, -1) else 0)
        if mask == 15:
            bits = m["solid"]["diagonal_empty_bits"]
            diag = (bits["NE"] if not solid(-1, 1) else 0) | (bits["SE"] if not solid(1, 1) else 0) | \
                   (bits["SW"] if not solid(1, -1) else 0) | (bits["NW"] if not solid(-1, -1) else 0)
            if diag == 0 and (r * 7 + c * 3) % m["solid"]["alt_every"] == 0:
                return m["solid"]["interior_alt"]
            return m["solid"]["interior_by_diag"][str(diag)]
        return m["solid"]["by_mask"][str(mask)]
    if ch == "-":
        lw, rw = at(r, c - 1) == "-", at(r, c + 1) == "-"
        key = "center" if lw and rw else "left" if rw else "right" if lw else "single"
        return m["one_way"][key]
    if ch == "^":
        ceiling = at(r - 1, c) == "#" and at(r + 1, c) != "#"
        return m["spikes"]["ceiling" if ceiling else "floor"]
    return None


def tile_map_data(level, catalog, tilemap, cells=None, grid=None, skip=None):
    """PackedByteArray de TileMapLayer.tile_map_data: version 0 (uint16) y por celda
    x, y (int16), source, atlas x, atlas y, alternativa (uint16), little endian.
    `cells` / `grid` (terreno falso de una pared con glitch, 2026-10-22): solo esas
    celdas, con los bordes del grid dado. `skip`: celdas que no van (pinchos ocultos por un
    filtro, 2026-10-26)."""
    grid = grid or solid_grid(level, catalog)
    original = level["grid"]
    source = int(tilemap["source_id"])
    data = [0, 0]

    def u16(v):
        v &= 0xFFFF
        return [v & 0xFF, v >> 8]

    for r in range(len(grid)):
        for c in range(len(grid[r])):
            if cells is not None:
                if (c, r) not in cells:
                    continue
            elif original[r][c] not in ("#", "-", "^") or (skip and (c, r) in skip):
                continue
            atlas = select_tile(grid, r, c, tilemap)
            data += u16(c) + u16(r) + u16(source) + u16(int(atlas[0])) + u16(int(atlas[1])) + u16(0)
    return "PackedByteArray(%s)" % ", ".join(str(b) for b in data)


def cover_cells(params):
    """Celdas del terreno falso de una glitch_wall (param cover = [x, y, ancho, alto]) o set()."""
    cover = params.get("cover")
    if not cover:
        return set()
    x, y, w, h = (int(v) for v in cover)
    return {(x + i, y + j) for j in range(h) for i in range(w)}


def cover_layer_data(level, catalog, tilemap, params, cells=None):
    """Terreno falso (2026-10-22): tiles del interior tapado y de las celdas solidas que lo
    rodean (8 vecinos), con los bordes como si el interior fuera solido; asi el bloque se
    ve entero, sin la costura de la sala escondida. `cells`: otras celdas (suelo falso de un
    filtro, 2026-10-26) en vez del cover de la pared."""
    cells = cover_cells(params) if cells is None else cells
    grid = [list(row) for row in solid_grid(level, catalog)]
    for (c, r) in cells:
        grid[r][c] = "#"
    grid = ["".join(row) for row in grid]
    ring = set()
    for (c, r) in cells:
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                rr, cc = r + dr, c + dc
                if 0 <= rr < len(grid) and 0 <= cc < len(grid[0]) and grid[rr][cc] == "#":
                    ring.add((cc, rr))
    return tile_map_data(level, catalog, tilemap, cells | ring, grid)


def spike_runs(level, tilemap, key=None):
    """Tramos horizontales de '^' con la misma orientacion: (fila, col_desde, col_hasta, techo).
    `key(c, r)` (2026-10-26): un tramo se corta tambien donde cambia (pinchos de un filtro)."""
    key = key or (lambda c, r: None)
    grid = level["grid"]
    runs = []
    for r, row in enumerate(grid):
        c = 0
        while c < len(row):
            if row[c] != "^":
                c += 1
                continue
            ceiling = select_tile(grid, r, c, tilemap) == tilemap["spikes"]["ceiling"]
            end = c
            while end + 1 < len(row) and row[end + 1] == "^" and key(end + 1, r) == key(c, r) and \
                    (select_tile(grid, r, end + 1, tilemap) == tilemap["spikes"]["ceiling"]) == ceiling:
                end += 1
            runs.append((r, c, end, ceiling))
            c = end + 1
    return runs


BUBBLE_TYPES = ("chat_bubble", "typing_bubble", "autocorrect_bubble")


def bubble_width(text, cfg=None):
    """Largo en tiles de una burbuja del Mundo 4 (2026-10-28, §3.1 de docs/propuesta-mundo-4.md):
    1 tile por cada chars_per_tile (6) caracteres, redondeo hacia arriba, entre min_tiles (1) y
    max_tiles (8). La misma regla que ChatBubble.width_for_text."""
    cfg = cfg or {}
    per = int(cfg.get("chars_per_tile", 6))
    tiles = -(-len(text) // per)
    return max(int(cfg.get("min_tiles", 1)), min(int(cfg.get("max_tiles", 8)), tiles))


def object_params(catalog, obj):
    params = dict(catalog["types"][obj["type"]].get("defaults", {}))
    params.update(obj.get("params", {}))
    return params


def filter_rects(obj, params):
    """Rectangulos (x, y, ancho, alto) en celdas de un filter_zone: uno por sitio de positions
    (o el suyo si es fijo)."""
    w, h = int(params["width_tiles"]), int(params["height_tiles"])
    corners = params.get("positions") or [[obj["x"], obj["y"]]]
    return [(int(p[0]), int(p[1]), w, h) for p in corners]


def filter_cells(obj, params):
    return {(x + i, y + j) for (x, y, w, h) in filter_rects(obj, params) for j in range(h) for i in range(w)}


def fake_floor_cells(params):
    """Celdas del suelo falso de un filter_zone (fake_floor = [[x, y, ancho, alto], ...])."""
    return {(int(x) + i, int(y) + j) for (x, y, w, h) in params.get("fake_floor", [])
            for j in range(int(h)) for i in range(int(w))}


def filter_hidden_spikes(level, catalog):
    """{(c, r): (indice del objeto, direccion del retroceso)} de los '^' bajo un filtro
    (2026-10-26). Gana el primer filtro que los cubre."""
    grid = level["grid"]
    out = {}
    for i, obj in enumerate(level.get("objects", [])):
        if obj["type"] != "filter_zone":
            continue
        params = object_params(catalog, obj)
        direction = 1.0 if params.get("entry", "left") == "right" else -1.0
        for (c, r) in sorted(filter_cells(obj, params)):
            if 0 <= r < len(grid) and 0 <= c < len(grid[r]) and grid[r][c] == "^":
                out.setdefault((c, r), (i, direction))
    return out


def glitch_neighbors(level, obj, params):
    """Bits N/E/S/W de los lados del bloque con terreno solido ('#') al lado (fuera = solido)."""
    grid = level["grid"]
    rows, cols = len(grid), len(grid[0])
    x, y = obj["x"], obj["y"]
    w, h = int(params["width_tiles"]), int(params["height_tiles"])

    covered = cover_cells(params)

    def solid(r, c):
        if 0 <= r < rows and 0 <= c < cols:
            return grid[r][c] == "#" or (c, r) in covered
        return True

    mask = 0
    if any(solid(y - 1, x + i) for i in range(w)):
        mask |= N
    if any(solid(y + j, x + w) for j in range(h)):
        mask |= E
    if any(solid(y + h, x + i) for i in range(w)):
        mask |= S
    if any(solid(y + j, x - 1) for j in range(h)):
        mask |= W
    return mask


def find_cells(grid, char):
    return [(c, r) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch == char]


# --- Escena ---

def help_tag(own, default):
    """(grupos, props) que apuntan un nodo a la ayuda con Q: help_id propio del
    objeto del nivel si lo tiene ("" = sin Q) o el de su tipo."""
    help_id = own.get("help_id", default) if isinstance(own, dict) else default
    if not help_id:
        return [], []
    return [HELP_GROUP], [("metadata/help_id", fmt_string(help_id))]


def phase_meta(entry):
    """metadata/active_in_phase (arena de jefe, 2026-10-21): las fases en las que el nodo esta activo."""
    phases = entry.get("active_in_phase") if isinstance(entry, dict) else None
    if not phases:
        return []
    return [("metadata/active_in_phase", "[" + ", ".join(str(int(p)) for p in phases) + "]")]


def enemy_help_id(enemy_type, root=ROOT):
    path = os.path.join(root, "data", "enemies", "%s.json" % enemy_type)
    if not os.path.exists(path):
        return None
    return load_json(path).get("help_id")


def optimized_help_id(enemy, root=ROOT):
    """Copia optimizada del Mundo 6 (paso 7 de docs/propuesta-mundo-6.md): con params.optimized su ayuda es la de la
    copia (optimized.types.<tipo>.help_id de data/world6_objects.json); None si no lo es."""
    params = enemy.get("params") if isinstance(enemy.get("params"), dict) else {}
    if params.get("optimized") is not True:
        return None
    path = os.path.join(root, "data", "world6_objects.json")
    if not os.path.exists(path):
        return None
    return load_json(path).get("optimized", {}).get("types", {}).get(enemy["type"], {}).get("help_id")


def build_scene(level, root=ROOT, warnings=None):
    if warnings is None:
        warnings = []
    world = int(level["world"])
    t = int(level["tile_size"])
    grid = level["grid"]
    rows, cols = len(grid), len(grid[0])
    catalog = level_catalog.load_level_catalog(root, level)
    tilemap = load_json(level_catalog.tileset_json(root, world))
    hazards = load_json(os.path.join(root, HAZARDS_JSON))
    if int(tilemap["tile_size"]) != t or int(catalog["tile_size"]) != t:
        raise ValueError("tile_size del nivel (%d) distinto del tileset o del catalogo" % t)

    def feet(c, r):
        return fmt_vector2((c + 0.5) * t, (r + 1) * t)

    scene = Scene()
    abilities = dict(level.get("abilities_available", {}))
    root_name = "Level_" + level["id"].replace("-", "_")
    scene.node(root_name, "Node2D", props=[
        ("script", scene.ext_resource("Script", LEVEL_SCRIPT)),
        ("level_id", fmt_string(level["id"])),
        ("level_name", fmt_string(level["name"])),
        ("world", str(world)),
        ("tile_size", str(t)),
        ("size_tiles", "Vector2i(%d, %d)" % (cols, rows)),
        ("debug_color", fmt_string(level.get("debug_color", ""))),
        ("abilities_available", fmt_value(abilities)),
    ] + ([("debug_drain_scale", fmt_number(level["debug_drain_scale"]))]
         if "debug_drain_scale" in level else []) + (
        [("debug_world_scale", fmt_number(level["debug_world_scale"]))]
        if "debug_world_scale" in level else []) + (
        [("enemy_damage_scale", fmt_number(level["enemy_damage_scale"]))]
        if "enemy_damage_scale" in level else []) + (
        [("hazard_damage_scale", fmt_number(level["hazard_damage_scale"]))]
        if "hazard_damage_scale" in level else []) + (
        [("fall_sync_damage", fmt_number(level["fall_sync_damage"]))]
        if "fall_sync_damage" in level else []) + [
        ("source_path", fmt_string("res://data/levels/%s.json" % level["id"])),
    ])

    tower = level.get("camera", {}).get("vertical") == "tower"
    autoscroll = level.get("camera", {}).get("vertical") == "autoscroll"
    sections = level.get("camera", {}).get("vertical") == "sections"
    background = level_catalog.background_res(root, world)
    bg_props = None
    if autoscroll or sections:
        bg_props = [("vertical", "true")]
    if tower:
        bg_props = [("vertical", "true")]
        tabs = tower_tabs(level, t)
        if tabs:
            bg_props += [
                ("tab_labels", "PackedStringArray(%s)" % ", ".join(fmt_string(label) for label, _ in tabs)),
                ("tab_bands", "PackedVector2Array(%s)" % ", ".join("%d, %d" % band for _, band in tabs)),
                ("tab_center_x", fmt_value(float(cols * t) / 2.0)),
            ]
    scene.node("Background", parent=".", instance=scene.ext_resource("PackedScene", background),
               props=bg_props)
    if level.get("lap_look") == "kernel":
        # Aspecto Kernel (paso 5 de docs/propuesta-kernel.md): franjas de glitch encima del fondo y
        # detras de los tiles (scripts/levels/kernel_glitch.gd); solo estetico.
        scene.node("KernelGlitch", "Node2D", parent=".",
                   props=[("script", scene.ext_resource("Script", KERNEL_GLITCH_SCRIPT))])

    hidden_spikes = filter_hidden_spikes(level, catalog)
    scene.node("Tiles", "TileMapLayer", parent=".", props=[
        ("tile_map_data", tile_map_data(level, catalog, tilemap, skip=set(hidden_spikes))),
        ("tile_set", scene.ext_resource("TileSet", tilemap["tileset"])),
    ])

    # Pinchos.
    scene.node("Hazards", "Node2D", parent=".")
    spikes = hazards["spikes"]
    height = float(spikes["hitbox_height_px"])
    for r, c0, c1, ceiling in spike_runs(level, tilemap, key=lambda c, r: hidden_spikes.get((c, r))):
        width = (c1 - c0 + 1) * t
        y = r * t + (height * 0.5 if ceiling else t - height * 0.5)
        name = "Spikes_%d_%d" % (c0, r)
        hidden = hidden_spikes.get((c0, r))
        extra = []
        if hidden is not None:
            # Pinchos bajo un filtro (2026-10-26): -10 y empujan hacia la entrada (no matan).
            extra = [
                ("damage", fmt_number(float(catalog.get("filter_zone", {}).get("spike_hidden_damage", 10.0)))),
                ("hidden_by_filter", "true"),
                ("knockback_direction", fmt_number(hidden[1])),
            ]
        scene.node(name, "Area2D", parent="Hazards", props=[
            ("position", fmt_vector2(c0 * t + width * 0.5, y)),
            ("collision_layer", str(int(spikes["collision_layer"]))),
            ("collision_mask", str(int(spikes["collision_mask"]))),
            ("script", scene.ext_resource("Script", SPIKE_SCRIPT)),
        ] + extra)
        shape = scene.sub_resource("RectangleShape2D", [("size", fmt_vector2(width, height))])
        scene.node("CollisionShape2D", "CollisionShape2D", parent="Hazards/" + name, props=[("shape", shape)])

    scene.node("HiddenPlatforms", "Node2D", parent=".")
    for c, r in find_cells(grid, "h"):
        scene.node("Hidden_%d_%d" % (c, r), parent="HiddenPlatforms",
                   instance=scene.ext_resource("PackedScene", HIDDEN_SCENE),
                   props=[("position", fmt_vector2((c + 0.5) * t, (r + 0.5) * t))])

    scene.node("AttentionPoints", "Node2D", parent=".")
    point_groups, point_meta = help_tag(None, catalog.get("attention_point", {}).get("help_id"))
    for c, r in sorted(find_cells(grid, "o")):
        scene.node("Point_%d_%d" % (c, r), parent="AttentionPoints",
                   instance=scene.ext_resource("PackedScene", POINT_SCENE),
                   props=[("position", fmt_vector2((c + 0.5) * t, (r + 0.5) * t))] + point_meta,
                   groups=point_groups)

    scene.node("Checkpoints", "Node2D", parent=".")
    for cp in level.get("checkpoints", []):
        cp_groups, cp_meta = help_tag(cp, catalog.get("checkpoint", {}).get("help_id"))
        scene.node(cp["id"], "Marker2D", parent="Checkpoints", groups=["checkpoint"] + cp_groups, props=[
            ("position", feet(cp["x"], cp["y"])),
            ("script", scene.ext_resource("Script", CHECKPOINT_SCRIPT)),
            ("checkpoint_id", "&" + fmt_string(cp["id"])),
        ] + cp_meta)

    scene.node("Secrets", "Node2D", parent=".")
    for secret in level.get("secrets", []):
        if secret.get("object"):
            continue
        scene.node(secret["id"], "Marker2D", parent="Secrets", groups=["secret"], props=[
            ("position", fmt_vector2((secret["x"] + 0.5) * t, (secret["y"] + 0.5) * t)),
            ("metadata/secret_id", fmt_string(secret["id"])),
        ])

    # Objetos del catalogo.
    scene.node("Objects", "Node2D", parent=".")
    used_names = set()
    for index, obj in enumerate(level.get("objects", [])):
        entry = catalog["types"][obj["type"]]
        params = dict(entry.get("defaults", {}))
        params.update(obj.get("params", {}))
        name = str(params.get("id") or "%s_%d_%d" % (obj["type"], obj["x"], obj["y"]))
        if name in used_names:
            raise ValueError("nombre de objeto repetido: %s" % name)
        used_names.add(name)
        props = [("position", fmt_vector2(obj["x"] * t, obj["y"] * t))]
        if obj["type"] == "glitch_wall":
            computed = glitch_neighbors(level, obj, params)
            if "solid_neighbors" in obj.get("params", {}) and int(obj["params"]["solid_neighbors"]) != computed:
                warnings.append("glitch_wall (%d, %d): solid_neighbors del JSON %s != calculado del grid %d "
                                "(se usa el calculado)" % (obj["x"], obj["y"], obj["params"]["solid_neighbors"],
                                                           computed))
            params["solid_neighbors"] = computed
        if obj["type"] in BUBBLE_TYPES:
            # Burbujas del Mundo 4 (2026-10-28, paso 3 de docs/propuesta-mundo-4.md §3.1): el
            # largo sale del texto (el esquema rechaza un width_tiles que no cuadre).
            cfg = catalog.get("chat_bubble", {})
            params["width_tiles"] = bubble_width(params.get("text", ""), cfg)
            if obj["type"] == "autocorrect_bubble":
                params["corrected_width_tiles"] = bubble_width(params.get("corrected", ""), cfg)
        for field in sorted(params):
            prop = entry["fields"].get(field)
            if prop is None:
                raise ValueError("%s: param '%s' sin propiedad en el catalogo" % (obj["type"], field))
            if prop in ARRAY_PROPERTIES and isinstance(params[field], list):
                props.append((prop, "[" + ", ".join(fmt_value(v) for v in params[field]) + "]"))
                continue
            props.append((prop, fmt_value(params[field], prop in STRING_NAME_PROPERTIES)))
        if obj["type"] in ("exit_door", "exit_terminal"):
            props.append(("level_id", fmt_string(level["id"])))
        obj_groups, obj_meta = help_tag(obj, entry.get("help_id"))
        scene.node(name, parent="Objects", instance=scene.ext_resource("PackedScene", entry["scene"]),
                   props=props + obj_meta + phase_meta(obj), groups=obj_groups)
        if obj["type"] == "glitch_wall" and params.get("cover"):
            # Terreno falso (2026-10-22): TileMapLayer sin colision hija de la pared (se
            # oculta con ella); celdas en coordenadas del nivel.
            scene.node("Cover", "TileMapLayer", parent="Objects/%s" % name, props=[
                ("position", fmt_vector2(-obj["x"] * t, -obj["y"] * t)),
                ("z_index", str(int(catalog.get("glitch_wall", {}).get("cover_z_index", 1)))),
                ("tile_map_data", cover_layer_data(level, catalog, tilemap, params)),
                ("tile_set", scene.ext_resource("TileSet", tilemap["tileset"])),
                ("collision_enabled", "false"),
            ])
        if obj["type"] == "filter_zone":
            # Filtro (2026-10-26): suelo falso (Cover, sin colision) y pinchos ocultos
            # (HiddenSpikes, datos que dibuja FilterZone); celdas en coordenadas del nivel.
            layer_pos = fmt_vector2(-obj["x"] * t, -obj["y"] * t)
            floor_cells = fake_floor_cells(params)
            if floor_cells:
                scene.node("Cover", "TileMapLayer", parent="Objects/%s" % name, props=[
                    ("position", layer_pos),
                    ("tile_map_data", cover_layer_data(level, catalog, tilemap, params, floor_cells)),
                    ("tile_set", scene.ext_resource("TileSet", tilemap["tileset"])),
                    ("collision_enabled", "false"),
                ])
            own = {cell for cell, (i, _) in hidden_spikes.items() if i == index}
            if own:
                scene.node("HiddenSpikes", "TileMapLayer", parent="Objects/%s" % name, props=[
                    ("visible", "false"),
                    ("position", layer_pos),
                    ("tile_map_data", tile_map_data(level, catalog, tilemap, own)),
                    ("tile_set", scene.ext_resource("TileSet", tilemap["tileset"])),
                    ("collision_enabled", "false"),
                ])

    scene.node("Enemies", "Node2D", parent=".")
    for enemy in level.get("enemies", []):
        path = "res://scenes/enemies/%s.tscn" % enemy["type"]
        if not os.path.exists(res_to_path(path).replace("/", os.sep)) and root == ROOT:
            raise ValueError("no existe la escena del enemigo %s: %s" % (enemy["id"], path))
        params = enemy.get("params", {})
        props = [("position", feet(enemy["x"], enemy["y"]))]
        if "patrol_range_px" in params:
            props.append(("patrol_range_px", fmt_number(params["patrol_range_px"])))
        props.append(("metadata/params", fmt_value(params)))
        enemy_groups, enemy_meta = help_tag(enemy, optimized_help_id(enemy, root) or
                                            enemy_help_id(enemy["type"], root))
        scene.node(enemy["id"], parent="Enemies", instance=scene.ext_resource("PackedScene", path),
                   props=props + enemy_meta + phase_meta(enemy), groups=enemy_groups)

    goals = find_cells(grid, "G")
    if goals:
        scene.node("Goal", "Marker2D", parent=".", groups=["goal"], props=[("position", feet(*goals[0]))])

    start = find_cells(grid, "P")[0]
    isak_props = [
        ("position", feet(*start)),
        ("camera_limits", "Rect2i(0, 0, %d, %d)" % (cols * t, rows * t)),
    ]
    if tower:
        isak_props.append(("camera_mode", '&"tower"'))
        isak_props.append(("camera_bands", camera_bands(level, t)))
    if autoscroll:
        isak_props.append(("camera_mode", '&"autoscroll"'))
        isak_props.append(("scroll_config", fmt_value(level.get("scroll", {}))))
    if sections:
        isak_props.append(("camera_mode", '&"sections"'))
        isak_props.append(("camera_bands", camera_bands(level, t)))
        isak_props.append(("scroll_config", fmt_value(level.get("scroll", {}))))
    scene.node("Isak", parent=".", instance=scene.ext_resource("PackedScene", ISAK_SCENE), props=isak_props)
    scene.node("Hud", parent=".", instance=scene.ext_resource("PackedScene", HUD_SCENE))
    scene.node("EcoTextBox", parent=".", instance=scene.ext_resource("PackedScene", ECO_SCENE))
    scene.node("Help", "Node", parent=".", props=[("script", scene.ext_resource("Script", HELP_SCRIPT))])
    return scene.text()


def tower_tabs(level, t):
    """Pestanas de la fachada de la torre (2026-10-16, paso 13 del 1-2): por cada tramo vertical
    llamado «Piso N: <rotulo>», (rotulo, (borde de arriba, borde de abajo) en px). Otros tramos
    (vestibulo, azotea, «Piso 1» sin rotulo) no llevan pestana."""
    rows = len(level["grid"])
    out = []
    for s in level.get("sections", []):
        name = str(s.get("name", ""))
        if "y_from" not in s or not re.match(r"^Piso \d+: \S", name):
            continue
        label = name.split(":", 1)[1].strip()
        out.append((label, (int(s["y_from"]) * t, (int(s.get("y_to", rows - 1)) + 1) * t)))
    return out


def camera_bands(level, t):
    """PackedVector2Array de las bandas (pisos) de la camara de torre: por cada tramo con
    y_from/y_to, (borde de arriba, borde de abajo) en px, de arriba abajo."""
    rows = len(level["grid"])
    bands = sorted({(int(s.get("y_from", 0)) * t, (int(s.get("y_to", rows - 1)) + 1) * t)
                    for s in level.get("sections", []) if "y_from" in s or "y_to" in s})
    return "PackedVector2Array(%s)" % ", ".join("%d, %d" % band for band in bands)


def output_path(level, root=ROOT):
    return os.path.join(root, "scenes", "levels", "%s.tscn" % level["id"])


def main(argv):
    parser = argparse.ArgumentParser(description="Genera scenes/levels/<id>.tscn desde data/levels/<id>.json.")
    parser.add_argument("levels", nargs="+", help="JSON de nivel (data/levels/<id>.json)")
    parser.add_argument("--check", action="store_true", help="no escribe; sale con 1 si el .tscn no esta al dia")
    parser.add_argument("--stdout", action="store_true", help="imprime la escena en vez de escribirla")
    args = parser.parse_args(argv[1:])
    status = 0
    for path in args.levels:
        level = load_json(path)
        warnings = []
        text = build_scene(level, warnings=warnings)
        for message in warnings:
            print("aviso: %s: %s" % (path, message), file=sys.stderr)
        out = output_path(level)
        rel = os.path.relpath(out, ROOT)
        if args.stdout:
            sys.stdout.write(text)
            continue
        current = None
        if os.path.exists(out):
            with open(out, encoding="utf-8") as handle:
                current = handle.read()
        if args.check:
            if current != text:
                print("%s no esta al dia con %s (python3 tools/build_level.py %s)" % (rel, path, path))
                status = 1
            else:
                print("%s: al dia" % rel)
            continue
        if current == text:
            print("%s: sin cambios" % rel)
            continue
        with open(out, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(text)
        print("%s: escrito" % rel)
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv))
