"""Mundo 6 «La Nube» en el validador (2026-11-03, paso 6 de docs/propuesta-mundo-6.md §10.1 y §11): interruptor
Modo Avion y nodos de sesion, nodos de servidor, copias optimizadas, zonas remix, fotos de la galeria y presupuesto de
camino para tools/validate_level.py y tools/level_plan.py. La camara por secciones (paso 5) la modela
tools/scroll_model.py (scroll.section). Sin nada del Mundo 6 no se usa: la salida de los Mundos 1-5 y de las arenas es
identica byte a byte.

lower(level, catalog, memories) devuelve una copia del nivel con:

  - fotos de la galeria (gallery_photo) encendidas -> '#' en sus celdas (la foto ocupa lo alto de su celda: de pie
    encima es lo mismo; por debajo es algo mas prudente que sus 32 px). Encendida = su `memory` esta en `memories`
    (por defecto los cinco boss_w<n>_l1: en Cache, al llegar al Mundo 6, estan siempre; --without-memory las apaga);
  - copias optimizadas (`optimized: true`): los campos de velocidad del enemigo (speed_fields de la seccion
    optimized de data/world6_objects.json, con el nombre de su JSON) x speed_scale y los de espera (time_fields)
    / speed_scale; la Copia de Feed amplia su vista pre_trigger_tiles (tools/level_plan.py, view_rect).

World6(model, Gate) (LevelModel.w6) anade las puertas del Mundo 6 (Gate con kind de GATE_KINDS y su w5_label):

  - `airplane` (airplane_switch): sin celdas; la abre un PULSO de cara que toca su hit_rect. Abierta = la zona sin
    senal de ese interruptor esta abierta (radius_tiles alrededor del centro del pedestal) desde ese paso; el plan
    comprueba que lo que la usa cabe en active_s (paso close_session);
  - `session` (session_node): torre solida de 1 x height_tiles; solo la abre (paso close_session: session_close_s
    quieto) Isak de pie en una celda con el centro del cuerpo dentro de la zona de un interruptor ya encendido que
    tambien contiene el centro del nodo, sin tocar el nodo. Ningun gesto la abre (§3.9);
  - `server` (server_node): torre solida (1 x 3; grande 2 x 5); la desconectan `health` pulsos o golpes al suelo
    (la grande, antes, una Embestida a su tapa: hace falta la Combinacion). El laser no cuenta. La onda de datos de
    su base no se modela como amenaza con tiempo (limite: la ve el bot).

Sobre el camino (check) y en el plan (plan): interruptor a 3-4 tiles de su nodo de sesion (el pulso de activar no lo
renueva) y nodo dentro del radio; una celda segura en cada zona (con suelo, sin pinchos, fuera de los nodos y de la
onda de un nodo de servidor); copias optimizadas con aviso (min_warn_frames >= 6 y warn_states); cada pieza de un mundo
(copias por su `world`, objetos de data/world<n>_objects.json, n = 2-5) dentro de una zona remix de ese mundo (solo
en niveles del Mundo 6); fotos del camino encendidas; tiempo restante de la zona al cerrar cada sesion >= el margen
de tiempo; presupuesto de camino (40-55 % de target_duration_s) si el Mundo 5 no lo hace ya.

Camino exportado (isak-path/1): pasos nuevos airplane, close_session y disconnect_node.
"""
import copy
import json
import math
import os

WORLD6_TYPES = ("airplane_switch", "server_node", "session_node", "remix_zone", "gallery_photo")
GATE_KINDS = ("airplane", "session", "server")
ACTIONS = ("airplane", "close_session", "disconnect_node")
DEFAULT_MEMORIES = tuple("boss_w%d_l1" % n for n in range(1, 6))
# Distancia del interruptor a su nodo de sesion (tiles, centro del pedestal a centro del nodo; §3.1).
SWITCH_MIN_TILES = 3.0
# Holgura del pulso a un nodo de servidor (px; 2026-11-03, hallazgo del bot del paso 9): el camino pulsaba desde el
# borde exacto del radio (96 px del celular a la torre) y el Isak real, parado unos px antes, no llegaba. El plan
# pulsa con el nodo a pulse_radius - SERVER_PULSE_MARGIN_PX (lo mismo que el bot, tools/cloud_bot.gd).
SERVER_PULSE_MARGIN_PX = 12.0
# Pulso a un nodo de servidor FUERA de su onda (2026-11-04, ajustes del 6-1 tras la prueba del usuario: con la onda de
# 2 tiles, desde fuera de ella el pulso de 96 px no llegaba a la torre y el camino lo daba por bueno pulsando desde
# dentro, entre dos ondas). El plan solo pulsa con el cuerpo de Isak (hitbox real) a SERVER_WAVE_CLEAR_PX o mas de la
# onda; tools/cloud_bot.gd se coloca igual.
SERVER_WAVE_CLEAR_PX = 4.0
SERVER_STEP_TILES = 2
PULSE_SAMPLE_PX = 4.0
MIN_WARN_FRAMES = 6
BUDGET = (0.40, 0.55)
EPS = 1e-6
# Solo para las pruebas: claves de data/world6_objects.json que se sustituyen (negativos sinteticos).
CONFIG_OVERRIDES = {}


def _load(root, *parts):
    path = os.path.join(root, *parts)
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def _config(root):
    cfg = _load(root, "data", "world6_objects.json")
    for key, value in CONFIG_OVERRIDES.items():
        cfg[key] = value
    return cfg


def _params(catalog, obj):
    params = dict(catalog.get("types", {}).get(obj.get("type"), {}).get("defaults", {}))
    params.update(obj.get("params", {}) if isinstance(obj.get("params"), dict) else {})
    return params


def has_world6(level):
    if level.get("_world6"):
        return True
    if level.get("world") == 6:
        return True
    return any(isinstance(o, dict) and o.get("type") in WORLD6_TYPES for o in level.get("objects", [])) or any(
        isinstance(e, dict) and (e.get("params") or {}).get("optimized") is True for e in level.get("enemies", []))


def _json_key(data, field):
    if field in data:
        return field
    if "patrol_" + field in data:
        return "patrol_" + field
    return None


def lower(level, catalog, memories=None, root=None):
    if not has_world6(level):
        return level
    root = root or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    have = set(DEFAULT_MEMORIES if memories is None else memories)
    out = copy.deepcopy(level)
    grid = [list(row) for row in out["grid"]]
    rows, cols = len(grid), len(grid[0]) if grid else 0
    photos = []
    for obj in out.get("objects", []):
        if obj.get("type") != "gallery_photo":
            continue
        p = _params(catalog, obj)
        x, y = obj.get("x", 0), obj.get("y", 0)
        w = int(p.get("width_tiles", 3))
        mem = str(p.get("memory", ""))
        lit = mem in have
        cells = [(x + i, y) for i in range(w)]
        if lit:
            for c, r in cells:
                if 0 <= r < rows and 0 <= c < cols and grid[r][c] == ".":
                    grid[r][c] = "#"
        photos.append({"id": str(p.get("id", "foto_%d_%d" % (x, y))), "memory": mem, "lit": lit, "cells": cells})
    opt = _config(root).get("optimized", {})
    scale = float(opt.get("speed_scale", 1.25)) or 1.0
    types = opt.get("types", {})
    for enemy in out.get("enemies", []):
        params = enemy.get("params") if isinstance(enemy.get("params"), dict) else {}
        if params.get("optimized") is not True:
            continue
        kind = enemy.get("type")
        data = _load(root, "data", "enemies", "%s.json" % kind)
        spec = types.get(kind, {})
        params = dict(params)
        k = float(spec.get("speed_scale", scale)) or 1.0
        for field in spec.get("speed_fields", []):
            key = _json_key(data, field)
            if key is not None:
                params[key] = float(params.get(key, data[key])) * k
        for field in spec.get("time_fields", []):
            key = _json_key(data, field)
            if key is not None:
                params[key] = float(params.get(key, data[key])) / k
        # Params propios de la copia (2026-11-04; OptimizedCopy los aplica sobre los del nivel).
        for key, value in spec.get("params", {}).items():
            params[key] = value
        enemy["params"] = params
    out["grid"] = ["".join(row) for row in grid]
    out["_w6_photos"] = photos
    out["_world6"] = True
    return out


def _dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


class World6:
    def __init__(self, model, gate_cls):
        self.m = model
        m = model
        T = m.T
        level = m.level
        cat = m.catalog
        root = m.rules.root
        cfg = _config(root)
        self.cfg = cfg
        sw = cfg.get("airplane_switch", {})
        self.radius_px = float(sw.get("radius_tiles", 4)) * T
        self.active_s = float(sw.get("active_s", 6.0))
        self.cooldown_s = float(sw.get("cooldown_s", 8.0))
        self.close_s = float(sw.get("session_close_s", 3.0))
        hit = sw.get("hit_rect", [8, 8, 48, 120])
        sn = cfg.get("server_node", {})
        self.server = sn
        self.opt = cfg.get("optimized", {})
        self.photos = level.get("_w6_photos", [])
        self.gates = []
        self.switches = []
        self.sessions = []
        self.servers = []
        self.zones = []

        def gate(gid, kind, oid, label, cells, openers, x, y):
            g = gate_cls(gid, kind, oid, cells=cells, openers=openers, col=x, row=y, tile=T)
            g.w5_label = label
            self.gates.append(g)
            return g

        for obj in level.get("objects", []):
            kind = obj.get("type")
            if kind not in WORLD6_TYPES:
                continue
            p = _params(cat, obj)
            x, y = obj.get("x", 0), obj.get("y", 0)
            oid = str(p.get("id", "%s_%d_%d" % (kind, x, y)))
            if kind == "airplane_switch":
                rect = (x * T + hit[0], y * T + hit[1] - T, x * T + hit[0] + hit[2], y * T + hit[1] - T + hit[3])
                label = "interruptor Modo Avion %s" % oid
                g = gate("air:" + oid, "airplane", oid, label, [], [rect + (label,)], x, y)
                g.center = ((x + 0.5) * T, y * T)
                g.cell = (x, y)
                # Tanda K7 (Kernel): la zona de cada interruptor dura su active_s de instancia (el perfil de Kernel
                # la baja un 15 %); sin el param, la de la seccion (Caché, sin cambios).
                g.active_s = float(p.get("active_s", self.active_s))
                self.switches.append(g)
            elif kind == "session_node":
                h = int(p.get("height_tiles", 3))
                cells = [(x, y + i) for i in range(h)]
                rect = (x * T, y * T, (x + 1) * T, (y + h) * T)
                label = "nodo de sesion %s" % oid
                g = gate("session:" + oid, "session", oid, label, cells, [rect + (label,)], x, y)
                g.center = ((x + 0.5) * T, (y + h * 0.5) * T)
                g.node_rect = rect
                self.sessions.append(g)
            elif kind == "server_node":
                large = str(p.get("size", "normal")) == "large"
                w, h = sn.get("large_tiles" if large else "normal_tiles", [2, 5] if large else [1, 3])
                cells = [(x + i, y + j) for i in range(int(w)) for j in range(int(h))]
                rect = (x * T, y * T, (x + int(w)) * T, (y + int(h)) * T)
                label = "nodo de servidor %s%s" % ("grande " if large else "", oid)
                g = gate("server:" + oid, "server", oid, label, cells, [rect + (label,)], x, y)
                g.large = large
                g.health = int(p.get("health", sn.get("large_health" if large else "health", 3 if large else 2)))
                g.node_rect = rect
                g.base_row = y + int(h) - 1
                g.width = int(w)
                self.servers.append(g)
            elif kind == "remix_zone":
                z = p.get("zone", [x, y, 1, 1])
                self.zones.append({"id": oid, "world": int(p.get("world", 1)), "zone": tuple(int(v) for v in z)})

    # --- Mundo ---

    def apply_world(self, world, state, debug):
        m = world.m
        rows, cols = m.rows, m.cols
        for g in self.gates:
            if g.kind == "airplane" or g.gid in state:
                continue
            for c, r in g.cells:
                if 0 <= r < rows and 0 <= c < cols:
                    world.solid[r][c] = True
                    world.support[r][c] = True

    # --- Puertas ---

    def _body_center(self, node):
        return ((node[0] + 0.5) * self.m.T, (node[1] + 1) * self.m.T - self.m.hh * 0.5)

    def _touches(self, node, rect):
        T = self.m.T
        x0, x1 = node[0] * T + T * 0.5 - 16.0, node[0] * T + T * 0.5 + 16.0
        feet = (node[1] + 1) * T
        return x0 < rect[2] and rect[0] < x1 and feet - self.m.hh < rect[3] and rect[1] < feet

    def zone_switches(self, session):
        """Interruptores cuya zona contiene el centro del nodo de sesion."""
        return [s for s in self.switches if _dist(s.center, session.center) <= self.radius_px + EPS]

    def in_zone(self, sw, node):
        return _dist(sw.center, self._body_center(node)) <= self.radius_px + EPS

    def session_switch(self, gate, node, state):
        for sw in self.zone_switches(gate):
            if sw.gid in state and self.in_zone(sw, node) and not self._touches(node, gate.node_rect):
                return sw
        return None

    def near(self, gate, node):
        T = self.m.T
        x = (node[0] + 0.5) * T
        reach = self.radius_px + T if gate.kind == "session" else self.m.rules.pulse_radius + 2 * T
        return any(o[0] - reach <= x <= o[2] + reach for o in gate.openers)

    def server_rects(self, gate):
        """Rectangulos del nodo de servidor encogidos SERVER_PULSE_MARGIN_PX: tocarlos con el radio del pulso es
        tocar el nodo con esa holgura."""
        k = SERVER_PULSE_MARGIN_PX
        return [(o[0] + k, o[1] + k, o[2] - k, o[3] - k) + tuple(o[4:]) for o in gate.openers]

    def wave_rect(self, gate):
        """Onda de datos del nodo (px): wave_tiles a cada lado y wave_height_px a ras de su base (ServerNode)."""
        T = self.m.T
        reach = float(self.server.get("wave_tiles", 2)) * T
        height = float(self.server.get("wave_height_px", 40.0))
        x0, _, x1, y1 = gate.node_rect
        return (x0 - reach, y1 - height, x1 + reach, y1)

    def server_pulse_shot(self, gate, node, state, debug=False):
        """{"x", "facing"} de la primera posicion de pie de la celda `node` cuyo pulso (radio real, con la holgura de
        SERVER_PULSE_MARGIN_PX) toca el nodo con el cuerpo de Isak fuera de su onda; None si no hay."""
        m = self.m
        if m.w3 is not None and getattr(node, "pinched", False):
            return None
        dbg = debug if debug in (True, False) else False
        w = m.world(state, dbg)
        T = m.T
        c, r = node
        feet = (r + 1) * T
        half = m.rules.hitbox_w * 0.5 + SERVER_WAVE_CLEAR_PX
        wx0, wy0, wx1, wy1 = self.wave_rect(gate)
        rects = self.server_rects(gate)
        radius = m.rules.pulse_radius
        # Desde la celda del camino o andando por el mismo suelo hasta SERVER_STEP_TILES a cada lado (el sitio fuera de
        # la onda puede estar en la celda de al lado).
        cols = [c]
        for d in (1, -1):
            for k in range(1, SERVER_STEP_TILES + 1):
                cc = c + d * k
                if not (0 <= cc < m.cols) or r + 1 >= m.rows or w.solid[r][cc] or not w.support[r + 1][cc]:
                    break
                cols.append(cc)
        xs = []
        for cc in cols:
            x = cc * T
            while x <= (cc + 1) * T + EPS:
                xs.append(x)
                x += PULSE_SAMPLE_PX
        xs.sort(key=lambda v: abs(v - (c + 0.5) * T))
        for x in xs:
            in_wave = x + half > wx0 and x - half < wx1 and feet > wy0 and feet - m.hh < wy1
            if not in_wave and not w.collides(x, feet) and not w.in_hazard(x, feet):
                # De cara al nodo (2026-11-04, segunda prueba del 6-1): como un jugador, que mira lo que pulsa; de
                # espaldas el celular queda 72 px mas lejos y el bot, al girarse, se salia del alcance.
                cx = (gate.node_rect[0] + gate.node_rect[2]) * 0.5
                for facing in ((1.0,) if cx >= x else (-1.0,)):
                    px, py = x + m.rules.phone_x * facing, feet + m.rules.phone_y
                    for rect in rects:
                        qx = min(max(px, rect[0]), rect[2])
                        qy = min(max(py, rect[1]), rect[3])
                        if math.hypot(px - qx, py - qy) <= radius + EPS:
                            return {"x": x, "facing": facing}
        return None

    def server_method(self, gate, node, state, debug=False):
        m = self.m
        if gate.large and not (m.w5 is not None and m.w5.can_ram(state)):
            return None
        if m.has_pulse(state) and self.server_pulse_shot(gate, node, state, debug) is not None:
            return "pulse"
        if m.has_pound(state) and m.pound_hits(gate, node, state, debug):
            return "ground_pound"
        return None

    def can_open(self, gate, node, state, debug=False, use_laser=True):
        m = self.m
        if getattr(node, "pinched", False):
            return False
        if gate.kind == "airplane":
            return m.has_pulse(state) and m.pulse_hits(gate.openers, node, state, debug)
        if gate.kind == "session":
            return self.session_switch(gate, node, state) is not None
        if gate.kind == "server":
            return self.server_method(gate, node, state, debug) is not None
        return False

    # --- Comprobaciones estaticas y sobre el camino ---

    def check(self, validator, start, goal_cells):
        rep = validator.report
        m = self.m
        T = m.T
        info = {"switches": [], "sessions": [], "servers": [], "copies": [], "photos": self.photos,
                "zones": [dict(z) for z in self.zones]}
        validator.result["world6"] = info
        # Nodos de sesion: su interruptor a 3-4 tiles y el nodo dentro de su radio.
        for g in self.sessions:
            near = self.zone_switches(g)
            if not near:
                if not self.switches:
                    rep.error("%s: no hay ningun interruptor Modo Avion en el nivel y ningun gesto lo cierra (§3.9)"
                              % g.label(), g.row, g.col, g.label())
                else:
                    best = min(self.switches, key=lambda s: _dist(s.center, g.center))
                    rep.error("%s fuera del radio de su interruptor: el mas cercano (%s) esta a %.1f tiles y la "
                              "zona mide %.0f" % (g.label(), best.obj_id, _dist(best.center, g.center) / T,
                                                  self.radius_px / T), g.row, g.col, g.label())
                info["sessions"].append({"id": g.obj_id, "switch": None})
                continue
            for sw in near:
                d = _dist(sw.center, g.center) / T
                if d < SWITCH_MIN_TILES - EPS:
                    rep.error("%s a %.1f tiles de %s: el interruptor va a %g-%g tiles del nodo (el pulso que lo "
                              "enciende renovaria la sesion)" % (sw.label(), d, g.label(), SWITCH_MIN_TILES,
                                                                 self.radius_px / T), sw.row, sw.col, sw.label())
            info["sessions"].append({"id": g.obj_id, "switch": near[0].obj_id,
                                     "distance_tiles": round(_dist(near[0].center, g.center) / T, 2)})
        # Zonas: una celda segura (con suelo, sin pinchos, fuera de los nodos y de la onda de los de servidor).
        world = m.world(frozenset(), False)
        wave = int(self.server.get("wave_tiles", 2))
        unsafe = set()
        for s in self.servers:
            for c in range(s.col - wave, s.col + s.width + wave):
                unsafe.add((c, s.base_row))
        for sw in self.switches:
            safe = []
            for r in range(m.rows):
                for c in range(m.cols):
                    node = (c, r)
                    if not self.in_zone(sw, node) or (c, r) in unsafe:
                        continue
                    if world.solid[r][c] or r + 1 >= m.rows or not world.support[r + 1][c]:
                        continue
                    x, feet = (c + 0.5) * T, (r + 1) * T
                    if world.collides(x, feet) or world.in_hazard(x, feet):
                        continue
                    if any(self._touches(node, g.node_rect) for g in self.sessions + self.servers):
                        continue
                    safe.append(node)
            info["switches"].append({"id": sw.obj_id, "cell": [sw.cell[1], sw.cell[0]], "safe_cells": len(safe)})
            if not safe:
                rep.error("zona sin senal de %s sin ninguna celda segura (con suelo, sin pinchos, fuera de los nodos y "
                          "de la onda de un nodo de servidor)" % sw.label(), sw.row, sw.col, sw.label())
        # Nodos de servidor: la grande pide la Combinacion.
        for s in self.servers:
            combo = m.w5 is not None and m.w5.combo_possible
            info["servers"].append({"id": s.obj_id, "large": s.large, "health": s.health})
            if s.large and not combo:
                rep.error("%s: su tapa solo la rompe la Embestida y el nivel no tiene la Combinacion" % s.label(),
                          s.row, s.col, s.label())
        self._check_copies(validator, info)
        self._check_remix(validator, info)
        main = getattr(validator, "main", None)
        if main is not None and not main.get("ok"):
            for ph in self.photos:
                if not ph["lit"]:
                    c, r = ph["cells"][0]
                    rep.error("foto de la galeria %s apagada (sin %s): el camino no puede pasar por ella"
                              % (ph["id"], ph["memory"]), r, c, ph["id"])
        if main is not None and main.get("ok"):
            used = {st["gate"].gid for st in main["stages"] if st.get("gate") is not None}
            for entry in info["sessions"]:
                entry["on_path"] = "session:" + entry["id"] in used
            for entry in info["servers"]:
                entry["on_path"] = "server:" + entry["id"] in used

    def _check_copies(self, validator, info):
        rep = validator.report
        opt = self.opt
        min_warn = int(opt.get("min_warn_frames", 0))
        types = opt.get("types", {})
        for e in self.m.level.get("enemies", []):
            params = e.get("params") if isinstance(e.get("params"), dict) else {}
            if params.get("optimized") is not True:
                continue
            kind = e.get("type")
            spec = types.get(kind)
            entry = {"id": e.get("id"), "type": kind, "world": spec.get("world") if spec else None}
            info["copies"].append(entry)
            if spec is None:
                rep.error("copia optimizada %s: el tipo %s no tiene copia (seccion optimized.types)" % (e.get("id"), kind),
                          e.get("y"), e.get("x"), e.get("id"))
                continue
            # La Copia de Tienda tira siempre (su campo se ve): no tiene estado de aviso.
            if min_warn < MIN_WARN_FRAMES or (kind != "offer_sign" and not spec.get("warn_states")):
                rep.error("copia optimizada %s sin aviso visual: min_warn_frames %d (minimo %d) y warn_states %s"
                          % (e.get("id"), min_warn, MIN_WARN_FRAMES, spec.get("warn_states") or "vacio"),
                          e.get("y"), e.get("x"), e.get("id"))

    def _piece_worlds(self):
        root = self.m.rules.root
        out = {}
        for n in range(2, 6):
            for kind in _load(root, "data", "world%d_objects.json" % n).get("types", {}):
                out.setdefault(kind, n)
        return out

    def _check_remix(self, validator, info):
        """Cada pieza de un mundo dentro de una zona remix de ese mundo (solo en niveles del Mundo 6)."""
        if self.m.level.get("world") != 6:
            return
        rep = validator.report
        worlds = self._piece_worlds()
        types = self.opt.get("types", {})
        pieces = []
        for e in self.m.level.get("enemies", []):
            params = e.get("params") if isinstance(e.get("params"), dict) else {}
            if params.get("optimized") is True and e.get("type") in types:
                pieces.append(("copia optimizada %s" % e.get("id"), int(types[e["type"]].get("world", 1)),
                               e.get("x", 0), e.get("y", 0)))
        for o in self.m.level.get("objects", []):
            n = worlds.get(o.get("type"))
            if n is not None and o.get("type") not in WORLD6_TYPES:
                oid = (o.get("params") or {}).get("id", "%s_%d_%d" % (o.get("type"), o.get("x", 0), o.get("y", 0)))
                pieces.append(("%s %s" % (o.get("type"), oid), n, o.get("x", 0), o.get("y", 0)))
        bad = []
        for what, n, x, y in pieces:
            inside = any(z["world"] == n and z["zone"][0] <= x < z["zone"][0] + z["zone"][2]
                         and z["zone"][1] <= y < z["zone"][1] + z["zone"][3] for z in self.zones)
            if not inside:
                bad.append(what)
                rep.error("%s es del Mundo %d y esta fuera de una zona remix de su mundo" % (what, n), y, x, what)
        info["remix"] = {"pieces": len(pieces), "outside": bad}

    # --- Pasos del plan ---

    def gate_steps(self, planner, g, n, state):
        m = self.m
        if g.kind == "airplane":
            return [{"action": "airplane", "at": n, "shot": m.pulse_shot(g.openers, n, state), "state": state,
                     "switch": g.obj_id, "target": {"type": "airplane_switch", "id": g.obj_id}}]
        if g.kind == "session":
            sw = self.session_switch(g, n, state)
            return [{"action": "close_session", "at": n, "state": state, "seconds": self.close_s,
                     "switch": sw.obj_id if sw else None, "target": {"type": "session_node", "id": g.obj_id}}]
        if g.kind == "server":
            how = self.server_method(g, n, state) or "pulse"
            shot = self.server_pulse_shot(g, n, state) if how == "pulse" else {"x": m.pound_x(g, n, state, False),
                                                                             "facing": 1}
            step = {"action": "disconnect_node", "at": n, "state": state, "with": how, "hits": g.health,
                    "cap": g.large, "shot": shot, "target": {"type": "server_node", "id": g.obj_id}}
            if g.large and m.w5 is not None:
                step["energy_w5"] = m.w5.combo_cost + m.rules.dash_cost
            return [step]
        return []

    def duration(self, planner, s):
        r = planner.rules
        a = s["action"]
        if a == "airplane":
            return r.pulse_pose_s
        if a == "close_session":
            return s.get("seconds", self.close_s)
        if a == "disconnect_node":
            per = r.pulse_pose_s if s.get("with") == "pulse" else r.pound_s
            # Embestida a la tapa (salto + Deslizar + abajo) antes de los golpes: unos 0,8 s.
            return per * int(s.get("hits", 1)) + (0.8 if s.get("cap") else 0.0)
        return 0.0

    def plan(self, planner, steps):
        """Tiempo de la zona sin senal: entre el pulso al interruptor y el final de session_close_s quieto en la
        zona, el tiempo del mundo que queda de active_s es >= el margen de tiempo del nivel."""
        info = planner.v.result.setdefault("world6", {})
        planner.timeline(steps)
        margin = float(planner.rules.time_margin) if getattr(planner.rules, "time_margin", None) is not None else 1.5
        last = {}
        first_close = {}
        active_of = {g.obj_id: getattr(g, "active_s", self.active_s) for g in self.switches}
        out = []
        for s in steps:
            if s["action"] == "airplane":
                last[s["switch"]] = s
                first_close.pop(s["switch"], None)
            elif s["action"] == "close_session":
                a = last.get(s.get("switch"))
                node = s.get("at")
                if a is None:
                    planner.error("nodo de sesion %s: el camino no enciende antes su interruptor" % s["target"]["id"],
                                  node)
                    continue
                opened = a["tw"] + planner.duration(a)
                # Tanda K7: dos nodos en la misma zona cuentan a la vez (session_node.gd cuenta en cuanto la zona
                # lo cubre): el segundo cierre seguido de la misma apertura se cierra cuando el primero.
                tw = first_close.setdefault(s["switch"], s["tw"])
                left = active_of.get(s["switch"], self.active_s) - (tw - opened) - self.close_s
                out.append({"id": s["target"]["id"], "switch": s["switch"], "travel_s": round(s["tw"] - opened, 2),
                            "left_s": round(left, 2)})
                if left < margin - EPS:
                    planner.error("nodo de sesion %s: la zona de %s se cierra antes (quedan %.1f s al cerrarlo; hace "
                                  "falta un margen de %.1f s)" % (s["target"]["id"], s["switch"], left, margin), node)
        info["session_times"] = out
        return steps

    def budget(self, planner):
        target = planner.level.get("target_duration_s")
        info = planner.v.result.setdefault("world6", {})
        dur = planner.info.get("duration_s")
        if not target or dur is None:
            info["budget"] = {"duration_s": dur, "target_s": None}
            return
        pct = float(dur) / float(target)
        info["budget"] = {"duration_s": dur, "target_s": target, "pct": round(pct * 100.0, 1),
                          "range": [BUDGET[0] * 100, BUDGET[1] * 100]}
        if not (BUDGET[0] - EPS <= pct <= BUDGET[1] + EPS):
            planner.warning("presupuesto de camino: %.1f s es el %.0f %% de los %d s del objetivo (fuera del %d-%d %%)"
                            % (dur, pct * 100.0, int(target), BUDGET[0] * 100, BUDGET[1] * 100))

    # --- Exportacion y texto ---

    def export_extra(self, item, s):
        a = s["action"]
        if a == "airplane":
            item["switch"] = s.get("switch")
        elif a == "close_session":
            item["switch"] = s.get("switch")
            item["seconds"] = s.get("seconds")
        elif a == "disconnect_node":
            item["with"] = s.get("with")
            item["hits"] = s.get("hits")
            item["cap"] = bool(s.get("cap"))

    def describe_gate(self, g, n, stage):
        where = "(fila %d, columna %d)" % (n[1], n[0])
        if g.kind == "airplane":
            return {"action": "airplane", "from": [n[1], n[0]], "object": g.label(),
                    "text": "pulso desde %s -> enciende %s (zona sin senal %.0f s)" % (where, g.label(),
                                                                                    getattr(g, "active_s", self.active_s))}
        if g.kind == "session":
            sw = self.session_switch(g, n, stage["state"])
            return {"action": "close_session", "from": [n[1], n[0]], "object": g.label(),
                    "text": "quieto %.0f s en %s dentro de la zona de %s, sin tocar el nodo -> cierra %s"
                            % (self.close_s, where, sw.obj_id if sw else "?", g.label())}
        how = self.server_method(g, n, stage["state"]) or "?"
        verb = {"pulse": "pulso", "ground_pound": "golpe al suelo"}.get(how, how)
        cap = "Embestida a la tapa y " if g.large else ""
        return {"action": "disconnect_node", "from": [n[1], n[0]], "object": g.label(),
                "text": "%s%s x%d desde %s -> desconecta %s" % (cap, verb, g.health, where, g.label())}


def format_lines(result):
    w6 = result.get("world6")
    if not w6:
        return []
    out = []
    for s in w6.get("switches", []):
        out.append("  interruptor Modo Avion %s: %d celda(s) segura(s) en su zona" % (s["id"], s["safe_cells"]))
    times = {t["id"]: t for t in w6.get("session_times", [])}
    for s in w6.get("sessions", []):
        t = times.get(s["id"])
        extra = "; en el camino, quedan %.1f s de zona al cerrarlo" % t["left_s"] if t else ""
        out.append("  nodo de sesion %s: %s%s" % (
            s["id"], "interruptor %s a %.1f tiles" % (s["switch"], s["distance_tiles"]) if s.get("switch")
            else "sin interruptor", extra))
    for s in w6.get("servers", []):
        out.append("  nodo de servidor %s%s: vida %d%s" % ("grande " if s["large"] else "", s["id"], s["health"],
                                                            "; en el camino" if s.get("on_path") else ""))
    for c in w6.get("copies", []):
        out.append("  copia optimizada %s (%s, Mundo %s)" % (c["id"], c["type"], c["world"]))
    remix = w6.get("remix")
    if remix is not None:
        out.append("  zonas remix: %d; piezas de otros mundos: %d%s" % (
            len(w6.get("zones", [])), remix["pieces"],
            "; fuera de su zona: %s" % ", ".join(remix["outside"]) if remix["outside"] else ", todas en su zona"))
    for ph in w6.get("photos", []):
        out.append("  foto de la galeria %s: %s (%s)" % (ph["id"], "encendida" if ph["lit"] else "APAGADA",
                                                          ph["memory"]))
    bud = w6.get("budget")
    if bud and bud.get("target_s"):
        out.append("  presupuesto de camino: %.1f s = %.0f %% de %d s (objetivo %d-%d %%)" % (
            bud["duration_s"], bud["pct"], int(bud["target_s"]), bud["range"][0], bud["range"][1]))
    return out
