#!/usr/bin/env python3
"""Validador de ARENAS DE JEFE (kind "boss"; paso 5 de docs/propuesta-jefe-alerta-mayor.md §6, §4.2).

Una pelea no es un camino de P a G: tools/validate_level.py delega aqui las arenas (data/levels/<m>-boss.json)
y este modulo comprueba, con los datos del jefe (data/bosses/<boss>.json: arena, fases, laps y
validation_model) y los mismos valores de juego que el validador de niveles (Rules: fisica, pulso, laser,
Debug, dash, energia y mejoras de data/upgrades.json):

  1. Terreno: desde P se alcanzan los dos carriles (suelo y alto) con la fisica de Isak (el modelo de
     validate_level sobre la geometria de las fases 1-2, sin ataques: tools/level_climbs.py mide esas
     subidas con el Isak real).
  2. Carriles: el dano de un carril (barrido del banner o rafaga de notificaciones) no alcanza a Isak de pie
     en el otro (el otro es el refugio), y ningun ataque barre los dos a la vez: los barridos de la fase 1
     (aviso + recorrido) caben en su intervalo y las rafagas de la fase 2 (aviso + disparos + cruce) en el
     suyo.
  3. Cargadores: desde cada celda del suelo hay uno a charger_max_tiles como mucho y otro a
     charger_second_max_tiles (por si el primero se enfria); ninguno bajo una plataforma ni donde aterriza
     el jefe en la fase 1.
  4. Avisos: todo ataque se anticipa de 6 a 12 cuadros (regla fija del diseño), contados en tiempo del mundo;
     con el Debug (debug_world_scale del nivel, 0,7 en la arena) duran 1 / escala veces mas en tiempo real,
     nunca menos que sin el (escala <= 1).
  5. Alcance del nucleo en cada sitio de ventana (fase 1: suelo del centro; fase 2: las plataformas del
     escudo, con su boton al alcance del pulso; fase 3: los sitios de las copias de cada acceso): pulso desde
     una celda de pie alcanzable (circulo del pulso contra el del nucleo) y laser desde una celda de pie de su
     carril (el haz a la altura del celular, sin terreno en medio).
  6. Ventanas con k = window_k (propuesta-1-2.md §0.1): ventana (s del mundo) >= k x (recorrido desde la
     peor celda de window_from + carga del Debug + pose del pulso que marca + pose del primer laser), con la
     estrategia mas favorable (Debug al llegar, Debug primero o Debug cargado en marcha —la carga no para a
     Isak—: con el Debug activo el mundo va a la escala del nivel, debug_world_scale, o a la global, y el
     recorrido cuenta menos en tiempo del mundo). En la fase 2 la ventana empieza al
     cerrar el escudo (recorrido 0) y el escudo debe esperar perch_s >= k x (recorrido + pose del pulso).
  7. Fase 3 por acceso: nunca dos ondas de campana a la vez en ningun paso del compas (hueco seguro), cada
     campana cabe en el compas mas corto (aviso + onda + reposo), las plataformas que parpadean encendidas
     >= aviso + 0,25 s con el compas mas corto, copias <= sitios y lanzamientos <= copias.
  7c. Subida a la plataforma central en la fase 3 (§6.4; Raíz, cuarta copia): con la geometria de la fase 3
     (laterales que parpadean: de una via si one_way, si no macizas) hay camino desde el suelo de window_from
     a la central pasando por una lateral, sin el dash (el Debug puede seguir activo) o con el salto + dash
     aereo (soltando el Debug: no se combinan); la lateral encendida da tiempo a aterrizar y despegar antes de
     su aviso (compas mas corto, sin el Debug: a x1); la ventana cubre ademas la espera a que la lateral se
     encienda; y hay celdas de la central fuera de la onda de las campanas desde las que el pulso llega al
     nucleo (y la de llegada tampoco esta bajo una campana).
  7b. Marca (§6.4): en la marca de cada acceso (mark_duration_s, tiempo del mundo; el caso peor es sin el
     Debug, a x1) caben los laseres de la peor ventana de la pelea torpe (golpes / dano + fallados).
  8. ENERGIA (§2.4.7): la pelea torpe de validation_model (por acceso y fase: ventanas con sus golpes,
     Debug por ventana con debug_drain_scale del nivel, dashes, laseres fallados) con la barra base (100),
     con el tope del acceso y con todo al maximo: el pico por ventana <= energia maxima - min_margin. Informa
     del gasto, las cargas de 50 y el desvio por fase.

Uso: python3 tools/validate_level.py data/levels/1-boss.json (o este modulo directamente, con las mismas
opciones basicas: python3 tools/validate_boss.py [--json] [--upgrades ...] data/levels/1-boss.json).
"""

import argparse
import copy
import heapq
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import upgrade_catalog  # noqa: E402
import validate_level as vl  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EPS = 1e-6
# Regla fija: todo ataque se anticipa de 6 a 12 cuadros.
TELEGRAPH_FRAMES = (6, 12)
# Tiempo de una subida de 2 tiles (un salto hasta la repisa; aproximado).
CLIMB_S = 0.45
MAX_TRACK = "max"
# Reaccion en una lateral que parpadea: de aterrizar a despegar otra vez (s; §6.4, subida a la central).
LATERAL_REACT_S = 0.2
CENTER_SPOT = "platform_center"
# Parte del enfriamiento del dash en que Isak puede volver corriendo hacia atras (§6.4, rafaga).
DASH_RETREAT_FRACTION = 0.5
INF_S = float("inf")


def load_json(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def _err(errors, message, row=None, col=None):
    errors.append({"message": message, "row": row, "col": col, "object": None})


# --- Geometria ---

def geometry_level(level, phase_objects=False, keep_types=()):
    """Copia del nivel sin el jefe ni los ataques (para el modelo de movimiento de validate_level): sin
    enemigos, solo los cargadores (y los objetos de keep_types) y una G de servicio en la ultima celda libre del
    suelo de la fila de P."""
    g = copy.deepcopy(level)
    for key in ("kind", "boss"):
        g.pop(key, None)
    g["id"] = "arena_test"
    g["enemies"] = []
    g["objects"] = [o for o in g.get("objects", []) if o.get("type") == "charger" or o.get("type") in keep_types]
    g.pop("validation", None)
    grid = [row.replace("E", ".") for row in g["grid"]]
    pr = next(r for r, row in enumerate(grid) if "P" in row)
    row = list(grid[pr])
    for c in range(len(row) - 1, -1, -1):
        if row[c] == ".":
            row[c] = "G"
            break
    grid[pr] = "".join(row)
    g["grid"] = grid
    return g


class Arena:
    """Datos de la arena: celdas de pie alcanzables desde P, sitios, carriles y cargadores."""

    def __init__(self, level, boss, rules, keep_types=()):
        self.level = level
        self.boss = boss
        self.rules = rules
        self.T = float(level["tile_size"])
        self.grid = level["grid"]
        self.rows, self.cols = len(self.grid), len(self.grid[0])
        geo = geometry_level(level, keep_types=keep_types)
        validator = vl.Validator(geo, rules)
        self.model = validator.model
        start = next((c, r) for r, row in enumerate(geo["grid"]) for c, ch in enumerate(row) if ch == "P")
        cost, _ = vl.search(self.model, start, self.model.initial, rules.limit, debug=False)
        self.reachable = set(cost)
        self.world = self.model.world(self.model.initial)
        self.arena = boss.get("arena", {})
        self.spots = {k: (float(v[0]), int(v[1])) for k, v in self.arena.get("spots", {}).items()}
        self.lanes = self.arena.get("lanes", {})
        self.chargers = [(o["x"], o["y"], o.get("params", {})) for o in level.get("objects", [])
                         if o.get("type") == "charger"]

    def solid(self, c, r):
        if not (0 <= c < self.cols and 0 <= r < self.rows):
            return True
        return self.grid[r][c] == "#"

    def lane_cells(self, lane):
        """Celdas de pie de un carril (fila de encima de su superficie) dentro de sus columnas."""
        data = self.lanes[lane]
        r = int(data["surface_row"]) - 1
        return [(c, r) for c in range(int(data["from_col"]), int(data["to_col"]) + 1) if self.world.is_node(c, r)]

    def spot_feet(self, spot):
        x, surface = self.spots[spot]
        return (x * self.T, surface * self.T)

    def core_pos(self, spot):
        fx, fy = self.spot_feet(spot)
        off = self.arena.get("core_offset_px", [0, -56])
        return (fx + float(off[0]), fy + float(off[1]))

    def feet(self, node):
        c, r = node
        return ((c + 0.5) * self.T, (r + 1) * self.T)

    def phone(self, node, facing):
        fx, fy = self.feet(node)
        return (fx + facing * self.rules.phone_x, fy + self.rules.phone_y)

    def travel_s(self, a, b):
        """Recorrido aproximado corriendo de la celda a a la b (s reales): horizontal a run_speed y un salto
        por cada 2 filas de diferencia."""
        dx = abs(a[0] - b[0]) * self.T / self.rules.run_speed
        climbs = math.ceil(abs(a[1] - b[1]) / 2.0)
        return dx + climbs * CLIMB_S


# --- Reglas ---

def _telegraphs(boss, root):
    """(nombre, cuadros) de todos los avisos de la pelea."""
    out = []
    p1, p2, p3 = boss.get("phase1", {}), boss.get("phase2", {}), boss.get("phase3", {})
    for name, value in (("fase 1: escupir Burbujas", p1.get("spit_warn_frames")),
                        ("fase 2: pop-up", p2.get("popup_warn_frames")),
                        ("fase 2: rafaga", p2.get("burst_warn_frames")),
                        ("fase 3: dividirse", p3.get("split_warn_frames")),
                        ("fase 3: lanzamiento", p3.get("launch_warn_frames"))):
        out.append((name, value))
    banner = load_json(os.path.join(root, "data", "enemies", "spam_banner.json"))
    out.append(("fase 1: barrido (spam_banner)", banner.get("anticipation_frames")))
    bell = load_json(os.path.join(root, "data", "enemies", "alarm_bell.json"))
    out.append(("fase 3: campana (alarm_bell)", bell.get("anticipation_frames")))
    catalog = load_json(os.path.join(root, "data", "world1_objects.json"))
    out.append(("fase 3: plataforma que parpadea", catalog.get("blink_platform", {}).get("warn_frames")))
    return out


def anim_fps(boss):
    return float(boss.get("arena", {}).get("anim_fps", 12.0))


def check_lanes(arena, boss, root, errors, report):
    """Carriles: alcanzables, separados (refugio) y nunca barridos a la vez."""
    T = arena.T
    banner = load_json(os.path.join(root, "data", "enemies", "spam_banner.json"))
    lanes = {}
    for lane in ("floor", "high"):
        if lane not in arena.lanes:
            _err(errors, "falta el carril '%s' en arena.lanes" % lane)
            return
        cells = arena.lane_cells(lane)
        reach = [c for c in cells if c in arena.reachable]
        if not reach:
            _err(errors, "el carril '%s' no tiene celdas de pie alcanzables desde P" % lane)
        lanes[lane] = float(arena.lanes[lane]["surface_row"]) * T
    hb = arena.rules.hitbox_h
    shot_h = float(boss.get("phase2", {}).get("shot_size_px", [64, 32])[1])
    dmg_h = float(banner["damage_size"][1])
    dmg_bottom = float(banner["damage_bottom_px"])
    for lane, feet in lanes.items():
        bands = [("barrido", feet - dmg_bottom - dmg_h, feet - dmg_bottom),
                 ("rafaga", feet + arena.rules.phone_y - shot_h / 2.0, feet + arena.rules.phone_y + shot_h / 2.0)]
        for other, ofeet in lanes.items():
            if other == lane:
                continue
            for what, top, bottom in bands:
                if top < ofeet and bottom > ofeet - hb:
                    _err(errors, "el %s del carril '%s' alcanza a Isak de pie en el carril '%s' (no hay refugio)"
                         % (what, lane, other))
    # Fase 1: barridos alternos.
    p1 = boss.get("phase1", {})
    interval = float(p1.get("sweep_interval_s", 0.0))
    warn = float(banner["anticipation_frames"]) / float(banner["anim_fps"])
    busy = 0.0
    for sw in p1.get("sweeps", []):
        lane = arena.lanes.get(sw.get("lane"))
        if lane is None:
            _err(errors, "fase 1: barrido en un carril desconocido '%s'" % sw.get("lane"))
            continue
        span = int(lane["to_col"]) - int(lane["from_col"]) + 1
        entry = int(sw.get("entry_col", -1))
        d = int(sw.get("direction", 0))
        if not ((entry == int(lane["from_col"]) and d == 1) or (entry == int(lane["to_col"]) and d == -1)):
            _err(errors, "fase 1: el barrido del carril '%s' debe entrar por un extremo hacia dentro" % sw.get("lane"))
        r = int(lane["surface_row"]) - 1
        for c in range(int(lane["from_col"]), int(lane["to_col"]) + 1):
            if arena.solid(c, r):
                _err(errors, "fase 1: celda solida en el pasillo del barrido del carril '%s'" % sw.get("lane"), r, c)
                break
        sweep = (span * T - float(banner["banner_size"][0])) / float(banner["sweep_speed_px_s"])
        busy = max(busy, warn + sweep)
    lanes_used = {sw.get("lane") for sw in p1.get("sweeps", [])}
    if len(lanes_used) > 1 and busy > interval + EPS:
        _err(errors, "fase 1: un barrido dura %.2f s (aviso + recorrido) y salen cada %.2f s: barrerian los dos "
                     "carriles a la vez" % (busy, interval))
    report["sweep_busy_s"] = round(busy, 3)
    report["sweep_interval_s"] = interval
    # Fase 2: rafagas.
    p2 = boss.get("phase2", {})
    lane = arena.lanes.get("floor", {})
    span = (int(lane.get("to_col", 0)) - int(lane.get("from_col", 0)) + 1) * T
    burst = float(p2.get("burst_warn_frames", 9)) / anim_fps(boss) \
        + (int(p2.get("burst_shots", 1)) - 1) * float(p2.get("burst_spacing_s", 0.0)) \
        + span / max(float(p2.get("shot_speed_px_s", 1.0)), 1.0)
    every = float(p2.get("burst_every_s", 0.0))
    if burst > every + EPS:
        _err(errors, "fase 2: una rafaga dura %.2f s (aviso + disparos + cruce) y salen cada %.2f s: dos rafagas "
                     "(y dos carriles) a la vez" % (burst, every))
    report["burst_busy_s"] = round(burst, 3)
    report["burst_every_s"] = every
    # Rafaga atravesable con el dash (§6.4): entre dos notificaciones (tiempo del mundo; el caso peor es sin el
    # Debug, a x1) el dash vuelve a estar listo (duracion + enfriamiento, tiempo real) y cada notificacion
    # pasa por Isak dentro de la invulnerabilidad del dash. El dash acerca a Isak dash_distance a la siguiente
    # (dash_distance / velocidad de la notificacion antes); en el enfriamiento vuelve corriendo hacia atras,
    # aprox. la mitad del enfriamiento a run_speed (la otra mitad frena la velocidad de salida del dash).
    # Calibrado con el Isak real en tests/test_alert_major.gd (0,85 s no basta; 0,9 s si).
    r = arena.rules
    spacing = float(p2.get("burst_spacing_s", 0.0))
    retreat = min(r.dash_distance, r.run_speed * r.dash_cooldown_s * DASH_RETREAT_FRACTION)
    cycle = r.dash_duration + r.dash_cooldown_s \
        + (r.dash_distance - retreat) / max(float(p2.get("shot_speed_px_s", 1.0)), 1.0)
    shot_w = float(p2.get("shot_size_px", [64, 32])[0])
    passing = (shot_w + r.hitbox_w) / max(float(p2.get("shot_speed_px_s", 1.0)), 1.0)
    if int(p2.get("burst_shots", 1)) > 1 and spacing + EPS < cycle:
        _err(errors, "fase 2: las notificaciones de la rafaga salen cada %.2f s y el dash tarda %.2f s en volver: "
                     "no se atraviesa con el dash" % (spacing, cycle))
    if passing > r.dash_invulnerable_s + EPS:
        _err(errors, "fase 2: una notificacion tarda %.2f s en pasar por Isak y el dash es invulnerable %.2f s"
                     % (passing, r.dash_invulnerable_s))
    report["burst_dash"] = {"spacing_s": spacing, "dash_cycle_s": round(cycle, 3), "pass_s": round(passing, 3),
                            "invulnerable_s": r.dash_invulnerable_s}


def check_chargers(arena, boss, errors, report):
    model = boss.get("validation_model", {})
    max1 = float(model.get("charger_max_tiles", 4))
    max2 = float(model.get("charger_second_max_tiles", 7))
    floor = arena.lane_cells("floor") if "floor" in arena.lanes else []
    xs = [c for c, r, _ in arena.chargers]
    if not xs:
        _err(errors, "la arena no tiene cargadores")
        return
    worst1 = worst2 = 0.0
    for c, r in floor:
        d = sorted(abs(c - x) for x in xs)
        worst1 = max(worst1, d[0])
        if d[0] > max1 + EPS:
            _err(errors, "celda del suelo sin cargador a %g tiles o menos (el mas cercano a %d)" % (max1, d[0]), r, c)
        if len(d) > 1:
            worst2 = max(worst2, d[1])
            if d[1] > max2 + EPS:
                _err(errors, "celda del suelo sin un segundo cargador a %g tiles o menos (a %d)" % (max2, d[1]), r, c)
    down = boss.get("arena", {}).get("body_down_px", [128, 128])
    spot = boss.get("phase1", {}).get("window_spot")
    if spot in arena.spots:
        fx, _ = arena.spot_feet(spot)
        lo, hi = (fx - float(down[0]) / 2.0) / arena.T, (fx + float(down[0]) / 2.0) / arena.T
    else:
        lo = hi = None
    for c, r, params in arena.chargers:
        if lo is not None and lo - 1 <= c < hi + 1:
            _err(errors, "cargador en la zona donde aterriza el jefe en la fase 1", r, c)
        for rr in range(r - 2, r):
            if 0 <= rr < arena.rows and arena.grid[rr][c] == "-":
                _err(errors, "cargador bajo una plataforma", r, c)
                break
        if (c, r) not in arena.reachable:
            _err(errors, "cargador no alcanzable desde P", r, c)
    report["charger_worst_tiles"] = worst1
    report["charger_second_worst_tiles"] = worst2


def check_telegraphs(boss, root, errors, report, world_scale=1.0):
    """Avisos en cuadros del mundo (6-12). Con el Debug el mundo va a `world_scale` (<= 1): en tiempo real
    duran 1 / world_scale veces mas, nunca menos que sin el Debug (accesibilidad, §6.4)."""
    lo, hi = TELEGRAPH_FRAMES
    items = []
    for name, frames in _telegraphs(boss, root):
        if not isinstance(frames, (int, float)) or not lo <= frames <= hi:
            _err(errors, "aviso de '%s': %s cuadros (deben ser de %d a %d)" % (name, frames, lo, hi))
        items.append((name, frames))
    if not 0.0 < world_scale <= 1.0 + EPS:
        _err(errors, "con el Debug el mundo va a x%g: los avisos durarian menos que sin el Debug" % world_scale)
    check_art_telegraphs(boss, errors, report)
    report["telegraphs"] = items
    report["debug_world_scale"] = round(world_scale, 3)


def check_art_telegraphs(boss, errors, report):
    """Arte final (paso 16, 2026-10-22): la animacion de inflarse (aviso de escupir y de dividirse) va por
    tiempo y no puede durar mas que esos avisos (si no, el ataque saldria con el cuerpo a medio inflar) ni
    menos de 6 cuadros del mundo; el aviso del lanzamiento (lunge_warn) y el lanzamiento (lunge) van por la
    fraccion de su tiempo en el codigo, asi que duran exactamente launch_warn_frames y lunge_s. Los tiempos
    los manda el codigo: el arte nunca acorta un aviso."""
    art = boss.get("art")
    if not art:
        return
    anims = art.get("anims", {})
    fps = anim_fps(boss)
    lo = TELEGRAPH_FRAMES[0] / fps
    inflate = anims.get("inflate")
    if inflate:
        dur = float(inflate.get("frames", 0)) / float(inflate.get("fps", 12.0))
        for name, frames in (("escupir", boss.get("phase1", {}).get("spit_warn_frames")),
                             ("dividirse", boss.get("phase3", {}).get("split_warn_frames"))):
            if isinstance(frames, (int, float)) and dur > frames / fps + EPS:
                _err(errors, "arte: inflate dura %.2f s, mas que el aviso de %s (%.2f s)" % (dur, name, frames / fps))
        if dur < lo - EPS:
            _err(errors, "arte: inflate dura %.2f s (< %d cuadros del mundo)" % (dur, TELEGRAPH_FRAMES[0]))
        report["art_inflate_s"] = round(dur, 3)
    for name in ("hover", "inflate", "descend", "ascend", "window", "lunge_warn", "lunge"):
        if name not in anims:
            _err(errors, "arte: falta la animacion '%s' en art.anims" % name)


def _reach_cells(arena, spot):
    """(celdas de pulso, celdas de laser) alcanzables desde P para el nucleo en `spot`."""
    core = arena.core_pos(spot)
    radius = arena.rules.pulse_radius + float(load_json(os.path.join(arena.rules.root, "data", "weak_point.json"))
                                                 ["radius_px"])
    core_r = radius - arena.rules.pulse_radius
    pulse, laser = [], []
    for node in sorted(arena.reachable):
        for facing in (1.0, -1.0):
            px, py = arena.phone(node, facing)
            if math.hypot(px - core[0], py - core[1]) <= radius + EPS:
                pulse.append((node, facing))
            dx = core[0] - px
            if abs(py - core[1]) <= core_r and dx * facing > 0 and abs(dx) <= arena.rules.laser_range:
                r = node[1]
                c0, c1 = sorted((int(px // arena.T), int(core[0] // arena.T)))
                if not any(arena.solid(c, r) for c in range(c0, c1 + 1)):
                    laser.append((node, facing))
    return pulse, laser


def _window_need(arena, travel):
    """Tiempo del mundo minimo de una ventana con el recorrido `travel` (s reales): la mejor de dos
    estrategias (Debug al llegar o Debug primero)."""
    r = arena.rules
    poses = r.pulse_pose_s + r.laser_pose_s
    after = travel + r.debug_hold_s + r.debug_world_scale * poses
    first = r.debug_hold_s + r.debug_world_scale * (travel + poses)
    # Debug cargado en marcha (§6.4): la carga no para a Isak (solo impide el dash); corre mientras carga y el
    # resto del recorrido va ya con el mundo lento.
    running = r.debug_hold_s + r.debug_world_scale * (max(travel - r.debug_hold_s, 0.0) + poses)
    return min(after, first, running)


def check_windows(arena, boss, errors, report):
    model = boss.get("validation_model", {})
    k = float(model.get("window_k", 2.0))
    froms = model.get("window_from", {})
    p1, p2, p3 = boss.get("phase1", {}), boss.get("phase2", {}), boss.get("phase3", {})
    out = []

    def from_cells(phase):
        spec = froms.get(str(phase), {"lane": "floor", "cols": [0, arena.cols - 1]})
        cells = [n for n in arena.lane_cells(spec.get("lane", "floor"))
                 if spec["cols"][0] <= n[0] <= spec["cols"][1] and n in arena.reachable]
        return cells

    def worst_travel(cells, targets):
        if not cells or not targets:
            return None
        return max(min(arena.travel_s(a, b) for b in targets) for a in cells)

    def spot_check(phase, spot, window_s, travel_from=True, label=None):
        label = label or spot
        if spot not in arena.spots:
            _err(errors, "fase %d: sitio '%s' no esta en arena.spots" % (phase, spot))
            return
        pulse, laser = _reach_cells(arena, spot)
        if not pulse:
            _err(errors, "fase %d: el nucleo en '%s' no se alcanza con el pulso desde ninguna celda de pie" % (phase, spot))
        if not laser:
            _err(errors, "fase %d: el nucleo en '%s' no se alcanza con el laser desde ninguna celda de pie" % (phase, spot))
        if not pulse:
            return
        travel = worst_travel(from_cells(phase), [n for n, _ in pulse]) if travel_from else 0.0
        if travel is None:
            _err(errors, "fase %d: no hay celdas de salida (window_from) alcanzables" % phase)
            return
        need = k * _window_need(arena, travel)
        if window_s + EPS < need:
            _err(errors, "fase %d: la ventana en '%s' dura %.2f s del mundo y hacen falta %.2f (k = %g x (recorrido "
                         "%.2f s + Debug + poses))" % (phase, label, window_s, need, k, travel))
        out.append({"phase": phase, "spot": label, "window_s": window_s, "need_s": round(need, 3),
                    "travel_s": round(travel, 3), "pulse_cells": len(pulse), "laser_cells": len(laser)})

    spot_check(1, p1.get("window_spot"), float(p1.get("window_s", 0.0)))
    # Fase 2: escudo (boton al alcance del pulso) y ventana desde la plataforma.
    shield = p2.get("shield", {})
    down = boss.get("arena", {}).get("body_down_px", [128, 128])
    for spot in p2.get("perch_spots", []):
        spot_check(2, spot, float(p2.get("window_s", 0.0)), travel_from=False)
        if spot not in arena.spots:
            continue
        fx, fy = arena.spot_feet(spot)
        left, top = fx - float(down[0]) / 2.0, fy - float(down[1])
        bx, by = shield.get("close_button_px", [0, 0])
        size = float(shield.get("close_button_size_px", 24))
        rect = (left + float(bx), top + float(by), size, size)
        cells = []
        for node in arena.reachable:
            for facing in (1.0, -1.0):
                px, py = arena.phone(node, facing)
                cx = min(max(px, rect[0]), rect[0] + rect[2])
                cy = min(max(py, rect[1]), rect[1] + rect[3])
                if math.hypot(px - cx, py - cy) <= arena.rules.pulse_radius + EPS:
                    cells.append(node)
        if not cells:
            _err(errors, "fase 2: el boton del escudo en '%s' no se alcanza con el pulso" % spot)
            continue
        travel = worst_travel(from_cells(2), cells)
        need = k * (travel + arena.rules.pulse_pose_s) if travel is not None else 0.0
        perch = float(p2.get("perch_s", 0.0))
        if perch + EPS < need:
            _err(errors, "fase 2: el escudo en '%s' espera %.2f s y hacen falta %.2f para llegar a su boton "
                         "(k = %g)" % (spot, perch, need, k))
        out.append({"phase": 2, "spot": spot + " (escudo)", "window_s": perch, "need_s": round(need, 3),
                    "travel_s": round(travel or 0.0, 3), "pulse_cells": len(set(cells)), "laser_cells": 0})
    spots = p3.get("copy_spots", [])
    copies = max(int(e.get("phase3", {}).get("copies", 3)) for e in boss.get("laps", {}).values())
    for spot in spots[:copies]:
        spot_check(3, spot, float(p3.get("window_s", 0.0)))
    report["windows"] = out


def _intervals_overlap(a, b, cycle):
    """Dos intervalos [inicio, fin) modulo `cycle` se solapan."""
    for s1, e1 in _wrap(a, cycle):
        for s2, e2 in _wrap(b, cycle):
            if s1 < e2 - EPS and s2 < e1 - EPS:
                return True
    return False


def _wrap(iv, cycle):
    s, e = iv[0] % cycle, iv[0] % cycle + (iv[1] - iv[0])
    if e <= cycle + EPS:
        return [(s, e)]
    return [(s, cycle), (0.0, e - cycle)]


def check_phase3(arena, boss, root, errors, report):
    bell_data = load_json(os.path.join(root, "data", "enemies", "alarm_bell.json"))
    catalog = load_json(os.path.join(root, "data", "world1_objects.json"))
    blink_cfg = catalog.get("blink_platform", {})
    bwarn = float(blink_cfg.get("warn_frames", 9)) / float(blink_cfg.get("anim_fps", 12.0))
    extra = float(blink_cfg.get("min_on_extra_s", 0.25))
    warn = float(bell_data["anticipation_frames"]) / float(bell_data["anim_fps"])
    bells = [e for e in arena.level.get("enemies", []) if e.get("type") == "alarm_bell" and 3 in e.get("active_in_phase", [])]
    blinks = [o for o in arena.level.get("objects", []) if o.get("type") == "blink_platform"
              and 3 in o.get("active_in_phase", [])]
    spots = boss.get("phase3", {}).get("copy_spots", [])
    out = {}
    for lap, entry in sorted(boss.get("laps", {}).items()):
        p3 = entry.get("phase3", {})
        steps = [float(v) for v in p3.get("tempo_steps_s", [])]
        if not steps:
            _err(errors, "vuelta %s: phase3.tempo_steps_s vacio" % lap)
            continue
        shortest = min(steps)
        copies, launches = int(p3.get("copies", 3)), int(p3.get("launches_per_round", 3))
        if copies > len(spots):
            _err(errors, "vuelta %s: %d copias y solo %d sitios (phase3.copy_spots)" % (lap, copies, len(spots)))
        if launches > copies:
            _err(errors, "vuelta %s: %d lanzamientos por ronda y solo %d copias" % (lap, launches, copies))
        for b in bells:
            wave = float(b.get("params", {}).get("wave_s", bell_data["wave_s"]))
            need = warn + wave + float(bell_data.get("min_rest_s", 0.0))
            if shortest + EPS < need:
                _err(errors, "vuelta %s: la campana %s no cabe en el compas de %.2f s (aviso + onda + reposo %.2f s)"
                     % (lap, b["id"], shortest, need))
        for cycle in steps:
            waves = []
            for b in bells:
                p = b.get("params", {})
                wave = float(p.get("wave_s", bell_data["wave_s"]))
                start = float(p.get("offset", 0.0)) * cycle + warn
                waves.append((b["id"], (start, start + wave)))
            for i in range(len(waves)):
                for j in range(i + 1, len(waves)):
                    if _intervals_overlap(waves[i][1], waves[j][1], cycle):
                        _err(errors, "vuelta %s: con el compas de %.2f s suenan a la vez %s y %s (sin hueco seguro)"
                             % (lap, cycle, waves[i][0], waves[j][0]))
        on = float(p3.get("blink_on_fraction", 0.5))
        if blinks and on * shortest + EPS < bwarn + extra:
            _err(errors, "vuelta %s: plataformas que parpadean encendidas %.2f s con el compas de %.2f s: menos que el "
                         "aviso (%.2f s) + %.2f s" % (lap, on * shortest, shortest, bwarn, extra))
        out[lap] = {"tempo_steps_s": steps, "copies": copies, "launches_per_round": launches, "blink_on_fraction": on}
    report["phase3"] = out
    # Campanas fuera de las plataformas que parpadean (§6.4): su onda no cae encima de las laterales, que son el
    # sitio para subir y disparar al nucleo.
    T = arena.T
    half = float(bell_data.get("damage_width_px", 48.0)) / 2.0
    for b in bells:
        cx = (int(b["x"]) + 0.5) * T
        for o in blinks:
            w = int(o.get("params", {}).get("width_tiles", 2))
            if cx + half > int(o["x"]) * T + EPS and cx - half < (int(o["x"]) + w) * T - EPS:
                _err(errors, "la onda de la campana %s cae encima de la plataforma que parpadea %s"
                     % (b["id"], o.get("params", {}).get("id")), int(b["y"]), int(b["x"]))
    report["bell_cols"] = sorted(int(b["x"]) for b in bells)


def phase3_geometry(level):
    """Nivel de la fase 3 para el modelo de movimiento: las celdas de las plataformas que parpadean son '-' si
    son de una via (one_way) y '#' si no (cajas macizas: no se suben desde debajo)."""
    geo = geometry_level(level)
    grid = [list(row) for row in geo["grid"]]
    for o in level.get("objects", []):
        if o.get("type") != "blink_platform" or 3 not in o.get("active_in_phase", []):
            continue
        p = o.get("params", {})
        for c in range(int(o["x"]), int(o["x"]) + int(p.get("width_tiles", 2))):
            grid[int(o["y"])][c] = "-" if p.get("one_way") else "#"
    geo["grid"] = ["".join(r) for r in grid]
    return geo


def _climb_path(model, sources, targets, limit):
    """Mejor camino (lista de (desde, hasta, tipo, dash)) desde alguna celda de `sources` a una de `targets`."""
    best = None
    for src in sources:
        cost, parent = vl.search(model, src, model.initial, limit, debug=False)
        for t in targets:
            if t not in cost:
                continue
            path, n = [], t
            while parent.get(n):
                p, e = parent[n]
                path.append((p, e["to"], e.get("kind"), bool(e.get("dash"))))
                n = p
            path.reverse()
            key = (cost[t], len(path))
            if best is None or key < best[0]:
                best = (key, path)
    return best[1] if best else None


def check_center_climb(arena, boss, root, errors, report):
    """Regla 7c: subida a la plataforma central en la fase 3 (accesos con copia en CENTER_SPOT)."""
    spots = boss.get("phase3", {}).get("copy_spots", [])
    if CENTER_SPOT not in spots or CENTER_SPOT not in arena.spots:
        return
    idx = spots.index(CENTER_SPOT)
    laps = [lap for lap, e in sorted(boss.get("laps", {}).items())
            if int(e.get("phase3", {}).get("copies", 3)) > idx]
    if not laps:
        return
    rules, T = arena.rules, arena.T
    level = arena.level
    _, surface = arena.spots[CENTER_SPOT]
    row = surface - 1
    center_cells = [(c, row) for c in range(arena.cols) if arena.world.is_node(c, row)]
    blinks = [o for o in level.get("objects", []) if o.get("type") == "blink_platform"
              and 3 in o.get("active_in_phase", [])]
    lateral_rows = {int(o["y"]) - 1 for o in blinks}
    lateral_cols = {c for o in blinks for c in range(int(o["x"]), int(o["x"]) + int(o.get("params", {}).get("width_tiles", 2)))}
    spec = boss.get("validation_model", {}).get("window_from", {}).get("3", {"lane": "floor", "cols": [0, arena.cols]})
    sources = [n for n in arena.lane_cells(spec.get("lane", "floor")) if spec["cols"][0] <= n[0] <= spec["cols"][1]]
    out = {"cells": len(center_cells)}
    paths = {}
    for name, dash in (("sin dash", False), ("salto + dash aereo", True)):
        geo = phase3_geometry(level)
        geo["abilities_available"] = dict(geo.get("abilities_available", {}), dash=dash)
        model = vl.Validator(geo, rules).model
        path = _climb_path(model, sources, center_cells, rules.limit)
        if path is not None:
            paths[name] = path
    if not paths:
        _err(errors, "fase 3: la plataforma central no se alcanza desde el suelo (ni con el salto + dash aereo) con "
                     "las laterales de la fase 3")
        report["center_climb"] = out
        return
    # Con el Debug activo no hay dash: si el camino sin dash existe, el Debug puede seguir encendido.
    name = "sin dash" if "sin dash" in paths else "salto + dash aereo"
    path = paths[name]
    out["path"] = name
    out["paths"] = sorted(paths)
    out["moves"] = ["%s %s->%s" % (k + (" (dash)" if d else ""), a, b) for a, b, k, d in path]
    # Tiempo de pie en la lateral: de aterrizar a despegar (reaccion + lo que ande por ella).
    stand = LATERAL_REACT_S
    used_lateral = False
    for a, b, kind, dash in path:
        if b[1] in lateral_rows and b[0] in lateral_cols:
            used_lateral = True
        if a[1] in lateral_rows and b[1] == a[1] and a[0] in lateral_cols:
            stand += abs(b[0] - a[0]) * T / rules.run_speed
    out["via_lateral"] = used_lateral
    catalog = load_json(os.path.join(root, "data", "world1_objects.json"))
    cfg = catalog.get("blink_platform", {})
    warn = float(cfg.get("warn_frames", 9)) / float(cfg.get("anim_fps", 12.0))
    bell_data = load_json(os.path.join(root, "data", "enemies", "alarm_bell.json"))
    half = float(bell_data.get("damage_width_px", 48.0)) / 2.0 + rules.hitbox_w / 2.0
    bells = [(e, (int(e["x"]) + 0.5) * T) for e in level.get("enemies", [])
             if e.get("type") == "alarm_bell" and 3 in e.get("active_in_phase", [])]

    def under_bell(node):
        x = (node[0] + 0.5) * T
        return [e["id"] for e, cx in bells if abs(x - cx) < half - EPS]

    landing = path[-1][1]
    if under_bell(landing):
        _err(errors, "fase 3: se llega a la plataforma central bajo la campana %s" % under_bell(landing)[0],
             landing[1], landing[0])
    pulse, _ = _reach_cells(arena, CENTER_SPOT)
    safe = sorted({n for n, _ in pulse if n[1] == row and not under_bell(n)})
    if not safe:
        _err(errors, "fase 3: en la plataforma central no hay sitio fuera de la onda de las campanas desde el que el "
                     "pulso llegue al nucleo")
    out["safe_pulse_cells"] = len(safe)
    out["landing"] = landing
    out["stand_s"] = round(stand, 3)
    k = float(boss.get("validation_model", {}).get("window_k", 2.0))
    window = float(boss.get("phase3", {}).get("window_s", 0.0))
    travel = max(min(arena.travel_s(a, b) for b in center_cells) for a in sources if a in arena.reachable)
    laps_out = {}
    for lap in laps:
        p3 = boss["laps"][lap].get("phase3", {})
        cycle = min(float(v) for v in p3.get("tempo_steps_s", [2.0]))
        on = float(p3.get("blink_on_fraction", 0.5)) * cycle
        wait = cycle - on
        if used_lateral and on + EPS < warn + stand:
            _err(errors, "vuelta %s: la lateral encendida %.2f s con el compas de %.2f s no da para aterrizar y "
                         "despegar (%.2f s) antes de su aviso (%.2f s)" % (lap, on, cycle, stand, warn))
        if name == "sin dash":
            base = _window_need(arena, travel)
        else:
            # Soltando el Debug para el dash: recorrido a x1 y despues la carga.
            base = travel + rules.debug_hold_s + rules.debug_world_scale * (rules.pulse_pose_s + rules.laser_pose_s)
        need = k * (base + (wait if used_lateral else 0.0))
        if window + EPS < need:
            _err(errors, "vuelta %s: la ventana en la central dura %.2f s del mundo y hacen falta %.2f (k = %g x "
                         "(recorrido %.2f s + espera a la lateral %.2f s + Debug + poses))"
                 % (lap, window, need, k, travel, wait))
        laps_out[lap] = {"on_s": round(on, 3), "margin_s": round(on - warn - stand, 3), "wait_s": round(wait, 3),
                         "need_s": round(need, 3), "window_s": window}
    out["laps"] = laps_out
    report["center_climb"] = out


def mark_shots(rules, seconds):
    """Laseres que caben en `seconds` reales desde la marca: el primero tras su pose y cada uno de los siguientes
    tras la pose y el enfriamiento (cuenta conservadora)."""
    if seconds + EPS < rules.laser_pose_s:
        return 0
    return 1 + int(math.floor((seconds - rules.laser_pose_s) / (rules.laser_pose_s + rules.laser_cooldown_s) + EPS))


def check_mark(arena, boss, errors, report):
    """La marca (mark_duration_s, tiempo del mundo) en el caso peor (sin el Debug, el mundo a x1) da para los
    laseres de la peor ventana de la pelea torpe; informa de lo que dura en tiempo real con el Debug."""
    rules = arena.rules
    model = boss.get("validation_model", {})
    misses = int(model.get("misses_per_window", 1))
    out = {}
    for lap, entry in sorted(boss.get("laps", {}).items()):
        mark = float(entry.get("mark_duration_s", 0.0))
        lm = model.get("laps", {}).get(str(lap), {})
        worst = max((h for windows in lm.get("windows", []) for h in windows), default=0)
        cap = int(entry.get("pause_hits", 0))
        if cap > 0:
            # Autoplay: cada pausa se acaba tras pause_hits impactos de laser (el modelo torpe no puede pedir mas).
            if worst > cap:
                _err(errors, "vuelta %s: la pelea torpe pide %d golpe(s) en una ventana y cada pausa da %d (pause_hits)"
                     % (lap, worst, cap))
            worst = min(worst, cap)
        need = int(math.ceil(worst)) + misses
        shots = mark_shots(rules, mark)
        if shots < need:
            _err(errors, "vuelta %s: en la marca de %.2f s caben %d laser(es) y la peor ventana torpe pide %d "
                         "(%d golpe(s) + %d fallado(s))" % (lap, mark, shots, need, worst, misses))
        scale = max(rules.debug_world_scale, EPS)
        out[lap] = {"mark_s": mark, "real_with_debug_s": round(mark / scale, 3), "shots": shots,
                    "shots_with_debug": mark_shots(rules, mark / scale), "need": need}
        if cap > 0:
            out[lap]["pause_hits"] = cap
    report["mark"] = out


# --- Energia ---

def energy_rules(base_rules, upgrades):
    rules = base_rules.with_upgrades(upgrades) if upgrades else base_rules
    damage = upgrade_catalog.effective_value(rules.upgrade_catalog, rules.upgrade_levels,
                                             "isak_abilities.laser_damage", 1.0)
    return rules, max(int(round(damage)), 1)


def energy_lap(arena, boss, lap, rules, laser_damage, errors, scenario, root):
    model = boss.get("validation_model", {})
    lm = model.get("laps", {}).get(str(lap))
    entry = boss.get("laps", {}).get(str(lap), {})
    if lm is None:
        _err(errors, "validation_model.laps sin la vuelta %s" % lap)
        return None
    scale = float(arena.level.get("debug_drain_scale", 1.0))
    drain = rules.debug_drain * scale
    margin = float(model.get("min_margin", 20.0))
    emax = rules.energy_max
    misses = int(model.get("misses_per_window", 1))
    dashes = model.get("dashes_per_window", [1, 1, 0])
    extra = model.get("extra_debug_s", [0, 0, 0])
    early = model.get("early_debug_s", [0, 0, 0])
    kills = model.get("bubble_kills", [0, 0, 0])
    launches = int(entry.get("phase3", {}).get("launches_per_round", 3))
    hits = entry.get("hits_per_phase", [])
    bubble = load_json(os.path.join(root, "data", "enemies", "alert_bubble.json"))
    drop = float(bubble.get("drops", {}).get("debug_energy", 0.0))
    bubble_lasers = math.ceil(float(bubble.get("health", 2.0)) / laser_damage)
    refill = float(boss.get("phase_change_refill", {}).get("energy", 0.0))
    charge = max((float(p.get("amount", 50.0)) for _, _, p in arena.chargers), default=50.0)
    detour = float(model.get("detour_s_per_charge", 1.3))
    energy = emax
    phases = []
    for p, windows in enumerate(lm.get("windows", [])):
        if p < len(hits) and sum(windows) != hits[p]:
            _err(errors, "validation_model vuelta %s fase %d: las ventanas suman %d golpes y la fase tiene %d"
                 % (lap, p + 1, sum(windows), hits[p]))
        n_dash = launches if p == 2 else int(dashes[p] if p < len(dashes) else 0)
        peaks = []
        for h in windows:
            debug_s = float(lm["debug_s"][p]) + float(extra[p] if p < len(extra) else 0.0)
            if h == 0:
                debug_s += float(early[p] if p < len(early) else 0.0)
            lasers = math.ceil(h / laser_damage) + misses
            peaks.append(debug_s * drain + n_dash * rules.dash_cost + lasers * rules.laser_cost)
        peak = max(peaks) if peaks else 0.0
        kill = int(kills[p] if p < len(kills) else 0)
        spend = sum(peaks) + kill * bubble_lasers * rules.laser_cost
        income = kill * drop + (refill if p > 0 else 0.0)
        need = max(0.0, spend - energy - income)
        charges = int(math.ceil(need / charge - EPS)) if need > 0 else 0
        energy = min(emax, energy + income + charges * charge - spend)
        if peak > emax - margin + EPS:
            _err(errors, "%s, vuelta %s, fase %d: pico de la pelea torpe %.1f con %.0f de energia (margen %.1f < %.0f)"
                 % (scenario, lap, p + 1, peak, emax, emax - peak, margin))
        phases.append({"peak": round(peak, 2), "margin": round(emax - peak, 2), "spend": round(spend, 2),
                       "charges": charges, "detour_s": round(charges * detour, 2), "end_energy": round(energy, 2)})
    return {"energy_max": emax, "debug_drain_per_s": round(drain, 3), "laser_cost": rules.laser_cost,
            "laser_damage": laser_damage, "dash_cost": rules.dash_cost, "phases": phases,
            "min_margin": round(min((ph["margin"] for ph in phases), default=0.0), 2),
            "total_spend": round(sum(ph["spend"] for ph in phases), 2),
            "total_charges": sum(ph["charges"] for ph in phases),
            "total_detour_s": round(sum(ph["detour_s"] for ph in phases), 2)}


def check_energy(arena, boss, base_rules, upgrades, errors, report, root, lap_fn=None):
    lap_fn = lap_fn or energy_lap
    catalog = base_rules.upgrade_catalog
    out = {}
    for lap in sorted(boss.get("laps", {}), key=int):
        cap = ["%s:%d" % (t["id"], upgrade_catalog.access_cap(catalog, t["id"], int(lap)))
               for t in upgrade_catalog.tracks(catalog)]
        top = ["%s:%d" % (t["id"], max(int(lv["level"]) for lv in t.get("levels", [])))
               for t in upgrade_catalog.tracks(catalog)]
        scenarios = [("base", []), ("tope del acceso", cap), ("todo al maximo", top)]
        if upgrades:
            scenarios.append(("mejoras %s" % ",".join(upgrades), list(upgrades)))
        lap_out = {}
        for name, ups in scenarios:
            rules, damage = energy_rules(base_rules, ups)
            res = lap_fn(arena, boss, int(lap), rules, damage, errors, name, root)
            if res is not None:
                lap_out[name] = res
        out[lap] = lap_out
    report["energy"] = out


# --- Entrada ---

def validate_arena(level, root=ROOT, boss=None, upgrades=(), physics_path=None,
                   jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    """Valida una arena de jefe ya cargada (y con el esquema comprobado). `boss`: datos del jefe (por defecto
    data/bosses/<level.boss>.json; las pruebas pasan uno modificado)."""
    errors, warnings = [], []
    if boss is None:
        boss = load_json(os.path.join(root, "data", "bosses", "%s.json" % level["boss"]))
    if boss.get("id") == "autoplay":
        return validate_autoplay_arena(level, boss, root, upgrades, physics_path, jump_efficiency, limit)
    if boss.get("id") == "curator":
        return validate_curator_arena(level, boss, root, upgrades, physics_path, jump_efficiency, limit)
    if boss.get("id") == "seen":
        return validate_seen_arena(level, boss, root, upgrades, physics_path, jump_efficiency, limit)
    if boss.get("id") == "vendor":
        return validate_vendor_arena(level, boss, root, upgrades, physics_path, jump_efficiency, limit)
    if boss.get("id") == "master_node":
        return validate_master_node_arena(level, boss, root, upgrades, physics_path, jump_efficiency, limit)
    if boss.get("id") == "isak_optimized":
        return validate_final_arena(level, boss, root, upgrades, physics_path, jump_efficiency, limit)
    if boss.get("id") != "alert_major":
        return validate_basic_arena(level, boss, root, physics_path, jump_efficiency, limit)
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    # Escala del mundo con el Debug propia de la arena (debug_world_scale, §6.4); sin el campo, la global.
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    arena = Arena(level, boss, rules)
    report = {"boss": boss.get("id"), "reachable_cells": len(arena.reachable)}
    check_lanes(arena, boss, root, errors, report)
    check_chargers(arena, boss, errors, report)
    check_telegraphs(boss, root, errors, report, rules.debug_world_scale)
    check_windows(arena, boss, errors, report)
    check_phase3(arena, boss, root, errors, report)
    check_mark(arena, boss, errors, report)
    check_center_climb(arena, boss, root, errors, report)
    check_energy(arena, boss, rules, list(upgrades), errors, report, root)
    # Variantes de Kernel (2026-11-06): solo la arena 1-bossk (lap 2 y kernel_variants en el objeto alert_major).
    _alert_kernel_checks(level, boss, arena, rules, list(upgrades), errors, report, root)
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


def _alert_kernel_checks(level, boss, arena, rules, upgrades, errors, report, root):
    """Variantes de Kernel de Alerta Mayor (2026-11-06, docs/propuesta-kernel.md §8.1), solo con lap >= 2 y
    kernel_variants en el objeto alert_major del nivel (1-bossk): la arena de Caché no cambia.
      KA. Mira de Aviso: el bloqueo (lock_s) dura de 6 a 12 cuadros y la mira entera (track_s + lock_s) al menos 6;
          desde el bloqueo, un paso corriendo saca a Isak de un rayo vertical (cuerpo sin hurt_inset + grosor) y
          el dash es invulnerable mas que el rayo; la fase 1 la repite cada aim_every_s >= mira + rayo + enfriamiento.
      KB. Invocaciones: sitios en celdas libres de la arena con el cuerpo dentro, aviso de 6 a 12 cuadros, tope de
          vivos <= sitios y cada sitio al alcance del pulso desde alguna celda de pie.
      KC. Arena corrupta (fase 4): cada zona es una superficie de la arena (tiles '#' o '-'); cada turno deja en el
          suelo un tramo seguro de min_safe_tiles seguidos como poco, y desde cualquier celda de pie (suelo o
          plataforma corrupta) se llega a una celda segura en warn_s / safe_k; la cuenta atras da 3 numeros de
          >= 0,5 s y el parpadeo final dura de 6 a 12 cuadros y cabe en el aviso.
      KD. Ventanas mas cortas (fases 1-3, comprobacion 6 con los window_s de kernel_variants) y la de la fase 4
          (window_spot desde window_from de su validation_model); marca de kernel_variants (7b) y golpes por marca.
      KE. Energia torpe de cuatro fases (validation_model de kernel_variants, vuelta 2) con las tres barras."""
    obj = next((o for o in level.get("objects", []) if o.get("type") == "alert_major"), {})
    if int(level.get("lap", 1)) < 2 or not (obj.get("params") or {}).get("kernel_variants"):
        return
    kv = boss.get("kernel_variants", {})
    T = arena.T
    fps = anim_fps(boss)
    lo, hi = TELEGRAPH_FRAMES
    out = {}
    # KA.
    aim = kv.get("aim", {})
    ws = load_json(os.path.join(root, "data", "enemies", "warning_sign.json"))
    track = float(aim.get("track_s", ws.get("track_s", 0.8)))
    lock = float(aim.get("lock_s", ws.get("lock_s", 0.35)))
    beam_s = float(aim.get("beam_s", ws.get("beam_s", 0.18)))
    half_w = float(aim.get("beam_half_width_px", ws.get("beam_half_width_px", 6.0)))
    inset = aim.get("hurt_inset_px", ws.get("hurt_inset_px", [10.0, 16.0]))
    cool = float(aim.get("cooldown_s", ws.get("cooldown_s", 1.5)))
    if not lo <= lock * fps + EPS and lock * fps <= hi + EPS:
        _err(errors, "Kernel: el bloqueo de la mira dura %.1f cuadros (deben ser de %d a %d)" % (lock * fps, lo, hi))
    if (track + lock) * fps + EPS < lo:
        _err(errors, "Kernel: la mira entera dura %.1f cuadros (< %d)" % ((track + lock) * fps, lo))
    step_px = arena.rules.hitbox_w - 2.0 * float(inset[0]) + 2.0 * half_w + 8.0
    step_s = step_px / arena.rules.run_speed
    if step_s > lock + EPS:
        _err(errors, "Kernel: tras el bloqueo hacen falta %.2f s para salir del rayo y el bloqueo dura %.2f" % (step_s, lock))
    if arena.rules.dash_invulnerable_s + EPS < 0.1:
        _err(errors, "Kernel: el dash no cubre el disparo de la mira")
    every = float(kv.get("phase1", {}).get("aim_every_s", 0.0))
    if every + EPS < track + lock + beam_s + cool:
        _err(errors, "Kernel, fase 1: una mira cada %.2f s y cada una dura %.2f" % (every, track + lock + beam_s + cool))
    out["aim"] = {"lock_frames": round(lock * fps, 2), "aim_frames": round((track + lock) * fps, 2),
                  "step_out_s": round(step_s, 3), "every_s": every}
    # KB.
    sm = kv.get("phase2", {}).get("summon", {})
    spots = sm.get("spots", [])
    body = ws.get("body_size", [72.0, 64.0])
    cy = float(ws.get("center_y_px", 32.0))
    if not lo <= float(sm.get("warn_frames", 0)) <= hi:
        _err(errors, "Kernel, fase 2: aviso de la invocacion de %s cuadros (de %d a %d)" % (sm.get("warn_frames"), lo, hi))
    if int(sm.get("max_alive", 0)) > len(spots):
        _err(errors, "Kernel, fase 2: tope de %d Avisos y %d sitios" % (int(sm.get("max_alive", 0)), len(spots)))
    reach = []
    for sp in spots:
        fx, fy = float(sp[0]) * T, float(sp[1]) * T
        rect = (fx - float(body[0]) / 2.0, fy - cy - float(body[1]) / 2.0, float(body[0]), float(body[1]))
        cells = [(int(rect[0] // T), int(rect[1] // T)), (int((rect[0] + rect[2] - 1) // T), int((rect[1] + rect[3] - 1) // T))]
        if any(arena.solid(c, r) or arena.grid[r][c] == "-" for c, r in cells):
            _err(errors, "Kernel, fase 2: el Aviso invocado en %s choca con el terreno" % (sp,), cells[0][1], cells[0][0])
        n = 0
        for node in arena.reachable:
            for facing in (1.0, -1.0):
                px, py = arena.phone(node, facing)
                qx = min(max(px, rect[0]), rect[0] + rect[2])
                qy = min(max(py, rect[1]), rect[1] + rect[3])
                if math.hypot(px - qx, py - qy) <= arena.rules.pulse_radius - 8.0 + EPS:
                    n += 1
                    break
        if n == 0:
            _err(errors, "Kernel, fase 2: el Aviso invocado en %s no se alcanza con el pulso" % (sp,))
        reach.append(n)
    out["summon"] = {"spots": len(spots), "pulse_cells": reach, "max_alive": int(sm.get("max_alive", 0))}
    # KC.
    p4 = kv.get("phase4", {})
    model = kv.get("validation_model", {})
    zones = p4.get("zones", {})
    warn = float(p4.get("warn_s", 0.0))
    blink = float(p4.get("blink_frames", 0))
    if warn / 3.0 + EPS < 0.5:
        _err(errors, "Kernel, fase 4: la cuenta atras de %.2f s no da 3 numeros de 0,5 s" % warn)
    if not lo <= blink <= hi or blink / fps > warn + EPS:
        _err(errors, "Kernel, fase 4: parpadeo final de %s cuadros (de %d a %d y dentro del aviso)" % (blink, lo, hi))
    for zid, z in zones.items():
        c0, c1, row = int(z[0]), int(z[1]), int(z[2])
        if any(arena.grid[row][c] not in "#-" for c in range(c0, c1 + 1)):
            _err(errors, "Kernel, fase 4: la zona %s no es una superficie de la arena" % zid, row, c0)
    floor = sorted(n for n in arena.lane_cells("floor") if n in arena.reachable)
    floor_row = int(arena.lanes["floor"]["surface_row"])
    min_safe = int(model.get("min_safe_tiles", 4))
    k = float(model.get("safe_k", 2.0))
    stands = sorted(arena.reachable)
    turns_out = []
    for i, turn in enumerate(p4.get("turns", [])):
        bad = {}
        for zid in turn:
            if zid not in zones:
                _err(errors, "Kernel, fase 4: el turno %d usa la zona desconocida %s" % (i, zid))
                continue
            c0, c1, row = int(zones[zid][0]), int(zones[zid][1]), int(zones[zid][2])
            for c in range(c0, c1 + 1):
                bad.setdefault(row, set()).add(c)
        safe = [n for n in floor if n[0] not in bad.get(floor_row, set())]
        runs, run = [], []
        for n in safe:
            if run and n[0] != run[-1][0] + 1:
                runs.append(run)
                run = []
            run.append(n)
        if run:
            runs.append(run)
        longest = max((len(r) for r in runs), default=0)
        if longest < min_safe:
            _err(errors, "Kernel, fase 4: el turno %d deja %d tiles seguidos de suelo seguro (< %d)" % (i, longest, min_safe))
        targets = [n for r in runs if len(r) >= 2 for n in r]
        worst = 0.0
        for n in stands:
            on_bad = n[0] in bad.get(n[1] + 1, set())
            if not on_bad:
                continue
            t = min((arena.travel_s(n, b) for b in targets), default=INF_S)
            worst = max(worst, t)
        if worst * k > warn + EPS:
            _err(errors, "Kernel, fase 4: en el turno %d hacen falta %.2f s para salir de lo corrupto (k = %g) y el aviso "
                         "dura %.2f" % (i, worst * k, k, warn))
        turns_out.append({"turn": i, "zones": list(turn), "safe_run_tiles": longest, "worst_exit_s": round(worst, 3)})
    out["corrupt"] = {"warn_s": warn, "active_s": float(p4.get("active_s", 0.0)), "turns": turns_out}
    # KD.
    kboss = copy.deepcopy(boss)
    wins = kv.get("window_s", {})
    for ph in (1, 2, 3):
        if str(ph) in wins:
            kboss.setdefault("phase%d" % ph, {})["window_s"] = float(wins[str(ph)])
    lap2 = dict(boss.get("laps", {}).get("2", {}))
    lap2["hits_per_phase"] = kv.get("hits_per_phase", lap2.get("hits_per_phase"))
    lap2["mark_duration_s"] = float(kv.get("mark_duration_s", lap2.get("mark_duration_s", 3.0)))
    kboss["laps"] = {"2": lap2}
    vm = copy.deepcopy(boss.get("validation_model", {}))
    for key, value in model.items():
        if key in ("window_from",):
            vm.setdefault("window_from", {}).update(value)
        elif key in ("laps",):
            vm["laps"] = value
        elif key not in ("min_safe_tiles", "safe_k"):
            vm[key] = value
    kboss["validation_model"] = vm
    kreport = {}
    check_windows(arena, kboss, errors, kreport)
    spot = p4.get("window_spot", "floor_center")
    w4 = float(wins.get("4", 0.0))
    spec = vm.get("window_from", {}).get("4", {"lane": "floor", "cols": [0, arena.cols]})
    src = [n for n in arena.lane_cells(spec.get("lane", "floor")) if spec["cols"][0] <= n[0] <= spec["cols"][1]
           and n in arena.reachable]
    pulse, laser = _reach_cells(arena, spot)
    if not pulse or not laser:
        _err(errors, "Kernel, fase 4: el nucleo en %s no se alcanza con el pulso y el laser" % spot)
    else:
        travel = max(min(arena.travel_s(a, b) for b, _ in pulse) for a in src)
        need = float(vm.get("window_k", 2.0)) * _window_need(arena, travel)
        if w4 + EPS < need:
            _err(errors, "Kernel, fase 4: la ventana en %s dura %.2f s del mundo y hacen falta %.2f" % (spot, w4, need))
        kreport["windows"].append({"phase": 4, "spot": spot, "window_s": w4, "need_s": round(need, 3),
                                   "travel_s": round(travel, 3), "pulse_cells": len(pulse), "laser_cells": len(laser)})
    check_mark(arena, kboss, errors, kreport)
    mark_hits = int(kv.get("mark_hits", 0))
    worst_win = max((h for w in vm.get("laps", {}).get("2", {}).get("windows", []) for h in w), default=0)
    if mark_hits > 0 and worst_win > mark_hits:
        _err(errors, "Kernel: la pelea torpe pide %d golpes en una ventana y cada marca da %d" % (worst_win, mark_hits))
    kreport["mark_hits"] = mark_hits
    # KE.
    check_energy(arena, kboss, rules, upgrades, errors, kreport, root)
    out.update(kreport)
    report["kernel"] = out


# Pantalla de referencia (resolucion base del juego).
SCREEN_PX = (1280, 720)


def validate_basic_arena(level, boss, root=ROOT, physics_path=None,
                         jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    """Comprobaciones basicas de la arena de un jefe sin modelo propio (las de Autoplay hasta su validador
    completo, paso 17 de docs/propuesta-mundo-2.md: validate_autoplay_arena las incluye): cabe entera en
    pantalla, desde P se alcanza el carril del suelo, cada celda del suelo tiene un cargador a
    arena.charger_max_tiles (3,5) o menos y todos los avisos de sus clips duran de 6 a 12 cuadros. Deja un aviso
    de que falta el validador completo."""
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    arena = Arena(level, boss, rules)
    report = {"boss": boss.get("id"), "reachable_cells": len(arena.reachable)}
    _basic_checks(arena, boss, root, errors, report)
    warnings.append({"message": "validador completo de %s (cabezal, ventanas, cuenta y energia torpe por acceso) "
                                "pendiente" % boss.get("id"),
                     "row": None, "col": None, "object": None})
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


def _basic_checks(arena, boss, root, errors, report):
    """Pantalla, carril del suelo, cargadores a arena.charger_max_tiles y avisos de los clips (6-12 cuadros)."""
    _basic_geometry(arena, boss, errors, report)
    banner = load_json(os.path.join(root, "data", "enemies", "spam_banner.json"))
    clips = boss.get("clips", {})
    tele = [("ola y barrido", int(banner.get("anticipation_frames", 9))),
            ("rayos", int(clips.get("rays", {}).get("anticipation_frames", 9))),
            ("cuenta atras", int(clips.get("shots", {}).get("warn_frames", 9)))]
    for name, frames in tele:
        if not 6 <= frames <= 12:
            _err(errors, "aviso de %s de %d cuadros (regla: de 6 a 12)" % (name, frames))
    report["telegraphs"] = [(n, "%d cuadros" % f) for n, f in tele]


def _basic_geometry(arena, boss, errors, report):
    """Pantalla, carril del suelo y cargadores a arena.charger_max_tiles (comun a Autoplay y la Curadora)."""
    w, h = arena.cols * arena.T, arena.rows * arena.T
    if w > SCREEN_PX[0] or h > SCREEN_PX[1]:
        _err(errors, "la arena mide %d x %d px y no cabe entera en %d x %d" % (w, h, SCREEN_PX[0], SCREEN_PX[1]))
    floor = arena.lane_cells("floor") if "floor" in arena.lanes else []
    if not floor or not any(c in arena.reachable for c in floor):
        _err(errors, "desde P no se alcanza el carril del suelo")
    max1 = float(boss.get("arena", {}).get("charger_max_tiles", 3.5))
    xs = [c for c, r, _ in arena.chargers]
    worst = worst2 = 0.0
    if not xs:
        _err(errors, "la arena no tiene cargadores")
    for c, r in floor:
        if not xs:
            break
        ds = sorted(abs(c - x) for x in xs)
        d = ds[0]
        worst = max(worst, d)
        if len(ds) > 1:
            worst2 = max(worst2, ds[1])
        if d > max1 + EPS:
            _err(errors, "celda del suelo sin cargador a %g tiles o menos (el mas cercano a %d)" % (max1, d), r, c)
    for c, r, _ in arena.chargers:
        if (c, r) not in arena.reachable:
            _err(errors, "cargador no alcanzable desde P", r, c)
    report["charger_worst_tiles"] = worst
    report["charger_second_worst_tiles"] = worst2


# --- Autoplay (Mundo 2; paso 17 de docs/propuesta-mundo-2.md, §7.2) ---
#
# Valores de juego: data/bosses/autoplay.json (arena, clips, fases, laps y validation_model), data/levels/2-boss.json
# (geometria, cargadores, debug_drain_scale y debug_world_scale) y los de Rules (fisica, salto, golpe al suelo,
# laser, Debug, dash y mejoras): nada se copia aqui. Reglas:
#   A. Las basicas (_basic_checks): pantalla, carril del suelo, cargadores a <= 3,5 tiles y avisos de 6-12 cuadros.
#   B. Carriles (suelo y barra): la ola del suelo no alcanza a Isak de pie en la barra ni el barrido alto al del
#      suelo (refugio); un clip a la vez (el codigo los encadena). Olas, barridos y proyectiles se atraviesan con el
#      dash a x1 y a la velocidad de cada fase (lo que tardan en pasar por Isak <= invulnerabilidad del dash); un
#      rayo se esquiva dentro de su aviso; cada tanda de rayos deja columnas libres.
#   C. Avisos por fase: los de los clips en cuadros del MUNDO tambien a la speed_scale de la fase 3 (x2): el codigo
#      no los acelera; con el Debug duran 1 / debug_world_scale mas en tiempo real.
#   D. Cinta de tarjetas (unica subida a la barra): con el salto del validador hay una altura de tarjeta desde la
#      que se sube del suelo (altura <= salto) y se llega a la barra (subida restante <= salto); el modelo de
#      movimiento con las tarjetas a esa altura alcanza la barra desde P; espera maxima a una tarjeta util
#      (tiempo del mundo) en cada fase.
#   E. Cabezal: cada slot y todo el recorrido de la ventana caen en la barra alcanzable, y los pies de Isak en la
#      barra quedan dentro de la caja del golpe (playhead_box_px); con el cabezal en marcha (Kernel y Raíz), lo
#      que avanza durante la caida del golpe (con el Debug, que lo exige) cabe en la caja (se puede adelantar).
#   F. Laser a la pantalla extendida (arena.damage_rects): desde cada slot de la barra y desde alguna celda del
#      suelo (el haz a la altura del celular, dentro del rectangulo o hacia el, a laser_range sin terreno).
#   G. Ventanas con k = window_k desde la peor celda de la barra (Isak en la barra, la solucion de §5.4) hasta el
#      slot de la fase (fase 1: window_slot; 2-3: el peor de seek_slots), por acceso: ventana (s del mundo; fase 2 =
#      la cuenta laps.<n>.countdown_s) >= k x (recorrido + carga del Debug + golpe hasta aterrizar), con la mejor
#      estrategia de _window_need. El primer laser va DENTRO de la pausa, que congela la ventana: lo cubre H.
#   G2. Subida desde el suelo (climb_k, accesos de climb_required_laps): desde la peor celda del suelo, correr a la
#      cinta mas conveniente + espera a la tarjeta + salto a la barra + recorrido por la barra + Debug + golpe cabe
#      en la ventana. En los demas accesos solo se informa (hay que esperar la ventana en la barra).
#   H. Pausa (mark_duration_s, sin el Debug: el caso peor) >= laseres de la peor ventana torpe (check_mark).
#   I. Energia torpe por acceso (base, tope del acceso y todo al maximo): pico por ventana <= maximo - min_margin.

def _rects_px(cells_rects, T):
    return [(float(c) * T, float(r) * T, float(w) * T, float(h) * T) for c, r, w, h in cells_rects]


def autoplay_conveyor(boss, rules, T):
    """Alturas utiles de la cinta y espera maxima (s del mundo a x1) a una tarjeta util."""
    arena = boss.get("arena", {})
    conv = arena.get("conveyor", {})
    bottom, top = float(conv.get("bottom_row", 10)), float(conv.get("top_row", 3))
    length = (bottom - top) * T
    cards = max(int(conv.get("cards", 2)), 1)
    speed = float(conv.get("speed_tiles_s", 0.5)) * T
    bar_rise = (bottom - float(arena.get("bar", {}).get("surface_row", 6))) * T
    jump = rules.jump_height
    lo, hi = bar_rise - jump, jump
    spacing = length / cards
    worst = 0.0
    if lo <= hi + EPS and speed > 0:
        steps = 400
        for i in range(steps):
            phase = spacing * i / steps
            best = None
            for k in range(cards):
                h = (phase + k * spacing) % length
                if lo - EPS <= h <= hi + EPS:
                    t = 0.0
                elif h < lo:
                    t = (lo - h) / speed
                else:
                    t = (length - h + lo) / speed
                best = t if best is None else min(best, t)
            worst = max(worst, best)
    mid = (max(lo, 0.0) + min(hi, length)) / 2.0
    snap_row = int(round(bottom - mid / T))
    return {"lo_px": lo, "hi_px": hi, "bar_rise_px": bar_rise, "length_px": length, "cards": cards,
            "spacing_px": spacing, "speed_px_s": speed, "worst_wait_s": worst, "snapshot_row": snap_row,
            "columns": [list(map(int, c)) for c in conv.get("columns", [])]}


def conveyor_level(level, conveyor):
    """Copia del nivel con las tarjetas de la cinta quietas en snapshot_row (plataformas de una via '-')."""
    g = copy.deepcopy(level)
    grid = [list(row) for row in g["grid"]]
    r = conveyor["snapshot_row"]
    for a, b in conveyor["columns"]:
        for c in range(a, b + 1):
            if grid[r][c] == ".":
                grid[r][c] = "-"
    g["grid"] = ["".join(row) for row in grid]
    return g


def _laser_hits(arena, node, facing, rects):
    """El laser de Isak de pie en `node` mirando a `facing` da en alguno de `rects` (px: x, y, w, h)."""
    px, py = arena.phone(node, facing)
    for x, y, w, h in rects:
        if x <= px <= x + w and y <= py <= y + h:
            return True
        if not y <= py <= y + h:
            continue
        edge = x if facing > 0 else x + w
        dx = edge - px
        if dx * facing < 0 or abs(dx) > arena.rules.laser_range + EPS:
            continue
        c0, c1 = sorted((int(px // arena.T), int(edge // arena.T)))
        if not any(arena.solid(c, node[1]) for c in range(c0, c1 + 1)):
            return True
    return False


def _clip_checks(arena, boss, root, errors, report):
    """B y C: carriles, dash a traves de cada clip y avisos por fase."""
    rules, T = arena.rules, arena.T
    banner = load_json(os.path.join(root, "data", "enemies", "spam_banner.json"))
    bell = load_json(os.path.join(root, "data", "enemies", "alarm_bell.json"))
    clips = boss.get("clips", {})
    lanes = boss.get("arena", {}).get("lanes", {})
    feet = {k: float(v["surface_row"]) * T for k, v in lanes.items()}
    dmg_w, dmg_h = (float(v) for v in banner["damage_size"])
    dmg_bottom = float(banner["damage_bottom_px"])
    for lane in ("floor", "bar"):
        if lane not in feet:
            _err(errors, "falta el carril '%s' en arena.lanes" % lane)
            return
    for lane, other in (("floor", "bar"), ("bar", "floor")):
        top, bottom = feet[lane] - dmg_bottom - dmg_h, feet[lane] - dmg_bottom
        if top < feet[other] and bottom > feet[other] - rules.hitbox_h:
            _err(errors, "el %s del carril '%s' alcanza a Isak de pie en '%s' (no hay refugio)"
                 % ("barrido" if lane == "bar" else "ola", lane, other))
    fps = anim_fps(boss)
    rays = clips.get("rays", {})
    shots = clips.get("shots", {})
    floor_cols = int(lanes["floor"]["to_col"]) - int(lanes["floor"]["from_col"]) + 1
    if int(rays.get("count", 3)) >= floor_cols:
        _err(errors, "rayos: %d por tanda y %d columnas en el suelo (sin hueco seguro)" % (rays.get("count", 3), floor_cols))
    volleys = {str(lap): e["ray_volleys"] for lap, e in boss.get("laps", {}).items() if e.get("ray_volleys")}
    if volleys:
        # Raiz, fase 3 (§5.8): rayos en dos tandas; cada tanda vuelve a empezar en la columna de Isak y respeta el
        # hueco seguro de arriba; entre tandas, un respiro (las campanas ya libres).
        gap = float(rays.get("volley_gap_s", 0.5))
        if gap < 0.0 or any(int(v) < 1 for vols in volleys.values() for v in vols):
            _err(errors, "rayos: ray_volleys >= 1 y volley_gap_s >= 0 (%s, %g)" % (volleys, gap))
        report["ray_volleys"] = {"gap_s": gap, "laps": volleys}
    ray_half = float(bell.get("damage_width_px", 48.0)) / 2.0
    escape = (ray_half + rules.hitbox_w / 2.0) / rules.run_speed
    out = []
    for p in (1, 2, 3):
        phase = boss.get("phase%d" % p, {})
        scale = float(phase.get("speed_scale", 1.0))
        names = phase.get("clips", [])
        tele = {"wave": int(banner.get("anticipation_frames", 9)), "sweep_high": int(banner.get("anticipation_frames", 9)),
                "rays": int(rays.get("anticipation_frames", 9)), "countdown_shots": int(shots.get("warn_frames", 9))}
        row = {"phase": p, "speed_scale": scale, "clips": []}
        for name in names:
            if name not in tele:
                _err(errors, "fase %d: clip desconocido '%s'" % (p, name))
                continue
            frames = tele[name]
            if not TELEGRAPH_FRAMES[0] <= frames <= TELEGRAPH_FRAMES[1]:
                _err(errors, "fase %d (x%g): aviso de '%s' de %d cuadros del mundo (regla: de 6 a 12)" % (p, scale, name, frames))
            warn_s = frames / fps
            if name in ("wave", "sweep_high"):
                speed = float(clips.get(name, {}).get("speed_px_s", banner["sweep_speed_px_s"])) * scale
                pass_s = (dmg_w + rules.hitbox_w) / max(speed, 1.0)
                if pass_s > rules.dash_invulnerable_s + EPS:
                    _err(errors, "fase %d: '%s' a %g px/s tarda %.2f s en pasar por Isak y el dash es invulnerable %.2f s"
                         % (p, name, speed, pass_s, rules.dash_invulnerable_s))
                answer = "dash %.2f s" % pass_s
            elif name == "countdown_shots":
                speed = float(shots.get("speed_px_s", 480.0)) * scale
                pass_s = (float(shots.get("size_px", [64, 32])[0]) + rules.hitbox_w) / max(speed, 1.0)
                if pass_s > rules.dash_invulnerable_s + EPS:
                    _err(errors, "fase %d: un proyectil de la cuenta tarda %.2f s en pasar por Isak (dash %.2f s)"
                         % (p, pass_s, rules.dash_invulnerable_s))
                answer = "dash %.2f s" % pass_s
            else:
                if escape > warn_s + EPS:
                    _err(errors, "fase %d: salir de la columna de un rayo cuesta %.2f s y el aviso dura %.2f s" % (p, escape, warn_s))
                answer = "salir de la columna %.2f s" % escape
            row["clips"].append((name, frames, answer))
        out.append(row)
    report["clips"] = out
    report["debug_world_scale"] = round(rules.debug_world_scale, 3)
    if not 0.0 < rules.debug_world_scale <= 1.0 + EPS:
        _err(errors, "con el Debug el mundo va a x%g: los avisos durarian menos que sin el Debug" % rules.debug_world_scale)


def _phase_window(boss, lap_entry, p):
    if p == 2:
        return float(lap_entry.get("countdown_s", 5.0))
    return float(boss.get("phase%d" % p, {}).get("window_s", 5.0))


def _phase_slots(boss, p):
    phase = boss.get("phase%d" % p, {})
    if phase.get("seek"):
        return list(phase.get("seek_slots", []))
    return [phase.get("window_slot", "center")]


def _bar_travel(rules, T, a_x, b_x, head_v_tiles):
    """Recorrido (s reales) de x=a a x=b por la barra con el cabezal en marcha a head_v_tiles (tiles/s del
    mundo; con el Debug activo va a la escala del mundo): en el caso peor se aleja de Isak."""
    v = head_v_tiles * T * rules.debug_world_scale
    return abs(a_x - b_x) * T / max(rules.run_speed - v, 1.0)


def validate_autoplay_arena(level, boss, root=ROOT, upgrades=(), physics_path=None,
                            jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    plain = Arena(level, boss, rules)
    T = plain.T
    report = {"boss": boss.get("id"), "reachable_cells": len(plain.reachable)}
    _basic_checks(plain, boss, root, errors, report)
    _clip_checks(plain, boss, root, errors, report)
    model = boss.get("validation_model", {})
    ab = boss.get("arena", {})
    # D. Cinta.
    conv = autoplay_conveyor(boss, rules, T)
    report["conveyor"] = {k: (round(v, 3) if isinstance(v, float) else v) for k, v in conv.items()}
    if conv["lo_px"] > conv["hi_px"] + EPS:
        _err(errors, "cinta: no hay altura de tarjeta desde la que subir del suelo (<= %.0f px) y llegar a la barra "
                     "(%.0f px por encima del suelo)" % (conv["hi_px"], conv["bar_rise_px"]))
        return {"ok": False, "errors": errors, "warnings": warnings, "path": [], "boss": report}
    arena = Arena(conveyor_level(level, conv), boss, rules)
    bar = ab.get("bar", {})
    bar_row = int(bar.get("surface_row", 6)) - 1
    bar_cells = [(c, bar_row) for c in range(int(bar.get("from_col", 5)), int(bar.get("to_col", 14)) + 1)]
    bar_reach = [n for n in bar_cells if n in arena.reachable]
    report["bar_cells"] = [len(bar_reach), len(bar_cells)]
    if not bar_reach:
        _err(errors, "la barra no se alcanza desde P subiendo por la cinta (tarjetas en la fila %d)" % conv["snapshot_row"])
    # E. Cabezal.
    slots = {k: float(v) for k, v in ab.get("slots", {}).items()}
    surface = float(bar.get("surface_row", 6)) * T
    box = [float(v) for v in ab.get("playhead_box_px", [-32, -44, 64, 76])]
    lift = float(ab.get("playhead_lift_px", 20.0))
    if not (box[1] - EPS <= lift <= box[1] + box[3] + EPS and box[0] <= 0.0 <= box[0] + box[2]):
        _err(errors, "cabezal: los pies de Isak en la barra (a %g px bajo su centro) quedan fuera de su caja %s"
             % (lift, box))
    used = sorted({s for p in (1, 2, 3) for s in _phase_slots(boss, p)})
    for name in used:
        if name not in slots:
            _err(errors, "cabezal: slot '%s' no esta en arena.slots" % name)
            continue
        if (int(slots[name]), bar_row) not in bar_reach:
            _err(errors, "cabezal: el slot '%s' (x %.1f) no cae en una celda alcanzable de la barra" % (name, slots[name]))
    lo_x, hi_x = float(ab.get("playhead_from_x", 5.5)), float(ab.get("playhead_to_x", 14.5))
    for x in (lo_x, hi_x):
        if (int(x), bar_row) not in bar_reach:
            _err(errors, "cabezal: su recorrido llega a x %.1f, fuera de la barra alcanzable" % x)
    head = {}
    for lap, entry in sorted(boss.get("laps", {}).items()):
        v = float(entry.get("playhead_window_speed_tiles_s", 0.0))
        worst_scale = max(float(boss.get("phase%d" % p, {}).get("speed_scale", 1.0)) for p in (1, 2, 3))
        drift = v * worst_scale * T * rules.debug_world_scale * rules.pound_land_s
        if drift > box[2] + EPS:
            _err(errors, "vuelta %s: el cabezal en marcha avanza %.0f px durante el golpe (con el Debug) y su caja "
                         "mide %.0f" % (lap, drift, box[2]))
        head[lap] = round(drift, 1)
    report["playhead_drift_px"] = head
    # F. Laser.
    rects = _rects_px(ab.get("damage_rects", []), T)
    slot_laser = {}
    for name in used:
        if name not in slots:
            continue
        node = (int(slots[name]), bar_row)
        ok = any(_laser_hits(arena, node, f, rects) for f in (1.0, -1.0))
        slot_laser[name] = ok
        if not ok:
            _err(errors, "laser: desde el slot '%s' de la barra no se alcanza la pantalla" % name)
    floor_cells = [n for n in plain.lane_cells("floor") if n in plain.reachable]
    floor_laser = [n for n in floor_cells if any(_laser_hits(plain, n, f, rects) for f in (1.0, -1.0))]
    if not floor_laser:
        _err(errors, "laser: desde el suelo no se alcanza la pantalla ni su pie")
    bar_laser = [n for n in bar_reach if any(_laser_hits(arena, n, f, rects) for f in (1.0, -1.0))]
    report["laser"] = {"slots": slot_laser, "bar_cells": len(bar_laser), "floor_cells": len(floor_laser),
                       "floor_total": len(floor_cells)}
    # G y G2. Ventanas.
    k = float(model.get("window_k", 2.0))
    climb_k = float(model.get("climb_k", 1.0))
    climb_laps = {str(v) for v in model.get("climb_required_laps", [1])}
    report["aw_windows"] = _autoplay_window_rows(boss, (1, 2, 3), rules, T, conv, bar, slots, bar_reach, floor_cells,
                                                 k, climb_k, climb_laps, errors)
    # H. Pausa.
    check_mark(arena, boss, errors, report)
    # I. Energia.
    check_energy(arena, boss, rules, list(upgrades), errors, report, root, lap_fn=energy_lap_autoplay)
    # K. Variantes de Kernel (2026-11-10): solo la arena 2-bossk (lap 2 y kernel_variants en el objeto autoplay).
    _autoplay_kernel_checks(level, boss, arena, rules, list(upgrades), errors, report, root, conv, bar, slots,
                            bar_reach, floor_cells)
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


def _autoplay_window_rows(boss, phases, rules, T, conv, bar, slots, bar_reach, floor_cells, k, climb_k, climb_laps,
                          errors, prefix=""):
    """G y G2: ventanas de Autoplay por vuelta y fase (la de la fase 2 es la cuenta) desde la peor celda de la barra
    (k x (recorrido con el cabezal en marcha + Debug + golpe)) y, en climb_laps, desde el suelo por la cinta."""
    columns = conv["columns"]
    windows = []
    for lap, entry in sorted(boss.get("laps", {}).items()):
        v = float(entry.get("playhead_window_speed_tiles_s", 0.0))
        for p in phases:
            scale = float(boss.get("phase%d" % p, {}).get("speed_scale", 1.0))
            window = _phase_window(boss, entry, p)
            worst_bar = worst_floor = 0.0
            for name in _phase_slots(boss, p):
                if name not in slots:
                    continue
                sx = slots[name]
                for n in bar_reach:
                    worst_bar = max(worst_bar, _bar_travel(rules, T, n[0] + 0.5, sx, v * scale))
                for n in floor_cells:
                    best = None
                    for a, b in columns:
                        side = b if b < sx else a  # borde de la cinta hacia la barra
                        edge = int(bar.get("from_col", 5)) + 0.5 if b < sx else int(bar.get("to_col", 14)) + 0.5
                        run = (abs(n[0] - side) * T) / rules.run_speed
                        t = run + CLIMB_S + _bar_travel(rules, T, edge, sx, v * scale)
                        best = t if best is None else min(best, t)
                    worst_floor = max(worst_floor, best or 0.0)
            need = k * _window_need_pound(rules, worst_bar)
            wait = conv["worst_wait_s"] / max(scale, EPS)
            climb = climb_k * (_window_need_pound(rules, worst_floor) + wait)
            if window + EPS < need:
                _err(errors, "%svuelta %s, fase %d: la ventana dura %.2f s del mundo y desde la barra hacen falta %.2f "
                             "(k = %g x (recorrido %.2f s + Debug + golpe))" % (prefix, lap, p, window, need, k, worst_bar))
            required = lap in climb_laps
            if required and window + EPS < climb:
                _err(errors, "%svuelta %s, fase %d: desde el suelo (cinta: espera %.2f s) hacen falta %.2f s del mundo y la "
                             "ventana dura %.2f" % (prefix, lap, p, wait, climb, window))
            windows.append({"lap": lap, "phase": p, "window_s": window, "need_bar_s": round(need, 3),
                            "travel_bar_s": round(worst_bar, 3), "need_floor_s": round(climb, 3),
                            "card_wait_s": round(wait, 3), "floor_required": required})
    return windows


AUTOPLAY_CLIPS = ("wave", "rays", "sweep_high", "countdown_shots", "expire", "rec", "upload")


def _autoplay_kernel_checks(level, boss, arena, rules, upgrades, errors, report, root, conv, bar, slots, bar_reach,
                            floor_cells):
    """Variantes de Kernel de Autoplay «El feed manda» (Kernel M2 jefe, rehechas el 2026-11-12,
    docs/propuesta-kernel.md §8.1), solo con lap >= 2 y kernel_variants en el objeto autoplay del nivel (2-bossk):
    la arena de Caché no cambia. Los clips de cada fase (phases.<n>.clips, phase4.clips y punish_clips) son
    conocidos (AUTOPLAY_CLIPS).
      KS. Historias: la barra se parte en Historias de segment_tiles; aviso >= parpadeo (de 6 a 12 cuadros);
          cada clip expire deja al menos dos vivas; el directo de la fase 4 (live) deja como mucho un hueco a la
          vez (off_s <= step_s); desde la peor celda de pie de la barra, con su Historia y las count-1 vecinas mas
          cercanas caducando, se corre al centro de la Historia viva mas cercana en warn_s / safe_k.
      KR. REC: record_s > 0, el «▶» de play_delay_s dura de 6 a 12 cuadros, loops_per_phase enteros >= 1 y un
          paso corriendo saca a Isak de donde nace la Repeticion antes de que nazca.
      KU. Subida: aviso de 6 cuadros a 2 s; el dash cubre una publicacion; parejas de pair_tiles en el suelo con
          al menos una entera en la barra y otras fuera a cada lado; desde la peor celda de la barra al hueco de la
          barra mas lejano y desde la peor celda del suelo al hueco mas cercano en la peor configuracion (hueco de
          la barra + hueco del suelo en la mitad contraria) se llega (x gap_k) antes de que las publicaciones
          lleguen a esa altura.
      KD. Ventanas de las cuatro fases (G y G2 con phases.<n> y phase4.window_s, «Siguiente en 3-2-1», desde la barra
          con el cabezal en marcha) y pausa de kernel_variants (H).
      KE. Energia torpe de cuatro fases (validation_model de kernel_variants, vuelta 2) con las tres barras."""
    import itertools
    obj = next((o for o in level.get("objects", []) if o.get("type") == "autoplay"), {})
    if int(level.get("lap", 1)) < 2 or not (obj.get("params") or {}).get("kernel_variants"):
        return
    kv = boss.get("kernel_variants", {})
    T = arena.T
    fps = anim_fps(boss)
    lo, hi = TELEGRAPH_FRAMES
    out = {}
    pre = "Kernel: "
    model = kv.get("validation_model", {})
    p4 = kv.get("phase4", {})
    run = rules.run_speed
    # Clips.
    clip_lists = {str(n): list(v.get("clips", boss.get("phase%s" % n, {}).get("clips", [])))
                  for n, v in kv.get("phases", {}).items()}
    clip_lists["4"] = list(p4.get("clips", [])) + list(p4.get("punish_clips", []))
    for n, names in sorted(clip_lists.items()):
        for name in names:
            if name not in AUTOPLAY_CLIPS:
                _err(errors, pre + "fase %s: clip desconocido '%s'" % (n, name))
    # KS.
    st = kv.get("stories", {})
    b0, b1 = int(bar.get("from_col", 5)), int(bar.get("to_col", 14))
    seg = int(st.get("segment_tiles", 0))
    width = b1 - b0 + 1
    stories = []
    if seg < 1 or width % seg:
        _err(errors, pre + "Historias de %d tiles en una barra de %d (deben partirla entera)" % (seg, width))
    else:
        stories = [(b0 + i * seg, b0 + (i + 1) * seg - 1) for i in range(width // seg)]
    st_warn, st_off = float(st.get("warn_s", 0.0)), float(st.get("off_s", 0.0))
    st_blink = float(st.get("blink_frames", 0))
    if not lo <= st_blink <= hi:
        _err(errors, pre + "Historias: parpadeo de %s cuadros (de %d a %d)" % (st.get("blink_frames"), lo, hi))
    if st_warn + EPS < st_blink / fps:
        _err(errors, pre + "Historias: el aviso de %.2f s no cabe el parpadeo de %.2f s" % (st_warn, st_blink / fps))
    live = p4.get("live", {})
    lv_step, lv_warn = float(live.get("step_s", 0.0)), float(live.get("warn_s", 0.0))
    lv_off, lv_blink = float(live.get("off_s", 0.0)), float(live.get("blink_frames", 0))
    if lv_off > lv_step + EPS:
        _err(errors, pre + "fase 4: en directo cada Historia se va %.2f s y caduca otra cada %.2f s (debe haber como "
                           "mucho un hueco a la vez)" % (lv_off, lv_step))
    if not lo <= lv_blink <= hi or lv_warn + EPS < lv_blink / fps:
        _err(errors, pre + "fase 4: en directo el parpadeo es de %s cuadros (de %d a %d y dentro del aviso de %.2f s)"
             % (live.get("blink_frames"), lo, hi, lv_warn))
    safe_k = float(model.get("safe_k", 1.5))
    counts = list(st.get("count_per_phase", []))
    worst_exit = {}
    centers = [(a + b + 1) * 0.5 for a, b in stories]

    def story_of(col):
        return next((i for i, (a, b) in enumerate(stories) if a <= col <= b), None)

    for p in (1, 2, 3, 4):
        if p - 1 >= len(counts):
            _err(errors, pre + "Historias: falta count_per_phase de la fase %d" % p)
            continue
        cnt = int(counts[p - 1])
        if cnt > len(stories) - 2:
            _err(errors, pre + "fase %d: caducan %d Historias de %d (siempre deben quedar al menos dos vivas)"
                 % (p, cnt, len(stories)))
            continue
        if cnt < 1 or not stories:
            continue
        worst = 0.0
        for n in bar_reach:
            own = story_of(n[0])
            if own is None:
                continue
            x = n[0] + 0.5
            others = [i for i in range(len(stories)) if i != own]
            for pick in itertools.combinations(others, cnt - 1):
                rest = [i for i in others if i not in pick]
                if pick and rest and max(abs(centers[i] - centers[own]) for i in pick) > \
                        min(abs(centers[i] - centers[own]) for i in rest) + EPS:
                    continue  # no son las vecinas mas cercanas
                alive = [i for i in rest]
                t = min(abs(centers[i] - x) * T / run for i in alive)
                worst = max(worst, t)
        worst_exit[p] = round(worst, 3)
        warns = [("aviso", st_warn)] + ([("aviso en directo", lv_warn)] if p == 4 else [])
        for label, w in warns:
            if worst * safe_k > w + EPS:
                _err(errors, pre + "fase %d: con %d Historias caducando hacen falta %.2f s para salir (safe_k = %g) y "
                                   "el %s dura %.2f" % (p, cnt, worst * safe_k, safe_k, label, w))
    out["stories"] = {"segments": len(stories), "warn_s": st_warn, "off_s": st_off, "worst_exit_s": worst_exit}
    # KR.
    rec = kv.get("rec", {})
    rec_s, delay = float(rec.get("record_s", 0.0)), float(rec.get("play_delay_s", 0.0))
    if rec_s <= 0.0:
        _err(errors, pre + "REC: record_s debe ser > 0")
    if not (lo <= delay * fps + EPS and delay * fps <= hi + EPS):
        _err(errors, pre + "REC: el «▶» dura %.1f cuadros (deben ser de %d a %d)" % (delay * fps, lo, hi))
    loops = rec.get("loops_per_phase", [])
    if len(loops) < 4 or any(not isinstance(v, int) or isinstance(v, bool) or v < 1 for v in loops):
        _err(errors, pre + "REC: loops_per_phase debe dar 4 enteros >= 1 (%s)" % (loops,))
    ghost = [float(v) for v in rec.get("ghost_size_px", [0.0, 0.0])]
    dodge = (ghost[0] * 0.5 + rules.hitbox_w * 0.5 + 8.0) / run
    if dodge > delay + EPS:
        _err(errors, pre + "REC: para apartarse de la Repeticion hacen falta %.2f s y el «▶» dura %.2f" % (dodge, delay))
    out["rec"] = {"play_delay_frames": round(delay * fps, 2), "dodge_s": round(dodge, 3), "record_s": rec_s,
                  "loops_per_phase": list(loops)}
    # KU.
    up = kv.get("upload", {})
    up_warn = float(up.get("warn_s", 0.0))
    post = [float(v) for v in up.get("post_size_px", [0.0, 0.0])]
    fall = float(up.get("fall_speed_px_s", 0.0))
    spawn_y = float(up.get("spawn_row", 1)) * T
    pair_n = int(up.get("pair_tiles", 0))
    if up_warn * fps + EPS < lo or up_warn > 2.0 + EPS:
        _err(errors, pre + "Subida: aviso de %.2f s (%.1f cuadros; de %d cuadros a 2 s)" % (up_warn, up_warn * fps, lo))
    if fall <= 0.0:
        _err(errors, pre + "Subida: fall_speed_px_s debe ser > 0")
        fall = 1.0
    if rules.dash_invulnerable_s + EPS < (post[1] + 8.0) / fall:
        _err(errors, pre + "Subida: el dash (%.2f s) no cubre una publicacion (%.2f s)"
             % (rules.dash_invulnerable_s, (post[1] + 8.0) / fall))
    fl = (getattr(arena, "lanes", {}) or {}).get("floor") or boss.get("arena", {}).get("lanes", {}).get("floor", {})
    f0, f1 = int(fl.get("from_col", 1)), int(fl.get("to_col", 18))
    pairs = []
    if pair_n >= 1:
        c = f0
        while c + pair_n - 1 <= f1:
            pairs.append((c, c + pair_n - 1))
            c += pair_n
    bar_pairs = [pr for pr in pairs if b0 <= pr[0] and pr[1] <= b1]
    out_pairs = [pr for pr in pairs if pr not in bar_pairs]
    pc = {pr: (pr[0] + pr[1] + 1) * 0.5 for pr in pairs}
    if not bar_pairs:
        _err(errors, pre + "Subida: ninguna pareja de %d columnas cabe entera en la barra" % pair_n)
    if not any(pr[1] < b0 for pr in out_pairs) or not any(pr[0] > b1 for pr in out_pairs):
        _err(errors, pre + "Subida: faltan parejas fuera de la barra a cada lado")
    scr = boss.get("arena", {}).get("screen", [6, 1, 8, 4])
    mid = float(scr[0]) + float(scr[2]) * 0.5
    bar_y = float(bar.get("surface_row", 6)) * T
    floor_y = float(fl.get("surface_row", 10)) * T
    gap_k = float(model.get("gap_k", 1.3))
    bar_budget = up_warn + (bar_y - spawn_y - post[1]) / fall
    floor_budget = up_warn + (floor_y - spawn_y - post[1]) / fall
    worst_bar = 0.0
    for n in bar_reach:
        for pr in bar_pairs:
            worst_bar = max(worst_bar, abs(n[0] + 0.5 - pc[pr]) * T / run)
    if worst_bar * gap_k > bar_budget + EPS:
        _err(errors, pre + "Subida: desde la barra hacen falta %.2f s hasta el hueco (gap_k = %g) y las publicaciones "
                           "llegan a la barra a los %.2f s" % (worst_bar * gap_k, gap_k, bar_budget))
    worst_floor = 0.0
    for g in bar_pairs:
        side = [pr for pr in out_pairs if (pc[pr] > mid) == (pc[g] <= mid)] or out_pairs
        for f in side:
            for n in floor_cells:
                x = n[0] + 0.5
                worst_floor = max(worst_floor, min(abs(x - pc[g]), abs(x - pc[f])) * T / run)
    if worst_floor * gap_k > floor_budget + EPS:
        _err(errors, pre + "Subida: desde el suelo hacen falta %.2f s hasta un hueco (gap_k = %g) y las publicaciones "
                           "llegan al suelo a los %.2f s" % (worst_floor * gap_k, gap_k, floor_budget))
    out["upload"] = {"pairs": len(pairs), "bar_pairs": len(bar_pairs), "worst_bar_s": round(worst_bar, 3),
                     "bar_budget_s": round(bar_budget, 3), "worst_floor_s": round(worst_floor, 3),
                     "floor_budget_s": round(floor_budget, 3)}
    # KD.
    kboss = copy.deepcopy(boss)
    for n, over in kv.get("phases", {}).items():
        kboss.setdefault("phase%s" % n, {}).update(over)
    kboss["phase4"] = copy.deepcopy(p4)
    lap2 = dict(boss.get("laps", {}).get("2", {}))
    lap2["hits_per_phase"] = kv.get("hits_per_phase", lap2.get("hits_per_phase"))
    lap2["mark_duration_s"] = float(kv.get("mark_duration_s", lap2.get("mark_duration_s", 3.0)))
    kboss["laps"] = {"2": lap2}
    vm = copy.deepcopy(boss.get("validation_model", {}))
    for key, value in model.items():
        if key not in ("safe_k", "gap_k"):
            vm[key] = value
    kboss["validation_model"] = vm
    kreport = {}
    for name in _phase_slots(kboss, 4):
        if name not in slots:
            _err(errors, pre + "fase 4: slot '%s' no esta en arena.slots" % name)
    kreport["windows"] = _autoplay_window_rows(kboss, (1, 2, 3, 4), rules, T, conv, bar, slots, bar_reach, floor_cells,
                                               float(vm.get("window_k", 2.0)), float(vm.get("climb_k", 1.0)),
                                               set(), errors, pre)
    check_mark(arena, kboss, errors, kreport)
    # KE.
    check_energy(arena, kboss, rules, upgrades, errors, kreport, root, lap_fn=energy_lap_autoplay)
    out.update(kreport)
    report["autoplay_kernel"] = out


def _window_need_pound(rules, travel):
    """Como _window_need, con el golpe al suelo hasta aterrizar (la pausa empieza ahi y congela la ventana) en
    lugar de las poses del pulso y del laser."""
    pose = rules.pound_land_s
    after = travel + rules.debug_hold_s + rules.debug_world_scale * pose
    first = rules.debug_hold_s + rules.debug_world_scale * (travel + pose)
    running = rules.debug_hold_s + rules.debug_world_scale * (max(travel - rules.debug_hold_s, 0.0) + pose)
    return min(after, first, running)


def energy_lap_autoplay(arena, boss, lap, rules, laser_damage, errors, scenario, root):
    """Pelea torpe de Autoplay por fase (validation_model): ventanas con sus golpes (la fase 2 suma los que
    recupera la cuenta: heals), Debug por ventana (debug_s, mas early_debug_s en la ventana perdida) al gasto de
    la arena, dashes por ventana y un laser fallado por ventana. Sin Burbujas: solo cargadores y el relleno del
    cambio de fase."""
    model = boss.get("validation_model", {})
    lm = model.get("laps", {}).get(str(lap))
    entry = boss.get("laps", {}).get(str(lap), {})
    if lm is None:
        _err(errors, "validation_model.laps sin la vuelta %s" % lap)
        return None
    drain = rules.debug_drain * float(arena.level.get("debug_drain_scale", 1.0))
    margin = float(model.get("min_margin", 20.0))
    emax = rules.energy_max
    misses = int(model.get("misses_per_window", 1))
    dashes = model.get("dashes_per_window", [1, 1, 1])
    early = model.get("early_debug_s", [0, 0, 0])
    heals = model.get("heals", [0, 0, 0])
    hits = entry.get("hits_per_phase", [])
    refill = float(boss.get("phase_change_refill", {}).get("energy", 0.0))
    charge = max((float(p.get("amount", 50.0)) for _, _, p in arena.chargers), default=50.0)
    detour = float(model.get("detour_s_per_charge", 1.3))
    energy = emax
    phases = []
    for p, windows in enumerate(lm.get("windows", [])):
        heal = int(heals[p] if p < len(heals) else 0)
        if p < len(hits) and sum(windows) != hits[p] + heal:
            _err(errors, "validation_model vuelta %s fase %d: las ventanas suman %d golpes y la fase tiene %d (+%d que "
                         "recupera)" % (lap, p + 1, sum(windows), hits[p], heal))
        peaks = []
        for h in windows:
            debug_s = float(lm["debug_s"][p]) + (float(early[p] if p < len(early) else 0.0) if h == 0 else 0.0)
            lasers = math.ceil(h / laser_damage) + misses
            peaks.append(debug_s * drain + int(dashes[p] if p < len(dashes) else 0) * rules.dash_cost
                         + lasers * rules.laser_cost)
        peak = max(peaks) if peaks else 0.0
        spend = sum(peaks)
        income = refill if p > 0 else 0.0
        need = max(0.0, spend - energy - income)
        charges = int(math.ceil(need / charge - EPS)) if need > 0 else 0
        energy = min(emax, energy + income + charges * charge - spend)
        if peak > emax - margin + EPS:
            _err(errors, "%s, vuelta %s, fase %d: pico de la pelea torpe %.1f con %.0f de energia (margen %.1f < %.0f)"
                 % (scenario, lap, p + 1, peak, emax, emax - peak, margin))
        phases.append({"peak": round(peak, 2), "margin": round(emax - peak, 2), "spend": round(spend, 2),
                       "charges": charges, "detour_s": round(charges * detour, 2), "end_energy": round(energy, 2)})
    return {"energy_max": emax, "debug_drain_per_s": round(drain, 3), "laser_cost": rules.laser_cost,
            "laser_damage": laser_damage, "dash_cost": rules.dash_cost, "phases": phases,
            "min_margin": round(min((ph["margin"] for ph in phases), default=0.0), 2),
            "total_spend": round(sum(ph["spend"] for ph in phases), 2),
            "total_charges": sum(ph["charges"] for ph in phases),
            "total_detour_s": round(sum(ph["detour_s"] for ph in phases), 2)}


# --- La Curadora (Mundo 3; paso 16 de docs/propuesta-mundo-3.md, §7.2) ---
#
# Valores de juego: data/bosses/curator.json (arena, ataques, fases, laps y validation_model), data/levels/3-boss.json
# (geometria, plataformas de likes, marcos pequenos, espejos, cazador, cargadores, debug_drain_scale y
# debug_world_scale), data/world3_objects.json (cazador, plataforma de likes), data/isak_abilities.json (Comprimir) y
# los de Rules (fisica, pulso, laser, Debug, dash y mejoras): nada se copia aqui. Recorridos: Dijkstra por tiempo
# (travel_s de cada movimiento del modelo de validate_level) sobre la arena con las plataformas de likes como
# plataformas de una via (Isak siempre tiene likes >= umbral: respawn_min_likes, regla J). Reglas:
#   A. Basicas (_basic_geometry): pantalla, carril del suelo y cargadores a <= arena.charger_max_tiles.
#   B. Avisos de 6-12 cuadros a arena.anim_fps (flash, filtro de suelo, recorte, marco que se cierra, salida del
#      Reflejo); con el Debug duran 1 / debug_world_scale mas (escala <= 1). El giro del cazador (no dana) da al
#      menos 6 cuadros por paso de 45 grados para pulsarlo mirando a la esquina.
#   C. Un ataque a la vez y siempre un refugio: el flash tiene celdas tapadas (biombo, plataforma, terreno) desde
#      cada fuente (lente; fase 2, cada espejo de esquina) a las que se llega desde todo el suelo en su aviso; el
#      filtro deja celdas sin pincho a las que se llega en su entrada; del recorte se sale andando en su aviso.
#   D. Ventanas de las fases 1 y 3 (nucleo en window_core_px del lado de la ventana): pulso y laser desde celdas de
#      pie (las plataformas de likes); ventana (s del mundo) >= k x (recorrido + Debug + poses, _window_need) desde
#      cada conjunto de salida [nombre, k] de validation_model.window_from.<fase> (window_from_laps.<vuelta> lo
#      sustituye en un acceso): platform (la plataforma del lado: donde se espera), platforms (cualquiera: lado al
#      azar), half (el suelo de la mitad de la ventana: el lado de Isak), floor (todo el suelo) y after_close (tras
#      el cierre de un marco: comprimido en el marco pequeno, recien salido de la mitad o empujado).
#   E. Fase 2 (de espaldas): cada espejo de esquina queda en una de las 8 orientaciones del cazador, el camino
#      cazador -> esquina -> espalda no cruza terreno, hay celdas de pie desde las que el cazador, girando hacia
#      Isak desde su reposo, pasa por una esquina y le llega el pulso y el laser; ventana >= k x (recorrido + giros
#      del cazador + Debug + poses).
#      Y con validation_model.window2_miss_k (2026-11-03): ventana >= window2_miss_k x (primer intento + reintento
#      tras una diagonal fallada: el cazador se queda un giro en la esquina y sigue hacia Isak, Isak sale de su radio,
#      el cazador vuelve al reposo, Isak vuelve y el cazador gira otra vez a la esquina; con el Debug activo).
#   F. Fase 3, marcos que se cierran: cada marco pequeno esta libre (hueco sin terreno ni objetos de la fase 3, con
#      techo: Isak de pie no cabe y comprimido si) y desde cada celda de su mitad se sale de la mitad o se entra
#      comprimido en el marco en aviso + cierre; el empujon cae fuera de la mitad.
#   G. Marca (mark_duration_s, sin el Debug: caso peor; fase 2: el cazador congelado freeze_s): caben los laseres de
#      la peor ventana torpe (golpes + fallados); un golpe por marca (mark_hits) y un golpe por ventana.
#   H. Energia torpe por acceso (base, tope del acceso y todo al maximo): pico por ventana <= maximo - min_margin
#      (energy_lap_autoplay) y <= respawn_min_energy + una carga; Debug del modelo >= el que pide la solucion.
#   I. Cargadores: el enfriamiento del acceso cabe en CHARGER_ROTATION ciclos (los mas cortos entre ventanas:
#      alternando los dos mas cercanos siempre hay uno listo) y las cargas de cada fase <= cargadores x ventanas.
#   J. Likes: respawn_min_likes >= umbral de las plataformas (la ventana no depende de los corazones).

CURATOR_SIDES = ("left", "right")
HUNTER_FACINGS = ("e", "ne", "n", "nw", "w", "sw", "s", "se")
# Cargadores que se alternan entre ventanas (los dos mas cercanos: charger_second_worst_tiles).
CHARGER_ROTATION = 2


def curator_level(level):
    """Copia del nivel con las plataformas de likes como plataformas de una via '-' (en su fila)."""
    g = copy.deepcopy(level)
    grid = [list(row) for row in g["grid"]]
    for o in level.get("objects", []):
        if o.get("type") != "like_platform":
            continue
        r = int(o["y"])
        for c in range(int(o["x"]), int(o["x"]) + int(o.get("params", {}).get("width_tiles", 1))):
            if 0 <= r < len(grid) and 0 <= c < len(grid[r]) and grid[r][c] == ".":
                grid[r][c] = "-"
    g["grid"] = ["".join(row) for row in grid]
    return g


def _travel_times(arena, sources):
    """Tiempo minimo (s reales) a cada celda de pie desde `sources` ({celda: t0}): Dijkstra con travel_s por
    movimiento del modelo de validate_level (sin el Debug)."""
    best = {n: float(t) for n, t in sources.items() if n in arena.reachable}
    heap = [(t, n) for n, t in best.items()]
    heapq.heapify(heap)
    while heap:
        t, n = heapq.heappop(heap)
        if t > best.get(n, float("inf")) + EPS:
            continue
        for e in arena.model.edges(n, arena.model.initial, False):
            if max(e["h"], e["v"]) > arena.rules.limit + EPS:
                continue
            to = e["to"]
            nt = t + arena.travel_s(n, to)
            if nt + EPS < best.get(to, float("inf")):
                best[to] = nt
                heapq.heappush(heap, (nt, to))
    return best


def _roundi(x):
    return int(math.copysign(math.floor(abs(x) + 0.5), x))


def _facing_index(vx, vy):
    """Como HunterMirror.index_for_vector (0 = e, sentido antihorario, y hacia abajo)."""
    if abs(vx) < EPS and abs(vy) < EPS:
        return 0
    return _roundi(math.atan2(-vy, vx) / (math.pi * 0.25)) % 8


def _step_toward(index, target):
    diff = (target - index) % 8
    if diff == 0:
        return index
    return (index + (1 if diff <= 4 else -1)) % 8


def _segment_blocked(arena, a, b, skip=()):
    """El segmento a-b (px) cruza una celda de terreno (salvo las de `skip`)."""
    steps = max(int(math.ceil(math.hypot(b[0] - a[0], b[1] - a[1]) / 8.0)), 1)
    for i in range(1, steps):
        f = float(i) / steps
        c, r = int((a[0] + (b[0] - a[0]) * f) // arena.T), int((a[1] + (b[1] - a[1]) * f) // arena.T)
        if (c, r) not in skip and arena.solid(c, r):
            return True
    return False


def _laser_to_rect(arena, node, facing, rect):
    """El laser de Isak en `node` mirando a `facing` da en `rect` (px: x, y, w, h) sin terreno en medio."""
    return _laser_hits(arena, node, facing, [rect])


def _pulse_to_rect(arena, node, facing, rect):
    px, py = arena.phone(node, facing)
    cx = min(max(px, rect[0]), rect[0] + rect[2])
    cy = min(max(py, rect[1]), rect[1] + rect[3])
    return math.hypot(px - cx, py - cy) <= arena.rules.pulse_radius + EPS


def _body_center(arena, node):
    fx, fy = arena.feet(node)
    return (fx, fy - arena.rules.hitbox_h / 2.0)


def _curator_telegraphs(boss, root, errors, report, world_scale):
    fps = anim_fps(boss)
    lo, hi = TELEGRAPH_FRAMES
    p3 = boss.get("phase3", {})
    items = [("flash", boss.get("flash", {}).get("warn_frames")),
             ("filtro de suelo", boss.get("floor_filter", {}).get("enter_frames")),
             ("recorte", boss.get("crop", {}).get("warn_frames")),
             ("marco que se cierra", p3.get("frame_warn_frames")),
             ("salida del Reflejo", float(p3.get("reflection_emerge_s", 0.0)) * fps)]
    out = []
    for name, frames in items:
        if not isinstance(frames, (int, float)) or not lo - EPS <= frames <= hi + EPS:
            _err(errors, "aviso de '%s': %s cuadros a %g fps (deben ser de %d a %d)" % (name, frames, fps, lo, hi))
            continue
        out.append((name, "%g cuadros (%.2f s)" % (frames, frames / fps)))
    hunter = load_json(os.path.join(root, "data", "world3_objects.json")).get("hunter_mirror", {})
    turn = float(hunter.get("turn_interval_s", 0.6))
    if turn * fps + EPS < lo:
        _err(errors, "giro del cazador: cada orientacion dura %.2f s (%.1f cuadros a %g fps < %d) para pulsarlo "
                     "mirando a una esquina" % (turn, turn * fps, fps, lo))
    out.append(("giro del cazador (no dana)", "%.1f cuadros por paso (%.2f s; brillo %d cuadros a %g fps)"
                % (turn * fps, turn, int(hunter.get("warn_frames", 9)), float(hunter.get("anim_fps", 60.0)))))
    if not 0.0 < world_scale <= 1.0 + EPS:
        _err(errors, "con el Debug el mundo va a x%g: los avisos durarian menos que sin el Debug" % world_scale)
    report["telegraphs"] = out
    report["debug_world_scale"] = round(world_scale, 3)


def validate_curator_arena(level, boss, root=ROOT, upgrades=(), physics_path=None,
                           jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    plain = Arena(level, boss, rules)
    report = {"boss": boss.get("id"), "reachable_cells": len(plain.reachable)}
    _basic_geometry(plain, boss, errors, report)
    _curator_telegraphs(boss, root, errors, report, rules.debug_world_scale)
    arena = Arena(curator_level(level), boss, rules)
    T = arena.T
    ab = boss.get("arena", {})
    model = boss.get("validation_model", {})
    laps = boss.get("laps", {})
    w3 = load_json(os.path.join(root, "data", "world3_objects.json"))
    compress = load_json(os.path.join(root, "data", "isak_abilities.json")).get("compress", {})
    weak_r = float(load_json(os.path.join(root, "data", "weak_point.json"))["radius_px"])
    floor = [n for n in arena.lane_cells("floor") if n in arena.reachable] if "floor" in arena.lanes else []
    halves = {s: tuple(int(v) for v in ab.get("halves", {}).get(s, [0, -1])) for s in CURATOR_SIDES}
    half_floor = {s: [n for n in floor if halves[s][0] <= n[0] <= halves[s][1]] for s in CURATOR_SIDES}
    times = {n: _travel_times(arena, {n: 0.0}) for n in arena.reachable}
    platforms = [o for o in level.get("objects", []) if o.get("type") == "like_platform"]
    plat_cells = {(c, int(o["y"]) - 1) for o in platforms
                  for c in range(int(o["x"]), int(o["x"]) + int(o.get("params", {}).get("width_tiles", 1)))}
    report["platform_cells"] = [len([n for n in plat_cells if n in arena.reachable]), len(plat_cells)]
    if not plat_cells or not any(n in arena.reachable for n in plat_cells):
        _err(errors, "las plataformas de likes no se alcanzan desde P (por las repisas)")
    card_h = float(w3.get("like_platform", {}).get("card_height_px", 32))
    covers = [tuple(float(v) * T for v in cells) for cells in ab.get("biombos", [])]
    cards = [(float(o["x"]) * T, float(o["y"]) * T, float(o.get("params", {}).get("width_tiles", 1)) * T, card_h)
             for o in platforms]

    def worst_to(starts, targets):
        """Peor (max) sobre `starts` ({celda: t0}) del minimo tiempo a `targets`."""
        worst = None
        for n, t0 in starts.items():
            tt = times.get(n, {})
            best = min((tt[g] for g in targets if g in tt), default=None)
            if best is None:
                return None
            worst = max(worst or 0.0, t0 + best)
        return worst

    # C. Refugios: flash, filtro de suelo y recorte.
    fps = anim_fps(boss)
    flash = boss.get("flash", {})
    flash_warn = float(flash.get("warn_frames", 9)) / fps
    frame_cells = ab.get("frame", [6, 1, 8, 4])
    lens = ab.get("lens_px", [256, 24])
    sources = {"lente": (float(frame_cells[0]) * T + float(lens[0]), float(frame_cells[1]) * T + float(lens[1]))}
    corners = {s: tuple(int(v) for v in ab.get("corner_mirrors", {}).get(s, [0, 0])) for s in CURATOR_SIDES}
    for s in CURATOR_SIDES:
        sources["espejo %s" % s] = ((corners[s][0] + 0.5) * T, (corners[s][1] + 0.5) * T)
    flash_out = {}
    for name, src in sources.items():
        covered = []
        for n in sorted(arena.reachable):
            cx, cy = _body_center(arena, n)
            top = cy - arena.rules.hitbox_h / 2.0
            under = any(src[1] < y and top >= y + h - 0.5 and x <= cx <= x + w for x, y, w, h in cards)
            line = any(x <= src[0] + (cx - src[0]) * f <= x + w and y <= src[1] + (cy - src[1]) * f <= y + h
                       for f in (i / 64.0 for i in range(1, 64)) for x, y, w, h in covers + cards)
            if under or line or _segment_blocked(arena, src, (cx, cy), skip={corners["left"], corners["right"]}):
                covered.append(n)
        worst = worst_to({n: 0.0 for n in floor}, covered) if covered else None
        flash_out[name] = {"covered": len(covered), "worst_s": round(worst, 3) if worst is not None else None}
        if not covered:
            _err(errors, "flash desde %s: ninguna celda de pie queda tapada (biombo, plataforma o terreno)" % name)
        elif worst is None or worst > flash_warn + EPS:
            _err(errors, "flash desde %s: desde el suelo se tarda %s s en taparse y el aviso dura %.2f"
                 % (name, "?" if worst is None else "%.2f" % worst, flash_warn))
    report["cur_flash"] = {"warn_s": round(flash_warn, 3), "sources": flash_out}
    ff = boss.get("floor_filter", {})
    enter = float(ff.get("enter_frames", 9)) / fps
    spikes = ff.get("spikes", {})
    filter_rows = ab.get("floor_filter_rows", [7, 9])
    filt = {}
    for lap, entry in sorted(laps.items()):
        mode = entry.get("floor_filter", "half")
        zones = [("all", spikes.get("all", []), (1, arena.cols - 2))] if mode == "all_but_strip" else \
            [(s, spikes.get(s, []), halves[s]) for s in CURATOR_SIDES]
        worst = 0.0
        for name, cols, (c0, c1) in zones:
            cols = {int(c) for c in cols}
            if any(not c0 <= c <= c1 for c in cols):
                _err(errors, "vuelta %s: pinchos del filtro '%s' fuera de su zona (columnas %d-%d)" % (lap, name, c0, c1))
            safe = [n for n in arena.reachable if not (n[0] in cols and int(filter_rows[0]) <= n[1] <= int(filter_rows[1]))]
            inside = [n for n in floor if c0 <= n[0] <= c1]
            w = worst_to({n: 0.0 for n in inside}, safe)
            if w is None or w > enter + EPS:
                _err(errors, "vuelta %s: del filtro '%s' no se llega a una celda sin pincho en su entrada (%.2f s)"
                     % (lap, name, enter))
            worst = max(worst, w or 0.0)
        filt[lap] = {"mode": mode, "worst_s": round(worst, 3)}
    report["cur_floor_filter"] = {"enter_s": round(enter, 3), "laps": filt}
    crop = boss.get("crop", {})
    crop_warn = float(crop.get("warn_frames", 9)) / fps
    escape_px = float(crop.get("strip_cols", 3)) * T / 2.0 + arena.rules.hitbox_w / 2.0
    crop_walk = escape_px / arena.rules.walk_speed
    if crop_walk > crop_warn + EPS and arena.rules.dash_distance + EPS < escape_px:
        _err(errors, "recorte: salir de la franja andando tarda %.2f s (aviso %.2f) y el dash no la cruza"
             % (crop_walk, crop_warn))
    report["cur_crop"] = {"warn_s": round(crop_warn, 3), "walk_s": round(crop_walk, 3),
                          "dash_px": arena.rules.dash_distance, "escape_px": escape_px}
    # D. Ventanas de las fases 1 y 3.
    k = float(model.get("window_k", 2.0))
    froms = model.get("window_from", {})
    cores = {s: tuple(float(v) for v in ab.get("window_core_px", {}).get(s, [0, 0])) for s in CURATOR_SIDES}
    reach = {}
    for s in CURATOR_SIDES:
        pulse, laser = [], []
        for n in sorted(arena.reachable):
            for f in (1.0, -1.0):
                px, py = arena.phone(n, f)
                if math.hypot(px - cores[s][0], py - cores[s][1]) <= arena.rules.pulse_radius + weak_r + EPS:
                    pulse.append(n)
                if _laser_to_rect(arena, n, f, (cores[s][0] - weak_r, cores[s][1] - weak_r, 2 * weak_r, 2 * weak_r)):
                    laser.append(n)
        reach[s] = (sorted(set(pulse)), sorted(set(laser)))
        if not pulse:
            _err(errors, "ventana %s: el nucleo (%g, %g) no se alcanza con el pulso desde ninguna celda de pie" % ((s,) + cores[s]))
        if not laser:
            _err(errors, "ventana %s: el nucleo (%g, %g) no se alcanza con el laser desde ninguna celda de pie" % ((s,) + cores[s]))
    squash = float(compress.get("squash_s", 0.15))
    crawl = float(compress.get("walk_speed_px_s", 160.0))
    smalls = {s: [int(v) for v in ab.get("small_frames", {}).get(s, [0, 0, 0, 0])] for s in CURATOR_SIDES}

    def frame_exit(s):
        """(celda de entrada junto al marco pequeno de `s`, s para salir de el comprimido y recuperarse)."""
        c, r, w, _ = smalls[s]
        entry = (c + w, r) if s == "left" else (c - 1, r)
        inner = (c + w) * T - arena.rules.hitbox_w / 2.0 if s == "left" else c * T + arena.rules.hitbox_w / 2.0
        crawl_px = abs((entry[0] + 0.5) * T - inner)
        return entry, crawl_px / max(crawl, 1.0) + squash

    def other(s):
        return "right" if s == "left" else "left"

    def start_sets(name, side):
        """Conjuntos de salida de una ventana en el lado `side`: {celda: t0}."""
        if name == "half":
            return {n: 0.0 for n in half_floor[side]}
        if name == "floor":
            return {n: 0.0 for n in floor}
        if name == "platform":
            return {n: 0.0 for n in plat_cells if n in arena.reachable and halves[side][0] <= n[0] <= halves[side][1]}
        if name == "platforms":
            return {n: 0.0 for n in plat_cells if n in arena.reachable}
        if name == "after_close":
            # Tras el cierre en `side` (Isak comprimido en su marco pequeno) o en el otro lado (Isak salio a la
            # primera columna de `side` o lo empujo a push_col).
            entry, t0 = frame_exit(side)
            out = {entry: t0}
            border = halves[side][0] if side == "right" else halves[side][1]
            out[(border, entry[1])] = 0.0
            push = int(ab.get("push_col", {}).get(other(side), border))
            out[(push, entry[1])] = 0.0
            return {n: t for n, t in out.items() if n in arena.reachable}
        return {}

    def specs(lap, p, default):
        """[(conjunto de salida, k)] de la fase `p`: validation_model.window_from_laps.<vuelta>.<fase> o
        window_from.<fase> (un nombre suelto usa window_k)."""
        spec = model.get("window_from_laps", {}).get(str(lap), {}).get(str(p)) or froms.get(str(p)) or default
        spec = [spec] if isinstance(spec, str) else spec
        return [(item, k) if isinstance(item, str) else (item[0], float(item[1])) for item in spec]

    cur_windows = []
    for lap, entry in sorted(laps.items()):
        for p, name, kk in [(p, n, kv) for p in (1, 3) for n, kv in specs(lap, p, "half" if p == 1 else "after_close")]:
            window = float(entry.get("phase1_window_s", 5.0)) if p == 1 else float(boss.get("phase3", {}).get("window_s", 3.0))
            worst_travel = 0.0
            for s in CURATOR_SIDES:
                starts = start_sets(name, s)
                if not starts:
                    _err(errors, "vuelta %s, fase %d: sin celdas de salida '%s' en el lado %s" % (lap, p, name, s))
                    continue
                t = worst_to(starts, reach[s][0])
                if t is None:
                    _err(errors, "vuelta %s, fase %d: desde '%s' no se llega a donde el pulso alcanza la lente (%s)"
                         % (lap, p, name, s))
                    continue
                worst_travel = max(worst_travel, t)
            need = kk * _window_need(arena, worst_travel)
            if window + EPS < need:
                _err(errors, "vuelta %s, fase %d: la ventana dura %.2f s del mundo y desde '%s' hacen falta %.2f "
                             "(k = %g x (recorrido %.2f s + Debug + poses))" % (lap, p, window, name, need, kk,
                                                                                worst_travel))
            cur_windows.append({"lap": lap, "phase": p, "from": name, "k": kk, "window_s": window,
                                "travel_s": round(worst_travel, 3), "need_s": round(need, 3)})
    # E. Fase 2: el cazador.
    hunter_id = ab.get("hunter", "")
    hunter = next((o for o in level.get("objects", []) if o.get("type") == "hunter_mirror"
                   and o.get("params", {}).get("id") == hunter_id), None)
    hcfg = w3.get("hunter_mirror", {})
    hunter_out = {}
    if hunter is None:
        _err(errors, "fase 2: no hay espejo cazador '%s' en la arena" % hunter_id)
    else:
        if 2 not in hunter.get("active_in_phase", [2]):
            _err(errors, "fase 2: el cazador '%s' no esta activo en la fase 2" % hunter_id)
        hc = ((int(hunter["x"]) + 0.5) * T, (int(hunter["y"]) + 0.5) * T)
        hr = hcfg.get("hit_rect", [0, 0, 64, 64])
        hrect = (int(hunter["x"]) * T + float(hr[0]), int(hunter["y"]) * T + float(hr[1]), float(hr[2]), float(hr[3]))
        rest = HUNTER_FACINGS.index(hunter.get("params", {}).get("facing", "n"))
        radius = float(hcfg.get("track_radius_tiles", 3.0)) * T
        turn = float(hcfg.get("turn_interval_s", 0.6))
        freeze = float(hcfg.get("freeze_s", 3.0))
        back = tuple(float(v) for v in ab.get("back_core_px", [0, 0]))
        corner_index = {}
        for s in CURATOR_SIDES:
            mirror = next((o for o in level.get("objects", []) if o.get("type") == "mirror"
                           and (int(o["x"]), int(o["y"])) == corners[s]), None)
            if mirror is None or 2 not in mirror.get("active_in_phase", [2]):
                _err(errors, "fase 2: falta el espejo de esquina %s en %s (activo en la fase 2)" % (s, list(corners[s])))
            cc = ((corners[s][0] + 0.5) * T, (corners[s][1] + 0.5) * T)
            idx = _facing_index(cc[0] - hc[0], cc[1] - hc[1])
            if idx % 2 == 0:
                _err(errors, "fase 2: el espejo de esquina %s no queda en diagonal del cazador (%s)" % (s, HUNTER_FACINGS[idx]))
            if idx == rest:
                _err(errors, "fase 2: el cazador en reposo ya mira al espejo de esquina %s" % s)
            skip = {corners[s], (int(hunter["x"]), int(hunter["y"]))}
            if _segment_blocked(arena, hc, cc, skip) or _segment_blocked(arena, cc, back, skip):
                _err(errors, "fase 2: el camino cazador -> espejo %s -> espalda cruza terreno" % s)
            corner_index[idx] = s
        cells = []
        cell_target = {}
        for n in sorted(arena.reachable):
            bx, by = _body_center(arena, n)
            to = (bx - hc[0], by - hc[1])
            target = _facing_index(*to) if math.hypot(*to) <= radius + EPS else rest
            idx, steps, hit = rest, 0, None
            if rest in corner_index:
                hit = corner_index[rest]
            while hit is None and idx != target:
                idx = _step_toward(idx, target)
                steps += 1
                hit = corner_index.get(idx)
            if hit is None:
                continue
            f = 1.0 if hc[0] >= arena.feet(n)[0] else -1.0
            if _pulse_to_rect(arena, n, f, hrect) and _laser_to_rect(arena, n, f, hrect):
                cells.append((n, steps, hit))
                cell_target[n] = target
        hunter_out = {"cells": [[list(n), st, s] for n, st, s in cells], "turn_s": turn, "freeze_s": freeze,
                      "rest": HUNTER_FACINGS[rest], "corners": {s: HUNTER_FACINGS[i] for i, s in corner_index.items()}}
        if not cells:
            _err(errors, "fase 2: no hay celda de pie desde la que el cazador, al girar hacia Isak, pase por un espejo "
                         "de esquina y le lleguen el pulso y el laser")
        window2 = float(boss.get("phase2", {}).get("window_s", 5.0))
        miss_k = float(model.get("window2_miss_k", 0.0))
        scale = arena.rules.debug_world_scale
        outside = [g for g in floor if math.hypot(_body_center(arena, g)[0] - hc[0],
                                                  _body_center(arena, g)[1] - hc[1]) > radius + EPS]

        def retry_s(c, st):
            """Diagonal fallada (s del mundo, con el Debug ya activo): el cazador se queda `turn` en la esquina y
            sigue hasta mirar a Isak; Isak sale de su radio, el cazador vuelve al reposo, Isak vuelve a la celda y el
            cazador gira otra vez `st` pasos hasta la esquina. 0 si la esquina es su objetivo (no se pasa de largo)."""
            target = cell_target.get(c, rest)
            if target in corner_index:
                return 0.0
            back_steps = min((target - rest) % 8, (rest - target) % 8)
            best_out = None
            for g in outside:
                if g in times.get(c, {}) and c in times.get(g, {}):
                    t = times[c][g] + times[g][c]
                    if best_out is None or t < best_out:
                        best_out = t
            if best_out is None:
                return float("inf")
            return turn + scale * best_out + back_steps * turn + st * turn
        for lap, name, kk in [(lap, n, kv) for lap in sorted(laps) for n, kv in specs(lap, 2, "floor")]:
            starts = {n: 0.0 for n in floor} if name == "floor" else start_sets(name, "left")
            worst_need, worst_travel, worst_turn = 0.0, 0.0, 0.0
            worst_miss, worst_retry = 0.0, 0.0
            for n, t0 in starts.items():
                best = None
                best_miss = None
                for c, st, _ in cells:
                    if c not in times.get(n, {}):
                        continue
                    t = t0 + times[n][c]
                    need = _window_need(arena, t) + st * turn
                    if best is None or need < best[0]:
                        best = (need, t, st * turn)
                    if miss_k > 0.0:
                        rs = retry_s(c, st)
                        if best_miss is None or need + rs < best_miss[0]:
                            best_miss = (need + rs, rs)
                if best_miss is not None and best_miss[0] > worst_miss:
                    worst_miss, worst_retry = best_miss
                if best is None:
                    _err(errors, "vuelta %s, fase 2: desde %s no se llega a una celda del cazador" % (lap, list(n)))
                    continue
                if best[0] > worst_need:
                    worst_need, worst_travel, worst_turn = best
            need = kk * worst_need
            if window2 + EPS < need:
                _err(errors, "vuelta %s, fase 2: la ventana dura %.2f s del mundo y desde '%s' hacen falta %.2f (k = %g x "
                             "(recorrido %.2f s + giro del cazador %.2f s + Debug + poses))"
                     % (lap, window2, name, need, kk, worst_travel, worst_turn))
            entry = {"lap": lap, "phase": 2, "from": name, "k": kk, "window_s": window2,
                     "travel_s": round(worst_travel, 3), "turn_s": round(worst_turn, 3), "need_s": round(need, 3)}
            if miss_k > 0.0:
                miss_need = miss_k * worst_miss
                if window2 + EPS < miss_need:
                    _err(errors, "vuelta %s, fase 2: la ventana dura %.2f s del mundo y con una diagonal fallada desde '%s' "
                                 "hacen falta %.2f (window2_miss_k = %g x (primer intento %.2f s + reintento %.2f s: "
                                 "salir del radio del cazador, que vuelva al reposo y vuelva a la esquina))"
                         % (lap, window2, name, miss_need, miss_k, worst_miss - worst_retry, worst_retry))
                entry.update({"miss_k": miss_k, "retry_s": round(worst_retry, 3), "miss_need_s": round(miss_need, 3)})
            cur_windows.append(entry)
    cur_windows.sort(key=lambda w: (w["lap"], w["phase"], -w["k"]))
    report["cur_windows"] = cur_windows
    report["cur_hunter"] = hunter_out
    report["cur_reach"] = {s: {"pulse_cells": len(reach[s][0]), "laser_cells": len(reach[s][1])} for s in CURATOR_SIDES}
    # F. Fase 3: marcos que se cierran.
    p3 = boss.get("phase3", {})
    close_s = float(p3.get("frame_warn_frames", 9)) / fps + float(p3.get("frame_close_s", 0.5))
    frames_out = {}
    phase3_things = [o for o in level.get("objects", []) + level.get("enemies", [])
                     if o.get("type") != "small_frame" and 3 in o.get("active_in_phase", [1, 2, 3])]
    for s in CURATOR_SIDES:
        c, r, w, h = smalls[s]
        rect_cells = [(cc, rr) for cc in range(c, c + w) for rr in range(r, r + h)]
        sf = next((o for o in level.get("objects", []) if o.get("type") == "small_frame"
                   and (int(o["x"]), int(o["y"])) in rect_cells), None)
        if sf is None:
            _err(errors, "marco pequeno %s: no hay objeto small_frame en %s" % (s, [c, r, w, h]))
        if any(arena.solid(cc, rr) for cc, rr in rect_cells):
            _err(errors, "marco pequeno %s ocupado: hay terreno en el hueco %s" % (s, [c, r, w, h]))
        busy = [o for o in phase3_things if (int(o["x"]), int(o["y"])) in rect_cells]
        for o in busy:
            _err(errors, "marco pequeno %s ocupado en la fase 3: %s '%s' en (%d, %d)"
                 % (s, o.get("type"), o.get("params", {}).get("id", o.get("id", "")), o["x"], o["y"]))
        if not all(arena.solid(cc, r - 1) for cc in range(c, c + w)):
            _err(errors, "marco pequeno %s: sin techo encima (Isak de pie cabria y no seria un marco pequeno)" % s)
        if h * T + EPS < float(compress.get("height_px", 40)) or w * T + EPS < float(compress.get("width_px", 32)):
            _err(errors, "marco pequeno %s: Isak comprimido no cabe en %d x %d tiles" % (s, w, h))
        if h * T >= arena.rules.hitbox_h - EPS:
            _err(errors, "marco pequeno %s: Isak de pie cabe (%d px de alto)" % (s, h * T))
        if not (halves[s][0] <= c and c + w - 1 <= halves[s][1]):
            _err(errors, "marco pequeno %s fuera de su mitad %s" % (s, list(halves[s])))
        entry, crawl_s = frame_exit(s)
        crawl_in = crawl_s  # entrar cuesta lo mismo que salir (comprimirse + arrastrarse)
        outside = [n for n in floor if not halves[s][0] <= n[0] <= halves[s][1]]
        worst = 0.0
        worst_cell = None
        for n in half_floor[s]:
            tt = times.get(n, {})
            exit_t = min((tt[g] for g in outside if g in tt), default=float("inf"))
            frame_t = tt[entry] + crawl_in if entry in tt else float("inf")
            t = min(exit_t, frame_t)
            if t > worst:
                worst, worst_cell = t, n
        if worst > close_s + EPS:
            _err(errors, "marco que se cierra (%s): desde %s se tarda %.2f s en salir de la mitad o meterse en el marco "
                         "pequeno y el aviso + cierre dura %.2f" % (s, list(worst_cell), worst, close_s))
        push = int(ab.get("push_col", {}).get(s, -1))
        if halves[s][0] <= push <= halves[s][1] or (push, entry[1]) not in arena.reachable:
            _err(errors, "marco que se cierra (%s): el empujon (columna %d) no cae en el suelo de la otra mitad" % (s, push))
        frames_out[s] = {"rect": [c, r, w, h], "worst_s": round(worst, 3),
                         "worst_cell": list(worst_cell) if worst_cell else None,
                         "max_tiles": max((abs(n[0] - entry[0]) for n in half_floor[s]), default=0)}
    report["cur_frames"] = {"close_s": round(close_s, 3), "sides": frames_out}
    # G. Marca.
    misses = int(model.get("misses_per_window", 1))
    mark_out = {}
    for lap, entry in sorted(laps.items()):
        mark = float(entry.get("mark_duration_s", 0.0))
        cap = int(entry.get("mark_hits", 0))
        lm = model.get("laps", {}).get(str(lap), {})
        worst = max((h for ws in lm.get("windows", []) for h in ws), default=0)
        if worst > 1:
            _err(errors, "vuelta %s: la pelea torpe pide %d golpes en una ventana y cada ventana se cierra con su golpe"
                 % (lap, worst))
        if cap > 0 and worst > cap:
            _err(errors, "vuelta %s: la pelea torpe pide %d golpe(s) por marca y la marca da %d (mark_hits)"
                 % (lap, worst, cap))
        if cap <= 0:
            _err(errors, "vuelta %s: mark_hits debe ser >= 1 (un golpe por marca)" % lap)
        need = min(worst, 1) + misses
        shots = mark_shots(rules, mark)
        freeze_s = float(hcfg.get("freeze_s", 3.0))
        shots2 = mark_shots(rules, min(mark, freeze_s))
        if shots < need:
            _err(errors, "vuelta %s: en la marca de %.2f s caben %d laser(es) y la peor ventana torpe pide %d "
                         "(%d golpe(s) + %d fallado(s))" % (lap, mark, shots, need, min(worst, 1), misses))
        if shots2 < need:
            _err(errors, "vuelta %s, fase 2: con el cazador congelado %.2f s y la marca de %.2f caben %d laser(es) y "
                         "hacen falta %d" % (lap, freeze_s, mark, shots2, need))
        scale = max(rules.debug_world_scale, EPS)
        mark_out[lap] = {"mark_s": mark, "real_with_debug_s": round(mark / scale, 3), "shots": shots,
                         "shots_with_debug": mark_shots(rules, mark / scale), "need": need, "mark_hits": cap,
                         "phase2_shots": shots2}
    report["mark"] = mark_out
    # H. Energia (y Debug del modelo).
    check_energy(arena, boss, rules, list(upgrades), errors, report, root, lap_fn=energy_lap_autoplay)
    charge = max((float(pp.get("amount", 50.0)) for _, _, pp in arena.chargers), default=50.0)
    respawn = float(boss.get("respawn_min_energy", 0.0))
    for lap, scen in sorted(report["energy"].items()):
        for name, e in scen.items():
            for p, ph in enumerate(e["phases"]):
                if ph["peak"] > respawn + charge + EPS:
                    _err(errors, "%s, vuelta %s, fase %d: el pico torpe %.1f supera lo que hay al reaparecer (%.0f) mas "
                                 "una carga (%.0f)" % (name, lap, p + 1, ph["peak"], respawn, charge))
    turn_max = max((w.get("turn_s", 0.0) for w in cur_windows), default=0.0)
    for lap in sorted(laps):
        ds = model.get("laps", {}).get(str(lap), {}).get("debug_s", [])
        needs = [rules.pulse_pose_s, turn_max / max(rules.debug_world_scale, EPS) + rules.pulse_pose_s,
                 rules.pulse_pose_s]
        for p, need in enumerate(needs):
            if p < len(ds) and float(ds[p]) + EPS < need:
                _err(errors, "validation_model vuelta %s fase %d: debug_s %.2f s y la solucion lleva el Debug %.2f s"
                     % (lap, p + 1, float(ds[p]), need))
    # I. Cargadores.
    level_cd = sorted({float(pp.get("cooldown_s", 0.0)) for _, _, pp in arena.chargers})
    gap = lambda p: float(boss.get("phase%d" % p, {}).get("attack_gap_s", 0.5))  # noqa: E731
    durations = {"flash": flash_warn, "flash_reflected": flash_warn,
                 "floor_filter": enter + float(ff.get("active_s", 4.0)),
                 "crop": crop_warn + float(crop.get("cut_s", 0.4))}
    charger_out = {}
    for lap, entry in sorted(laps.items()):
        cd = float(entry.get("charger_cooldown_s", level_cd[0] if level_cd else 0.0))
        flashes = int(entry.get("flashes_per_session", 1))
        cycles = []
        for p in (1, 2):
            total = 0.0
            for a in boss.get("phase%d" % p, {}).get("attacks", []):
                total += durations.get(a, 0.0) * (flashes if a.startswith("flash") else 1) + gap(p)
            cycles.append(total)
        cycles.append(float(entry.get("frame_interval_s", 6.0)))
        shortest = min(cycles)
        if cd > CHARGER_ROTATION * shortest + EPS:
            _err(errors, "vuelta %s: los cargadores se enfrian %.1f s y entre ventanas hay %.2f s (alternando %d "
                         "cargadores no hay uno listo en cada ventana)" % (lap, cd, shortest, CHARGER_ROTATION))
        windows = model.get("laps", {}).get(str(lap), {}).get("windows", [])
        for name, e in report["energy"].get(lap, {}).items():
            for p, ph in enumerate(e["phases"]):
                cap = len(arena.chargers) * (len(windows[p]) if p < len(windows) else 0)
                if ph["charges"] > cap:
                    _err(errors, "%s, vuelta %s, fase %d: %d cargas y solo hay %d (cargadores x ventanas)"
                         % (name, lap, p + 1, ph["charges"], cap))
        charger_out[lap] = {"cooldown_s": cd, "cycles_s": [round(c, 2) for c in cycles]}
    if laps and level_cd and abs(level_cd[0] - float(laps.get("1", {}).get("charger_cooldown_s", level_cd[0]))) > EPS:
        _err(errors, "los cargadores del nivel se enfrian %g s y Caché pide %g" % (level_cd[0],
                                                                                float(laps["1"]["charger_cooldown_s"])))
    report["cur_chargers"] = {"count": len(arena.chargers), "level_cooldown_s": level_cd, "laps": charger_out,
                              "debug_drain_scale": float(level.get("debug_drain_scale", 1.0))}
    # J. Likes.
    thresholds = [int(o.get("params", {}).get("threshold", 0)) for o in platforms]
    min_likes = int(boss.get("respawn_min_likes", 0))
    if thresholds and min_likes < max(thresholds):
        _err(errors, "likes al empezar cada fase %d < umbral de las plataformas %d" % (min_likes, max(thresholds)))
    report["cur_likes"] = {"min_likes": min_likes, "thresholds": thresholds}
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


# --- El Visto (Mundo 4; paso 17 de docs/propuesta-mundo-4.md, §7.2) ---
#
# Valores de juego: data/bosses/seen.json (arena, ataques, fases, laps y validation_model), data/levels/4-boss.json
# (geometria, burbujas de una via, Trolls de la fase 2, cargadores, debug_drain_scale y debug_world_scale),
# data/enemies/{troll,sticker,ghost}.json (avisos) y los de Rules (fisica, pulso,
# laser, Debug, dash y mejoras): nada se copia aqui. Recorridos: Dijkstra por tiempo (travel_s de cada movimiento
# del modelo de validate_level) sobre la arena con las burbujas de chat (chat_bubble) como plataformas de una via.
# Reglas:
#   A. Basicas (_basic_geometry): pantalla, carril del suelo y cargadores a <= arena.charger_max_tiles; las
#      burbujas fijas se alcanzan desde P (por las bajas).
#   B. Avisos de 6-12 cuadros a arena.anim_fps (reaparicion, burbujas que caen, zonas «Visto» del suelo y del
#      barrido, Troll, Sticker y Fantasma) y cada punto del «escribiendo…» de cada acceso >= 6 cuadros; con el Debug
#      duran 1 / debug_world_scale mas (escala <= 1). Se esquivan: de la columna de una burbuja que cae y de una zona
#      se sale andando en su aviso; la embestida se atraviesa con el dash (lo que tarda en pasar <= invulnerabilidad)
#      o se salta.
#   C. Fase 1: desde cada celda de pie y mirando a cada lado, la reaparicion (behind_tiles detras, o delante en los
#      accesos con front_every; al otro lado si cae fuera) deja el punto debil a tiro de pulso y de laser desde una
#      celda a la que se llega en la ventana: phase1.window_s >= k x (recorrido + poses), con el Debug ya activo
#      (leyendo el rastro: la ventana es demasiado corta para cargarlo; estrategia debug_on).
#   D. Fase 2 (sin Agitar desde la prueba del usuario del 2026-10-28): el escudo queda a tiro de PULSO (pulse_radius)
#      desde celdas de las burbujas fijas y nunca desde el carril del suelo; cada Sticker de una tanda recien salido
#      (sticker_cols) queda a tiro de pulso desde alguna celda del suelo (el pulso lo desinfla); entre tandas cabe
#      desinflar la tanda (un pulso por Sticker), subir y pulsar el escudo (una pose por capa); ventana en el suelo
#      >= k x (recorrido desde la celda del escudo + Debug + poses).
#   E. Fase 3: el «escribiendo…» queda a tiro de pulso desde el suelo; el punto debil aturdido de cada lado, a tiro de
#      pulso y de laser desde celdas de pie; ventana >= k x (recorrido desde las celdas que interrumpen + Debug +
#      poses) con el lado de la celda que interrumpe; si el mensaje llega, la congelacion se espera (nada ataca).
#   F. Marca (mark_duration_s, sin el Debug: caso peor): caben los laseres de la peor ventana torpe; un golpe por
#      marca (mark_hits >= 1) y un golpe por ventana.
#   G. Energia torpe por acceso (base, tope del acceso y todo al maximo; energy_lap_seen: Debug, dashes y laseres
#      por ventana; el pulso es gratis): pico <= maximo - min_margin y <= respawn_min_energy + una carga.
#   H. Cargadores: el enfriamiento del acceso cabe en CHARGER_ROTATION ciclos (los mas cortos entre ventanas) y las
#      cargas de cada fase <= cargadores x ventanas.

SEEN_SIDES = ("left", "right")


def seen_level(level, root=ROOT):
    """Copia del nivel con las burbujas de chat (no eliminadas) como plataformas de una via '-' en su fila."""
    import world4_model as w4  # noqa: E402
    cfg = load_json(os.path.join(root, "data", "world4_objects.json")).get("chat_bubble", {})
    g = copy.deepcopy(level)
    grid = [list(row) for row in g["grid"]]
    for o in level.get("objects", []):
        p = o.get("params", {})
        if o.get("type") != "chat_bubble" or p.get("deleted"):
            continue
        for c, r in w4.bubble_cells("chat_bubble", int(o["x"]), int(o["y"]), p, cfg):
            if 0 <= r < len(grid) and 0 <= c < len(grid[r]) and grid[r][c] == ".":
                grid[r][c] = "-"
    g["grid"] = ["".join(row) for row in grid]
    return g


def _window_need_debug_on(rules, travel):
    """Ventana (s del mundo) con el Debug ya activo al abrirse: el recorrido y las poses del pulso y del primer
    laser van con el mundo a la escala de la arena."""
    return rules.debug_world_scale * (travel + rules.pulse_pose_s + rules.laser_pose_s)


def _seen_telegraphs(boss, root, errors, report, world_scale):
    fps = anim_fps(boss)
    lo, hi = TELEGRAPH_FRAMES
    items = [("reaparicion", boss.get("ghost_dash", {}).get("warn_frames")),
             ("burbujas que caen", boss.get("falling_bubbles", {}).get("warn_frames")),
             ("zonas «Visto»", boss.get("seen_zones", {}).get("warn_frames")),
             ("barrido de la burbuja", boss.get("seen_sweep", {}).get("warn_frames"))]
    for name in ("troll", "sticker", "ghost"):
        enemy = load_json(os.path.join(root, "data", "enemies", "%s.json" % name))
        frames = enemy.get("anticipation_frames")
        efps = float(enemy.get("anim_fps", fps))
        items.append(("%s" % name, None if frames is None else float(frames) * fps / max(efps, EPS)))
    out = []
    for name, frames in items:
        if not isinstance(frames, (int, float)) or not lo - EPS <= frames <= hi + EPS:
            _err(errors, "aviso de '%s': %s cuadros a %g fps (deben ser de %d a %d)" % (name, frames, fps, lo, hi))
            continue
        out.append((name, "%g cuadros (%.2f s)" % (frames, frames / fps)))
    for lap, entry in sorted(boss.get("laps", {}).items()):
        dot = float(entry.get("dot_interval_s", 1.5))
        if dot * fps + EPS < lo:
            _err(errors, "vuelta %s: cada punto del «escribiendo…» dura %.2f s (%.1f cuadros < %d)" % (lap, dot, dot * fps, lo))
        out.append(("punto del «escribiendo…», vuelta %s" % lap, "%.1f cuadros (%.2f s)" % (dot * fps, dot)))
    if not 0.0 < world_scale <= 1.0 + EPS:
        _err(errors, "con el Debug el mundo va a x%g: los avisos durarian menos que sin el Debug" % world_scale)
    report["telegraphs"] = out
    report["debug_world_scale"] = round(world_scale, 3)


def energy_lap_seen(arena, boss, lap, rules, laser_damage, errors, scenario, root):
    """Pelea torpe de El Visto por fase (validation_model): ventanas con sus golpes, Debug por ventana (debug_s, mas
    early_debug_s en la ventana perdida) al gasto de la arena, dashes y un laser fallado (el pulso que desinfla los
    Stickers y rompe el escudo es gratis). Sin drops: solo cargadores y el relleno del cambio de fase."""
    model = boss.get("validation_model", {})
    lm = model.get("laps", {}).get(str(lap))
    entry = boss.get("laps", {}).get(str(lap), {})
    if lm is None:
        _err(errors, "validation_model.laps sin la vuelta %s" % lap)
        return None
    drain = rules.debug_drain * float(arena.level.get("debug_drain_scale", 1.0))
    margin = float(model.get("min_margin", 20.0))
    emax = rules.energy_max
    misses = int(model.get("misses_per_window", 1))
    dashes = model.get("dashes_per_window", [1, 1, 1])
    early = model.get("early_debug_s", [0, 0, 0])
    hits = entry.get("hits_per_phase", [])
    refill = float(boss.get("phase_change_refill", {}).get("energy", 0.0))
    charge = max((float(p.get("amount", 50.0)) for _, _, p in arena.chargers), default=50.0)
    detour = float(model.get("detour_s_per_charge", 1.3))
    energy = emax
    phases = []
    for p, windows in enumerate(lm.get("windows", [])):
        if p < len(hits) and sum(windows) != hits[p]:
            _err(errors, "validation_model vuelta %s fase %d: las ventanas suman %d golpes y la fase tiene %d"
                 % (lap, p + 1, sum(windows), hits[p]))
        peaks = []
        for h in windows:
            debug_s = float(lm["debug_s"][p]) + (float(early[p] if p < len(early) else 0.0) if h == 0 else 0.0)
            lasers = math.ceil(h / laser_damage) + misses
            peaks.append(debug_s * drain + int(dashes[p] if p < len(dashes) else 0) * rules.dash_cost
                         + lasers * rules.laser_cost)
        peak = max(peaks) if peaks else 0.0
        spend = sum(peaks)
        income = refill if p > 0 else 0.0
        need = max(0.0, spend - energy - income)
        charges = int(math.ceil(need / charge - EPS)) if need > 0 else 0
        energy = min(emax, energy + income + charges * charge - spend)
        if peak > emax - margin + EPS:
            _err(errors, "%s, vuelta %s, fase %d: pico de la pelea torpe %.1f con %.0f de energia (margen %.1f < %.0f)"
                 % (scenario, lap, p + 1, peak, emax, emax - peak, margin))
        phases.append({"peak": round(peak, 2), "margin": round(emax - peak, 2), "spend": round(spend, 2),
                       "charges": charges, "detour_s": round(charges * detour, 2), "end_energy": round(energy, 2)})
    return {"energy_max": emax, "debug_drain_per_s": round(drain, 3), "laser_cost": rules.laser_cost,
            "laser_damage": laser_damage, "dash_cost": rules.dash_cost, "phases": phases,
            "min_margin": round(min((ph["margin"] for ph in phases), default=0.0), 2),
            "total_spend": round(sum(ph["spend"] for ph in phases), 2),
            "total_charges": sum(ph["charges"] for ph in phases),
            "total_detour_s": round(sum(ph["detour_s"] for ph in phases), 2)}


def validate_seen_arena(level, boss, root=ROOT, upgrades=(), physics_path=None,
                        jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    arena = Arena(seen_level(level, root), boss, rules)
    T = arena.T
    report = {"boss": boss.get("id"), "reachable_cells": len(arena.reachable)}
    _basic_geometry(arena, boss, errors, report)
    _seen_telegraphs(boss, root, errors, report, rules.debug_world_scale)
    ab = boss.get("arena", {})
    model = boss.get("validation_model", {})
    laps = boss.get("laps", {})
    fps = anim_fps(boss)
    weak_r = float(load_json(os.path.join(root, "data", "weak_point.json"))["radius_px"])
    floor = [n for n in arena.lane_cells("floor") if n in arena.reachable] if "floor" in arena.lanes else []
    floor_set = set(floor)
    times = {n: _travel_times(arena, {n: 0.0}) for n in arena.reachable}
    phone_dy = float(ab.get("phone_dy_px", 58.0))
    mid_x = (float(ab.get("body", [7, 1, 6, 3])[0]) + float(ab.get("body", [7, 1, 6, 3])[2]) / 2.0) * T
    fixed = {s: [int(v) for v in ab.get("fixed_bubbles", {}).get(s, [0, 0, 0])] for s in SEEN_SIDES}
    fixed_cells = {s: [(c, fixed[s][1] - 1) for c in range(fixed[s][0], fixed[s][0] + fixed[s][2])] for s in SEEN_SIDES}
    report["seen_bubble_cells"] = {s: len([n for n in fixed_cells[s] if n in arena.reachable]) for s in SEEN_SIDES}
    for s in SEEN_SIDES:
        if not any(n in arena.reachable for n in fixed_cells[s]):
            _err(errors, "la burbuja fija %s (%s) no se alcanza desde P" % (s, fixed[s]))
    k_default = float(model.get("window_k", 2.0))

    def specs(lap, p, default):
        """[(conjunto de salida, k, estrategia)] de la fase `p` (validation_model.window_from_laps.<vuelta> o
        window_from); la estrategia debug_on cuenta el Debug ya activo al abrirse la ventana."""
        spec = model.get("window_from_laps", {}).get(str(lap), {}).get(str(p)) or \
            model.get("window_from", {}).get(str(p)) or default
        out = []
        for item in spec:
            if isinstance(item, str):
                out.append((item, k_default, ""))
            else:
                out.append((item[0], float(item[1]) if len(item) > 1 else k_default, item[2] if len(item) > 2 else ""))
        return out

    def need_for(strategy, travel):
        return _window_need_debug_on(rules, travel) if strategy == "debug_on" else _window_need(arena, travel)

    def reach_cells(core):
        """Celdas de pie (y su orientacion) desde las que el pulso y el laser alcanzan el nucleo en `core`."""
        out = []
        box = (core[0] - weak_r, core[1] - weak_r, 2 * weak_r, 2 * weak_r)
        for n in arena.reachable:
            for f in (1.0, -1.0):
                px, py = arena.phone(n, f)
                if math.hypot(px - core[0], py - core[1]) <= rules.pulse_radius + weak_r + EPS \
                        and _laser_to_rect(arena, n, f, box):
                    out.append(n)
                    break
        return out

    def best_travel(start, targets):
        tt = times.get(start, {})
        return min((tt[g] for g in targets if g in tt), default=None)

    windows_out = []
    # B. Esquivar: burbujas que caen, zonas y embestida.
    fb = boss.get("falling_bubbles", {})
    fb_warn = float(fb.get("warn_frames", 9)) / fps
    fb_px = float(fb.get("width_tiles", 1)) * T / 2.0 + rules.hitbox_w / 2.0
    sz = boss.get("seen_zones", {})
    sz_warn = float(sz.get("warn_frames", 9)) / fps
    sz_px = 0.5 * T
    gd = boss.get("ghost_dash", {})
    sil = [float(v) for v in ab.get("silhouette_px", [96.0, 96.0])]
    charge_v = float(gd.get("charge_speed_px_s", 640.0))
    pass_s = (sil[0] + rules.hitbox_w) / max(charge_v, 1.0)
    sil_top = phone_dy + sil[1] / 2.0
    dodge = {"bubble_walk_s": round(fb_px / rules.walk_speed, 3), "bubble_warn_s": round(fb_warn, 3),
             "zone_walk_s": round(sz_px / rules.walk_speed, 3), "zone_warn_s": round(sz_warn, 3),
             "charge_pass_s": round(pass_s, 3), "dash_invulnerable_s": rules.dash_invulnerable_s,
             "charge_top_px": sil_top, "jump_px": rules.jump_height}
    if fb_px / rules.walk_speed > fb_warn + EPS:
        _err(errors, "burbujas que caen: salir de la columna andando tarda %.2f s y el aviso dura %.2f"
             % (fb_px / rules.walk_speed, fb_warn))
    if sz_px / rules.walk_speed > sz_warn + EPS:
        _err(errors, "zonas «Visto»: salir de la zona andando tarda %.2f s y el aviso dura %.2f" % (sz_px / rules.walk_speed, sz_warn))
    if pass_s > rules.dash_invulnerable_s + EPS and rules.jump_height + EPS < sil_top:
        _err(errors, "embestida: tarda %.2f s en pasar por Isak (dash invulnerable %.2f s) y no se salta (%.0f px)"
             % (pass_s, rules.dash_invulnerable_s, sil_top))
    report["seen_dodge"] = dodge
    # C. Fase 1: la reaparicion.
    behind = float(gd.get("behind_tiles", 2.0)) * T
    lo_x, hi_x = T + sil[0] / 2.0, (arena.cols - 1) * T - sil[0] / 2.0
    window1 = float(boss.get("phase1", {}).get("window_s", 1.2))
    core_cache = {}
    phase1 = {}
    for lap, entry in sorted(laps.items()):
        sides = [-1.0] + ([1.0] if int(entry.get("front_every", 0)) > 0 else [])
        for name, kk, strat in specs(lap, 1, [["floor", 2.0, "debug_on"], ["any", 1.0, "debug_on"]]):
            starts = floor if name == "floor" else sorted(arena.reachable)
            worst = (0.0, None)
            for n in starts:
                fx, fy = arena.feet(n)
                for face in (1.0, -1.0):
                    for side in sides:
                        x = fx + side * face * behind
                        if not lo_x <= x <= hi_x:
                            x = fx - side * face * behind
                        core = (x, fy - phone_dy)
                        key = (round(core[0], 1), round(core[1], 1))
                        if key not in core_cache:
                            core_cache[key] = reach_cells(core)
                        t = best_travel(n, core_cache[key])
                        if t is None:
                            _err(errors, "vuelta %s, fase 1: desde %s la reaparicion en (%g, %g) no queda a tiro de pulso "
                                         "y laser" % (lap, list(n), core[0], core[1]))
                            continue
                        if t > worst[0]:
                            worst = (t, n)
            need = kk * need_for(strat, worst[0])
            if window1 + EPS < need:
                _err(errors, "vuelta %s, fase 1: la ventana dura %.2f s del mundo y desde '%s' (%s) hacen falta %.2f "
                             "(k = %g x (recorrido %.2f s + poses%s))" % (lap, window1, name, list(worst[1] or ()), need,
                                                                         kk, worst[0], "" if strat else " + Debug"))
            windows_out.append({"lap": lap, "phase": 1, "from": name, "k": kk, "strategy": strat or "debug",
                                "window_s": window1, "travel_s": round(worst[0], 3), "need_s": round(need, 3)})
        phase1[lap] = {"sides": ["detras" if s < 0 else "delante" for s in sides]}
    report["seen_phase1"] = {"behind_px": behind, "laps": phase1, "core_spots": len(core_cache)}
    # D. Fase 2: escudo, Stickers y ventana en el suelo.
    body = [float(v) for v in ab.get("body", [7, 1, 6, 3])]
    margin_px = float(ab.get("shield_margin_px", 24.0))
    shield = (body[0] * T - margin_px, body[1] * T - margin_px, body[2] * T + 2 * margin_px, body[3] * T + 2 * margin_px)

    def pulse_reaches(n, rect):
        return any(_pulse_to_rect(arena, n, f, rect) for f in (1.0, -1.0))

    shield_cells = sorted(n for n in arena.reachable if pulse_reaches(n, shield))
    on_bubbles = [n for n in shield_cells if any(n in fixed_cells[s] for s in SEEN_SIDES)]
    from_floor = [n for n in shield_cells if n in floor_set]
    if not on_bubbles:
        _err(errors, "fase 2: el escudo no queda a tiro de pulso (%g px) desde ninguna burbuja fija" % rules.pulse_radius)
    if from_floor:
        _err(errors, "fase 2: el escudo se alcanza con el pulso desde el suelo (%s): no haria falta subir" % list(from_floor[0]))
    p2 = boss.get("phase2", {})
    floor_row = int(ab.get("floor_row", 9))
    sticker = load_json(os.path.join(root, "data", "enemies", "sticker.json"))
    sw, sh = [float(v) for v in sticker.get("body_size", [40.0, 40.0])]
    batch = int(p2.get("stickers_per_batch", 3))
    stick_rects = [((float(c) + 0.5) * T - sw / 2.0, (floor_row + 1) * T - sh, sw, sh)
                   for c in ab.get("sticker_cols", [])[:batch]]
    # Cada Sticker de la tanda, a tiro de pulso desde alguna celda del suelo (persiguen a Isak: se le acercan).
    clean_cells = sorted({n for n in floor for r in stick_rects if pulse_reaches(n, r)})
    if not stick_rects:
        _err(errors, "fase 2: sin columnas de Stickers (sticker_cols)")
    for c, r in zip(ab.get("sticker_cols", []), stick_rects):
        if not any(pulse_reaches(n, r) for n in floor):
            _err(errors, "fase 2: el Sticker de la columna %s no queda a tiro de pulso desde el suelo" % c)
    interval = float(p2.get("sticker_interval_s", 6.0))
    climb = min((times[a][b] for a in clean_cells for b in on_bubbles if b in times.get(a, {})), default=None)
    layers = max([int(e.get("shield_layers", 1)) for e in laps.values()] or [1])
    pulse_cycle = len(stick_rects) * rules.pulse_pose_s + layers * rules.pulse_pose_s
    if climb is None:
        if clean_cells and on_bubbles:
            _err(errors, "fase 2: de donde se limpia el suelo no se llega a una burbuja junto al escudo")
    elif climb + pulse_cycle > interval + EPS:
        _err(errors, "fase 2: entre tandas de Stickers hay %.2f s y desinflarlos, subir y pulsar el escudo lleva %.2f"
             % (interval, climb + pulse_cycle))
    fcore = tuple(float(v) for v in ab.get("floor_core_px", [640, 582]))
    floor_reach = reach_cells(fcore)
    if not floor_reach:
        _err(errors, "fase 2: el punto debil en el suelo (%g, %g) no se alcanza con pulso y laser" % fcore)
    window2 = float(p2.get("window_s", 4.0))
    for lap in sorted(laps):
        for name, kk, strat in specs(lap, 2, [["shield", 2.0, "debug_on"], ["shield", 1.0]]):
            starts = on_bubbles if name == "shield" else shield_cells
            worst = 0.0
            for n in starts:
                t = best_travel(n, floor_reach)
                if t is None:
                    _err(errors, "vuelta %s, fase 2: desde %s no se llega a donde el punto debil del suelo se alcanza"
                         % (lap, list(n)))
                    continue
                worst = max(worst, t)
            need = kk * need_for(strat, worst)
            if window2 + EPS < need:
                _err(errors, "vuelta %s, fase 2: la ventana dura %.2f s del mundo y desde '%s' hacen falta %.2f (k = %g x "
                             "(recorrido %.2f s + poses%s))" % (lap, window2, name, need, kk, worst,
                                                                "" if strat else " + Debug"))
            windows_out.append({"lap": lap, "phase": 2, "from": name, "k": kk, "strategy": strat or "debug",
                                "window_s": window2, "travel_s": round(worst, 3), "need_s": round(need, 3)})
    report["seen_phase2"] = {"shield_px": [round(v, 1) for v in shield], "shield_cells": [list(n) for n in on_bubbles],
                             "floor_cells": len(from_floor), "clean_cells": [list(n) for n in clean_cells],
                             "climb_s": None if climb is None else round(climb, 3), "sticker_interval_s": interval,
                             "pulse_cycle_s": round(pulse_cycle, 3), "shield_layers": layers,
                             "core_cells": len(floor_reach)}
    # E. Fase 3: «escribiendo…» y el aturdido.
    p3 = boss.get("phase3", {})
    tr = [float(v) * T for v in ab.get("typing_rect", [7, 6, 6, 2])]
    typing_cells = sorted(n for n in arena.reachable if any(_pulse_to_rect(arena, n, f, tr) for f in (1.0, -1.0)))
    typing_floor = [n for n in typing_cells if n in floor_set]
    typing_bubble = [n for n in typing_cells if any(n in fixed_cells[s] for s in SEEN_SIDES)]
    if not typing_floor:
        _err(errors, "fase 3: el «escribiendo…» no queda a tiro de pulso desde el suelo")
    stun = {s: tuple(float(v) for v in ab.get("stunned_core_px", {}).get(s, [0, 0])) for s in SEEN_SIDES}
    stun_reach = {s: reach_cells(stun[s]) for s in SEEN_SIDES}
    for s in SEEN_SIDES:
        if not stun_reach[s]:
            _err(errors, "fase 3: el punto debil aturdido %s (%g, %g) no se alcanza con pulso y laser" % ((s,) + stun[s]))
    window3 = float(p3.get("window_s", 3.0))
    for lap in sorted(laps):
        for name, kk, strat in specs(lap, 3, [["typing_bubble", 2.0], ["typing", 1.0, "debug_on"]]):
            starts = typing_bubble if name == "typing_bubble" else typing_floor if name == "typing_floor" else typing_cells
            if not starts:
                _err(errors, "vuelta %s, fase 3: sin celdas de salida '%s'" % (lap, name))
                continue
            worst = (0.0, None)
            for n in starts:
                side = "left" if arena.feet(n)[0] < mid_x else "right"
                t = best_travel(n, stun_reach[side])
                if t is None:
                    _err(errors, "vuelta %s, fase 3: desde %s no se llega a donde el punto debil aturdido se alcanza"
                         % (lap, list(n)))
                    continue
                if t > worst[0]:
                    worst = (t, n)
            need = kk * need_for(strat, worst[0])
            if window3 + EPS < need:
                _err(errors, "vuelta %s, fase 3: la ventana dura %.2f s del mundo y desde '%s' (%s) hacen falta %.2f "
                             "(k = %g x (recorrido %.2f s + poses%s))" % (lap, window3, name, list(worst[1] or ()), need,
                                                                         kk, worst[0], "" if strat else " + Debug"))
            windows_out.append({"lap": lap, "phase": 3, "from": name, "k": kk, "strategy": strat or "debug",
                                "window_s": window3, "travel_s": round(worst[0], 3), "need_s": round(need, 3)})
    if level.get("abilities_available", {}).get("shockwave", False):
        _err(errors, "la arena no usa Agitar (retirado el 2026-10-28): quita abilities_available.shockwave")
    report["seen_phase3"] = {"typing_floor_cells": len(typing_floor), "typing_bubble_cells": len(typing_bubble),
                             "stun_cells": {s: len(v) for s, v in stun_reach.items()},
                             "message_freeze_s": float(p3.get("message_freeze_s", 2.5))}
    windows_out.sort(key=lambda w: (w["lap"], w["phase"], -w["k"]))
    report["seen_windows"] = windows_out
    # F. Marca.
    misses = int(model.get("misses_per_window", 1))
    mark_out = {}
    for lap, entry in sorted(laps.items()):
        mark = float(entry.get("mark_duration_s", 0.0))
        cap = int(entry.get("mark_hits", 0))
        lm = model.get("laps", {}).get(str(lap), {})
        worst = max((h for ws in lm.get("windows", []) for h in ws), default=0)
        if worst > 1:
            _err(errors, "vuelta %s: la pelea torpe pide %d golpes en una ventana y cada ventana se cierra con su golpe"
                 % (lap, worst))
        if cap <= 0:
            _err(errors, "vuelta %s: mark_hits debe ser >= 1 (un golpe por marca)" % lap)
        need = min(worst, 1) + misses
        shots = mark_shots(rules, mark)
        if shots < need:
            _err(errors, "vuelta %s: en la marca de %.2f s caben %d laser(es) y la peor ventana torpe pide %d "
                         "(%d golpe(s) + %d fallado(s))" % (lap, mark, shots, need, min(worst, 1), misses))
        scale = max(rules.debug_world_scale, EPS)
        mark_out[lap] = {"mark_s": mark, "real_with_debug_s": round(mark / scale, 3), "shots": shots,
                         "shots_with_debug": mark_shots(rules, mark / scale), "need": need}
    report["mark"] = mark_out
    # G. Energia.
    check_energy(arena, boss, rules, list(upgrades), errors, report, root, lap_fn=energy_lap_seen)
    charge = max((float(pp.get("amount", 50.0)) for _, _, pp in arena.chargers), default=50.0)
    respawn = float(boss.get("respawn_min_energy", 0.0))
    for lap, scen in sorted(report["energy"].items()):
        for name, e in scen.items():
            for p, ph in enumerate(e["phases"]):
                if ph["peak"] > respawn + charge + EPS:
                    _err(errors, "%s, vuelta %s, fase %d: el pico torpe %.1f supera lo que hay al reaparecer (%.0f) mas "
                                 "una carga (%.0f)" % (name, lap, p + 1, ph["peak"], respawn, charge))
    # H. Cargadores.
    level_cd = sorted({float(pp.get("cooldown_s", 0.0)) for _, _, pp in arena.chargers})
    p1 = boss.get("phase1", {})
    gap1 = float(p1.get("attack_gap_s", 1.5))
    dur = {"ghost_dash": float(gd.get("vanish_s", 0.5)) + float(gd.get("hidden_s", 1.0))
           + float(gd.get("warn_frames", 9)) / fps + float(gd.get("return_s", 0.6)),
           "falling_bubbles": fb_warn + float(fb.get("fall_s", 0.5)),
           "seen_zones": sz_warn + float(sz.get("active_s", 3.0))}
    attacks1 = p1.get("attacks", [])
    dashes1 = max(sum(1 for a in attacks1 if a == "ghost_dash"), 1)
    cycle1 = (sum(dur.get(a, 0.0) for a in attacks1) + gap1 * len(attacks1)) / dashes1
    charger_out = {}
    for lap, entry in sorted(laps.items()):
        cd = float(entry.get("charger_cooldown_s", level_cd[0] if level_cd else 0.0))
        cycle3 = float(p3.get("dots", 3)) * float(entry.get("dot_interval_s", 1.5)) + float(p3.get("typing_gap_s", 2.0))
        cycles = [cycle1, interval, cycle3]
        shortest = min(cycles)
        if cd > CHARGER_ROTATION * shortest + EPS:
            _err(errors, "vuelta %s: los cargadores se enfrian %.1f s y entre ventanas hay %.2f s (alternando %d "
                         "cargadores no hay uno listo en cada ventana)" % (lap, cd, shortest, CHARGER_ROTATION))
        windows = model.get("laps", {}).get(str(lap), {}).get("windows", [])
        for name, e in report["energy"].get(lap, {}).items():
            for p, ph in enumerate(e["phases"]):
                cap = len(arena.chargers) * (len(windows[p]) if p < len(windows) else 0)
                if ph["charges"] > cap:
                    _err(errors, "%s, vuelta %s, fase %d: %d cargas y solo hay %d (cargadores x ventanas)"
                         % (name, lap, p + 1, ph["charges"], cap))
        charger_out[lap] = {"cooldown_s": cd, "cycles_s": [round(c, 2) for c in cycles]}
    if laps and level_cd and abs(level_cd[0] - float(laps.get("1", {}).get("charger_cooldown_s", level_cd[0]))) > EPS:
        _err(errors, "los cargadores del nivel se enfrian %g s y Caché pide %g" % (level_cd[0],
                                                                                float(laps["1"]["charger_cooldown_s"])))
    report["seen_chargers"] = {"count": len(arena.chargers), "level_cooldown_s": level_cd, "laps": charger_out,
                               "debug_drain_scale": float(level.get("debug_drain_scale", 1.0))}
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


# --- El Vendedor (Mundo 5; paso 17 de docs/propuesta-mundo-5.md, §7.2) ---
#
# Valores de juego: data/bosses/vendor.json (arena, giro, plataformas con precio, cajas, oferta, laps y
# validation_model), data/levels/5-boss.json (estantes, cargadores, debug_drain_scale y debug_world_scale),
# data/economy.json (boss_tokens), data/isak_abilities.json (combo, compress), data/enemies/offer_sign.json (tiron)
# y los de Rules (fisica, pulso, laser, Debug, dash y mejoras). La maquina es '.' en el grid (la pone solida el
# jefe): aqui se dibuja '#' por fase (vendor_level) y la ranura, la persiana del escaparate y las plataformas con
# precio / vitrinas se anaden por fase. Recorridos: Dijkstra por tiempo (travel_s de validate_level). Lados: la
# maquina mira al lado de Isak (s) y el «Cancelar» esta en la espalda (-s). Reglas:
#   A. Basicas (_basic_geometry, con la geometria de la fase 1): pantalla, carril del suelo y cargadores a <=
#      arena.charger_max_tiles alcanzables desde P (los de detras, por el techo de la maquina).
#   B. Avisos de 6-12 cuadros a arena.anim_fps (giro, brazo que barre y monedas) y la mecha de la bomba y cada
#      segundo de la cuenta >= 6 cuadros; con el Debug duran 1 / debug_world_scale mas (escala <= 1). De la columna
#      de una moneda se sale andando en su aviso.
#   C. Fase 1 por acceso y lado: cada par (a, b) / (c, d) tiene UNA plataforma buena (laps.<n>.traps); su etiqueta
#      queda a tiro de pulso desde una celda de pie de su lado; de pagarla a estar en el techo de la maquina cabe
#      k_life veces en life_s; desde el borde de detras del techo hasta donde el pulso y el laser alcanzan el
#      «Cancelar» cabe k veces en turn_s con el Debug ya activo (se enciende en el techo: debug_on). Sin las
#      plataformas no se llega detras (el techo no se alcanza desde el estante ni desde el suelo).
#   D. Fase 2 por acceso y tanda: un ticket por tanda; se abre (pulso de cara) desde una celda de pie de su lado;
#      la boca de la bandeja de ese lado no la tapa otra caja que no explote (las bombas explotan a fuse_s); desde
#      la celda que abre: a la boca, Comprimir, el tunel comprimido, a donde se alcanza el «Cancelar» y Debug +
#      poses cabe k veces en refund_s + turn_s (procesando no se gira; al acabar, Isak ya esta detras y el giro
#      tarda turn_s). El camino por encima con dos bombas aturdidas no se modela (es la alternativa).
#   E. Fase 3 por acceso y lado: con la ranura cerrada y el escaparate entero no se llega detras (anti-redundancia);
#      la EMBESTIDA desde la vitrina de delante (ram_info de world5_model: salto, dash aereo y diagonal) alcanza el
#      escaparate con su onda y aterriza en el techo; el FILO desde el estante de delante (_filo_sweeps: salto
#      comprimido y Filo) entra en la ranura con la caja comprimida dentro de su alto y sale por detras; cada camino,
#      desde la peor celda del suelo de delante (andar alejandose de la bandeja cuesta lo del tiron: run x
#      away_min_mult - drift_cap), cabe k veces en la cuenta (countdown_s) con el Debug despues del combo (los
#      combos no van con el Debug). Detras la deriva va hacia la maquina: se puede estar quieto.
#   F. Marca (mark_duration_s, sin el Debug: caso peor): caben los laseres de la peor ventana torpe; un golpe por
#      marca (mark_hits >= 1) y uno por ventana.
#   G. Energia torpe por acceso (base, tope del acceso y todo al maximo; energy_lap_vendor: Debug, dashes, combos de
#      la fase 3 y laseres por ventana): pico <= maximo - min_margin y <= respawn_min_energy + una carga.
#   H. Fichas: start >= coste x (ventanas torpes de la fase 1 + trap_payments_per_phase): el «te fio» es la red,
#      nunca el plan. Cargadores: el enfriamiento del acceso cabe en CHARGER_ROTATION ciclos y las cargas de cada
#      fase <= cargadores x ventanas.

VENDOR_PAIRS = {-1: ("a", "b"), 1: ("c", "d")}


def vendor_level(level, boss, phase, facing=-1, slot_open=False, shutter=True, good=("a", "d"), combos=True,
                 start_side=-1):
    """Geometria de la fase `phase` para el modelo: la maquina '#' (la ranura abierta si slot_open), las
    plataformas buenas de la fase 1 (good) o las vitrinas de la fase 3 como '-' en su fila y, en la fase 3, la
    persiana del escaparate (objeto shutter de pared) en la columna de la espalda (la maquina mira a `facing`).
    start_side 1: la P de servicio pasa a su simetrica al otro lado de la maquina (la del nivel esta delante a
    la izquierda), para medir desde la derecha."""
    ab = boss.get("arena", {})
    mc, mr, mw, mh = [int(v) for v in ab.get("machine", [8, 5, 4, 5])]
    g = copy.deepcopy(level)
    grid = [list(row) for row in g["grid"]]
    if start_side > 0:
        pr, pc = next((r, c) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch == "P")
        grid[pr][pc] = "."
        grid[pr][len(grid[pr]) - 1 - pc] = "P"
    slot0 = int(ab.get("slot_row", 7))
    slot_rows = range(slot0, slot0 + max(int(ab.get("slot_rows", 1)), 1))
    for r in range(mr, mr + mh):
        for c in range(mc, mc + mw):
            grid[r][c] = "." if slot_open and r in slot_rows else "#"
    names = list(good) if phase == 1 else list(ab.get("showcase", {}).get("showcases", ["b", "c"])) if phase == 3 else []
    for name in names:
        c, r, w = [int(v) for v in ab.get("platforms", {}).get(name, [0, 0, 0])]
        for x in range(c, c + w):
            if grid[r][x] == ".":
                grid[r][x] = "-"
    g["grid"] = ["".join(row) for row in grid]
    g["objects"] = [o for o in g.get("objects", []) if o.get("type") != "vendor"]
    if phase == 3 and shutter:
        length = int(ab.get("showcase", {}).get("length_tiles", 3))
        x = mc + mw - 1 if facing < 0 else mc
        g["objects"].append({"type": "shutter", "x": x, "y": mr - length,
                             "params": {"id": "escaparate", "length_tiles": length, "orientation": "wall"}})
    if not combos:
        g["abilities_available"] = dict(g.get("abilities_available", {}), combo=False)
    return g


def energy_lap_vendor(arena, boss, lap, rules, laser_damage, errors, scenario, root):
    """Pelea torpe de El Vendedor por fase (validation_model): ventanas con sus golpes, Debug por ventana (debug_s,
    mas early_debug_s en la ventana perdida) al gasto de la arena, dashes, combos (fase 3: la Embestida o el Filo,
    combo.energy_cost) y un laser fallado. Sin contar la energia de las cajas buenas: solo cargadores y el relleno
    del cambio de fase."""
    model = boss.get("validation_model", {})
    lm = model.get("laps", {}).get(str(lap))
    entry = boss.get("laps", {}).get(str(lap), {})
    if lm is None:
        _err(errors, "validation_model.laps sin la vuelta %s" % lap)
        return None
    combo_cost = float(load_json(os.path.join(root, "data", "isak_abilities.json")).get("combo", {}).get("energy_cost", 15.0))
    drain = rules.debug_drain * float(arena.level.get("debug_drain_scale", 1.0))
    margin = float(model.get("min_margin", 20.0))
    emax = rules.energy_max
    misses = int(model.get("misses_per_window", 1))
    dashes = model.get("dashes_per_window", [1, 1, 1])
    combos = model.get("combos_per_window", [0, 0, 1])
    early = model.get("early_debug_s", [0, 0, 0])
    hits = entry.get("hits_per_phase", [])
    refill = float(boss.get("phase_change_refill", {}).get("energy", 0.0))
    charge = max((float(p.get("amount", 50.0)) for _, _, p in arena.chargers), default=50.0)
    detour = float(model.get("detour_s_per_charge", 1.3))
    energy = emax
    phases = []
    for p, windows in enumerate(lm.get("windows", [])):
        if p < len(hits) and sum(windows) != hits[p]:
            _err(errors, "validation_model vuelta %s fase %d: las ventanas suman %d golpes y la fase tiene %d"
                 % (lap, p + 1, sum(windows), hits[p]))
        peaks = []
        for h in windows:
            debug_s = float(lm["debug_s"][p]) + (float(early[p] if p < len(early) else 0.0) if h == 0 else 0.0)
            lasers = math.ceil(h / laser_damage) + misses
            peaks.append(debug_s * drain + int(dashes[p] if p < len(dashes) else 0) * rules.dash_cost
                         + int(combos[p] if p < len(combos) else 0) * combo_cost + lasers * rules.laser_cost)
        peak = max(peaks) if peaks else 0.0
        spend = sum(peaks)
        income = refill if p > 0 else 0.0
        need = max(0.0, spend - energy - income)
        charges = int(math.ceil(need / charge - EPS)) if need > 0 else 0
        energy = min(emax, energy + income + charges * charge - spend)
        if peak > emax - margin + EPS:
            _err(errors, "%s, vuelta %s, fase %d: pico de la pelea torpe %.1f con %.0f de energia (margen %.1f < %.0f)"
                 % (scenario, lap, p + 1, peak, emax, emax - peak, margin))
        phases.append({"peak": round(peak, 2), "margin": round(emax - peak, 2), "spend": round(spend, 2),
                       "charges": charges, "detour_s": round(charges * detour, 2), "end_energy": round(energy, 2)})
    return {"energy_max": emax, "debug_drain_per_s": round(drain, 3), "laser_cost": rules.laser_cost,
            "laser_damage": laser_damage, "dash_cost": rules.dash_cost, "combo_cost": combo_cost, "phases": phases,
            "min_margin": round(min((ph["margin"] for ph in phases), default=0.0), 2),
            "total_spend": round(sum(ph["spend"] for ph in phases), 2),
            "total_charges": sum(ph["charges"] for ph in phases),
            "total_detour_s": round(sum(ph["detour_s"] for ph in phases), 2)}


def validate_vendor_arena(level, boss, root=ROOT, upgrades=(), physics_path=None,
                          jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    ab = boss.get("arena", {})
    model = boss.get("validation_model", {})
    laps = boss.get("laps", {})
    fps = anim_fps(boss)
    T = float(level["tile_size"])
    mc, mr, mw, mh = [int(v) for v in ab.get("machine", [8, 5, 4, 5])]
    mx0, mx1 = mc * T, (mc + mw) * T
    floor_row = int(ab.get("floor_row", 9))
    floor_y = (floor_row + 1) * T
    weak_r = float(load_json(os.path.join(root, "data", "weak_point.json"))["radius_px"])
    core_r = weak_r - float(ab.get("core_inset_px", 8.0))
    core_dy = float(ab.get("core_dy_px", 58.0))
    k_default = float(model.get("window_k", 2.0))
    k_phase = {int(p): float(v) for p, v in model.get("window_k_by_phase", {}).items()}
    k_life = float(model.get("life_k", k_default))
    abilities = load_json(os.path.join(root, "data", "isak_abilities.json"))
    compress = abilities.get("compress", {})
    comp_w, comp_h = float(compress.get("width_px", 32.0)), float(compress.get("height_px", 40.0))
    comp_walk = float(compress.get("walk_speed_px_s", 160.0))
    squash = float(compress.get("squash_s", 0.15))
    field = load_json(os.path.join(root, "data", "enemies", "offer_sign.json")).get("field", {})
    pull_run = rules.run_speed * float(field.get("away_min_mult", 0.45)) - float(field.get("drift_cap_px_s", 90.0))

    def side_of(node):
        x = (node[0] + 0.5) * T
        return -1 if x < mx0 else 1 if x > mx1 else 0

    def core_point(facing):
        return (mx1 + core_r if facing < 0 else mx0 - core_r, floor_y - core_dy)

    report = {"boss": boss.get("id")}
    # A. Geometria basica (fase 1 de Caché: por el techo se alcanzan los cargadores de detras).
    traps1 = laps.get("1", {}).get("traps", ["b", "c"])
    good1 = [n for pair in VENDOR_PAIRS.values() for n in pair if n not in traps1]
    base = Arena(vendor_level(level, boss, 1, good=good1), boss, rules)
    report["reachable_cells"] = len(base.reachable)
    _basic_geometry(base, boss, errors, report)
    # B. Avisos.
    lo, hi = TELEGRAPH_FRAMES
    tele = [("giro", boss.get("turn", {}).get("warn_frames")),
            ("brazo que barre", boss.get("arm_sweep", {}).get("warn_frames")),
            ("monedas", boss.get("coins", {}).get("warn_frames"))]
    tele_out = []
    for name, frames in tele:
        if not isinstance(frames, (int, float)) or not lo - EPS <= frames <= hi + EPS:
            _err(errors, "aviso de '%s': %s cuadros a %g fps (deben ser de %d a %d)" % (name, frames, fps, lo, hi))
            continue
        tele_out.append((name, "%g cuadros (%.2f s)" % (frames, frames / fps)))
    fuse = float(boss.get("boxes", {}).get("fuse_s", 2.5))
    if fuse * fps + EPS < lo:
        _err(errors, "la mecha de la bomba dura %.2f s (%.1f cuadros < %d)" % (fuse, fuse * fps, lo))
    tele_out.append(("mecha de la bomba", "%.1f cuadros (%.2f s)" % (fuse * fps, fuse)))
    tele_out.append(("cada segundo de la cuenta", "%g cuadros (1 s)" % fps))
    if not 0.0 < rules.debug_world_scale <= 1.0 + EPS:
        _err(errors, "con el Debug el mundo va a x%g: los avisos durarian menos que sin el Debug" % rules.debug_world_scale)
    report["telegraphs"] = tele_out
    report["debug_world_scale"] = round(rules.debug_world_scale, 3)
    coin_warn = float(boss.get("coins", {}).get("warn_frames", 9)) / fps
    coin_walk = (T / 2.0 + rules.hitbox_w / 2.0) / rules.walk_speed
    if coin_walk > coin_warn + EPS:
        _err(errors, "monedas: salir de la columna andando tarda %.2f s y el aviso dura %.2f" % (coin_walk, coin_warn))
    report["vendor_dodge"] = {"coin_walk_s": round(coin_walk, 3), "coin_warn_s": round(coin_warn, 3)}

    def reach_cells(arena, core, side):
        """Celdas de pie del lado `side` desde las que el pulso y el laser alcanzan el «Cancelar» en `core`."""
        out = []
        box = (core[0] - weak_r, core[1] - weak_r, 2 * weak_r, 2 * weak_r)
        for n in arena.reachable:
            if is_pinched_node(n) or side_of(n) != side:
                continue
            for f in (1.0, -1.0):
                px, py = arena.phone(n, f)
                if math.hypot(px - core[0], py - core[1]) <= rules.pulse_radius + weak_r + EPS \
                        and _laser_to_rect(arena, n, f, box):
                    out.append(n)
                    break
        return out

    def best(tt, targets):
        return min((tt[g] for g in targets if g in tt), default=None)

    windows_out = []
    # C. Fase 1.
    p1_out = {}
    life = float(boss.get("priced_platforms", {}).get("life_s", 6.0))
    label_px = [float(v) for v in ab.get("label_px", [56.0, 32.0])]
    thick = 16.0
    k1 = k_phase.get(1, k_default)
    for lap, entry in sorted(laps.items()):
        traps = entry.get("traps", ["b", "c"])
        good = []
        for s, pair in sorted(VENDOR_PAIRS.items()):
            ok = [n for n in pair if n not in traps]
            if len(ok) != 1:
                _err(errors, "vuelta %s, fase 1: el par %s debe tener una plataforma buena y una trampa (trampas %s)"
                     % (lap, "/".join(pair), traps))
            good.extend(ok[:1])
        if len(good) != 2:
            continue
        arena1 = Arena(vendor_level(level, boss, 1, good=good), boss, rules)
        none = Arena(vendor_level(level, boss, 1, good=()), boss, rules)
        lap_out = {}
        for s, pair in sorted(VENDOR_PAIRS.items()):
            name = [n for n in pair if n in good][0]
            c, r, w = [int(v) for v in ab["platforms"][name]]
            plat_cells = [(x, r - 1) for x in range(c, c + w) if (x, r - 1) in arena1.reachable]
            if not plat_cells:
                _err(errors, "vuelta %s, fase 1: no se sube a la plataforma %s" % (lap, name))
                continue
            label = ((c + w / 2.0) * T - label_px[0] / 2.0, r * T + 4.0, label_px[0], label_px[1])
            pay = sorted(n for n in arena1.reachable if not is_pinched_node(n) and side_of(n) == s
                         and n not in plat_cells and any(_pulse_to_rect(arena1, n, f, label) for f in (1.0, -1.0)))
            if not pay:
                _err(errors, "vuelta %s, fase 1: la etiqueta de %s no queda a tiro de pulso desde su lado" % (lap, name))
                continue
            roof = [(x, mr - 1) for x in range(mc, mc + mw) if (x, mr - 1) in arena1.reachable]
            if not roof:
                _err(errors, "vuelta %s, fase 1: desde la plataforma %s no se llega al techo de la maquina" % (lap, name))
                continue
            back_roof = [n for n in roof if n[0] == (mc + mw - 1 if s < 0 else mc)]
            targets = reach_cells(arena1, core_point(s), -s)
            if not targets:
                _err(errors, "vuelta %s, fase 1: el «Cancelar» de la espalda no se alcanza con pulso y laser" % lap)
                continue
            # De pagar a estar en el techo (la plataforma solo hace falta hasta el techo).
            t_life = None
            for n in pay:
                tt = _vendor_times(arena1, {n: 0.0})
                t_plat = best(tt, plat_cells)
                if t_plat is None:
                    continue
                t_roof = min((best(_vendor_times(arena1, {pc: 0.0}), roof) or 1e9) for pc in plat_cells)
                t = rules.pulse_pose_s + t_plat + t_roof
                t_life = t if t_life is None else min(t_life, t)
            if t_life is None or k_life * t_life > life + EPS:
                _err(errors, "vuelta %s, fase 1: la plataforma %s dura %.1f s y de pagarla al techo hacen falta %s (k = %g)"
                     % (lap, name, life, "?" if t_life is None else "%.2f" % (k_life * t_life), k_life))
            # Ventana: del borde de detras del techo al «Cancelar», con el Debug ya activo.
            worst = 0.0
            for n in back_roof or roof:
                t = best(_vendor_times(arena1, {n: 0.0}), targets)
                if t is None:
                    _err(errors, "vuelta %s, fase 1: desde el techo %s no se baja a donde se alcanza el «Cancelar»"
                         % (lap, list(n)))
                    continue
                worst = max(worst, t)
            turn = float(entry.get("turn_s", 1.2)) + float(boss.get("turn", {}).get("anim_s", 0.0))
            need = k1 * _window_need_debug_on(rules, worst)
            if turn + EPS < need:
                _err(errors, "vuelta %s, fase 1: el giro tarda %.2f s del mundo y desde el techo hacen falta %.2f (k = %g x "
                             "(recorrido %.2f s + poses))" % (lap, turn, need, k1, worst))
            windows_out.append({"lap": lap, "phase": 1, "from": "techo (%s)" % ("izq" if s < 0 else "der"), "k": k1,
                                "strategy": "debug_on", "window_s": turn, "travel_s": round(worst, 3),
                                "need_s": round(need, 3)})
            lap_out["izq" if s < 0 else "der"] = {"platform": name, "pay_cells": len(pay),
                                                  "pay_to_roof_s": None if t_life is None else round(t_life, 3),
                                                  "core_cells": len(targets)}
        if any(side_of(n) == 1 for n in none.reachable):
            _err(errors, "vuelta %s, fase 1: sin las plataformas con precio se llega detras de la maquina" % lap)
        p1_out[lap] = {"good": good, "traps": traps, "life_s": life, "sides": lap_out}
    report["vendor_phase1"] = p1_out
    # D. Fase 2 (sin plataformas: cada lado se mide desde su propia P de servicio).
    arena2s = {sd: Arena(vendor_level(level, boss, 2, start_side=sd), boss, rules) for sd in (-1, 1)}
    bx = boss.get("boxes", {})
    refund = float(bx.get("refund_s", 4.0))
    clear = float(bx.get("clear_s", 0.6))
    k2 = k_phase.get(2, k_default)
    tunnel_s = squash + (mw + 1) * T / max(comp_walk, 1.0)
    p2_out = []
    for i, batch in enumerate(bx.get("batches", [])):
        tickets = [b for b in batch if b[2] == "ticket"]
        if len(tickets) != 1:
            _err(errors, "fase 2, tanda %d: debe llevar un ticket de devolucion (lleva %d)" % (i + 1, len(tickets)))
            continue
        tc, tsurf = int(tickets[0][0]), int(tickets[0][1])
        cell = (tc, tsurf - 1)
        s = side_of(cell)
        if s == 0:
            _err(errors, "fase 2, tanda %d: el ticket cae sobre la maquina" % (i + 1))
            continue
        arena2 = arena2s[s]
        box = (tc * T + 8.0, (tsurf - 1) * T + 8.0, T - 16.0, T - 8.0)
        openers = sorted(n for n in arena2.reachable if not is_pinched_node(n) and side_of(n) == s and n != cell
                         and any(_pulse_to_rect(arena2, n, f, box) for f in (1.0, -1.0)))
        if not openers:
            _err(errors, "fase 2, tanda %d: el ticket de (%d, %d) no se abre con el pulso desde su lado" % (i + 1, tc, tsurf))
            continue
        mouth = (mc - 1 if s < 0 else mc + mw, floor_row)
        out_mouth = (mc + mw if s < 0 else mc - 1, floor_row)
        wait = 0.0
        for b in batch:
            if (int(b[0]), int(b[1]) - 1) in (mouth, out_mouth) and int(b[1]) - 1 == floor_row:
                if b[2] == "ticket":
                    wait = max(wait, clear)
                elif b[2] != "bomb":
                    _err(errors, "fase 2, tanda %d: una caja %s tapa la boca de la bandeja en la columna %d"
                         % (i + 1, b[2], int(b[0])))
        for lap, entry in sorted(laps.items()):
            back = arena2s[-s]
            targets = reach_cells(back, core_point(s), -s)
            t_back = best(_vendor_times(back, {out_mouth: 0.0}), targets)
            t_in = min((best(_vendor_times(arena2, {n: 0.0}), [mouth]) or 1e9) for n in openers)
            if t_back is None or t_in >= 1e9:
                _err(errors, "vuelta %s, fase 2, tanda %d: no hay camino del ticket a la espalda por la bandeja" % (lap, i + 1))
                continue
            travel = rules.pulse_pose_s + t_in + wait + tunnel_s + t_back
            window = refund + float(entry.get("turn_s", 1.2))
            need = k2 * _window_need(back, travel)
            if window + EPS < need:
                _err(errors, "vuelta %s, fase 2, tanda %d: procesando + giro dan %.2f s del mundo y por la bandeja hacen "
                             "falta %.2f (k = %g x (recorrido %.2f s + Debug + poses))" % (lap, i + 1, window, need, k2,
                                                                                         travel))
            windows_out.append({"lap": lap, "phase": 2, "from": "ticket %d (%d, %d)" % (i + 1, tc, tsurf), "k": k2,
                                "strategy": "debug", "window_s": window, "travel_s": round(travel, 3),
                                "need_s": round(need, 3)})
        p2_out.append({"batch": i + 1, "ticket": [tc, tsurf], "side": "izq" if s < 0 else "der",
                       "openers": len(openers), "mouth_wait_s": wait})
    report["vendor_phase2"] = {"tunnel_s": round(tunnel_s, 3), "refund_s": refund, "batches": p2_out}
    # E. Fase 3.
    import world5_model as w5m  # noqa: E402
    from world3_model import Pinched  # noqa: E402
    k3 = k_phase.get(3, k_default)
    slot0 = int(ab.get("slot_row", 7))
    slot_h = max(int(ab.get("slot_rows", 1)), 1) * T
    slot = (mx0, slot0 * T, mx1, slot0 * T + slot_h)
    countdown = {lap: float(e.get("countdown_s", 15.0)) for lap, e in laps.items()}
    p3_out = {}
    for s in (-1, 1):
        closed = Arena(vendor_level(level, boss, 3, facing=s, start_side=s), boss, rules, keep_types=("shutter",))
        bare = Arena(vendor_level(level, boss, 3, facing=s, shutter=False, start_side=-s), boss, rules)
        opened = Arena(vendor_level(level, boss, 3, facing=s, slot_open=True, shutter=True, start_side=s), boss,
                       rules, keep_types=("shutter",))
        start_cells = sorted(n for n in closed.reachable if not is_pinched_node(n) and side_of(n) == s
                             and n[1] == floor_row)
        if any(side_of(n) == -s for n in closed.reachable):
            _err(errors, "fase 3 (%s): sin romper el escaparate ni cruzar la ranura se llega detras"
                 % ("izq" if s < 0 else "der"))
        targets = reach_cells(bare, core_point(s), -s)
        if not targets:
            _err(errors, "fase 3: el «Cancelar» de la espalda no se alcanza con pulso y laser")
            continue
        tray_x = mx0 if s < 0 else mx1

        def front_time(a, b):
            """Recorrido de delante con el tiron hacia la bandeja: lo que se aleja va a pull_run."""
            t = best(_vendor_times(closed, {a: 0.0}), [b])
            if t is None:
                return None
            xa, xb = (a[0] + 0.5) * T, (b[0] + 0.5) * T
            away = max(0.0, abs(xb - tray_x) - abs(xa - tray_x))
            return t + away * (1.0 / max(pull_run, 1.0) - 1.0 / rules.run_speed)

        side = "izq" if s < 0 else "der"
        routes = {}
        # Embestida desde la vitrina de delante.
        gate = next((g for g in closed.model.gates if g.kind == "shutter"), None)
        vit = ab.get("showcase", {}).get("showcases", ["b", "c"])
        vname = vit[0] if s < 0 else vit[-1]
        vc, vr, vw = [int(v) for v in ab["platforms"][vname]]
        vcells = [(x, vr - 1) for x in range(vc, vc + vw) if (x, vr - 1) in closed.reachable]
        rams = []
        if gate is not None:
            for n in vcells:
                info = closed.model.w5.ram_info(gate, n, closed.model.initial)
                if info is not None and info["dir"] == -s and abs(info["land_px"][1] - mr * T) <= 2.0:
                    rams.append((n, info))
        if not rams:
            _err(errors, "fase 3 (%s): la Embestida desde la vitrina %s no rompe el escaparate ni aterriza en el techo"
                 % (side, vname))
        else:
            worst = 0.0
            for st in start_cells:
                best_t = None
                for n, info in rams:
                    tf = front_time(st, n)
                    land = (int(info["land_px"][0] // T), mr - 1)
                    tb = best(_vendor_times(bare, {land: 0.0}), targets) if land in bare.reachable else None
                    if tf is None or tb is None:
                        continue
                    t = tf + info["seconds"] + _window_need(bare, tb)
                    best_t = t if best_t is None else min(best_t, t)
                if best_t is not None:
                    worst = max(worst, best_t)
            routes["embestida"] = {"from": [list(n) for n, _ in rams], "seconds": rams[0][1]["seconds"],
                                   "land_px": rams[0][1]["land_px"], "worst_s": round(worst, 3)}
        # Filo desde el estante de delante.
        shelves = ab.get("shelves", {})
        sh = shelves.get("left" if s < 0 else "right", [0, 0, 0])
        scells = [(x, int(sh[1]) - 1) for x in range(int(sh[0]), int(sh[0]) + int(sh[2]))
                  if (x, int(sh[1]) - 1) in closed.reachable]
        filos = []
        chw = comp_w / 2.0
        for n in scells:
            for x0, jspeed, kk, xs, ya, d, pre in opened.model.w5._filo_sweeps(n, opened.model.initial):
                if d != -s or not xs:
                    continue
                if not (slot[1] + comp_h - EPS <= ya <= slot[3] + EPS):
                    continue
                inside = xs[-1] + chw > slot[0] + EPS if d > 0 else xs[-1] - chw < slot[2] - EPS
                if not inside:
                    continue
                filos.append((n, kk * w5m.SIM_DT + len(xs) * w5m.SIM_DT, ya))
        if not filos:
            _err(errors, "fase 3 (%s): el Filo desde el estante no entra en la ranura (filas %d-%d) con la caja "
                         "comprimida dentro" % (side, slot0, slot0 + int(slot_h / T) - 1))
        else:
            out_cell = (mc + mw if s < 0 else mc - 1, floor_row)
            worst = 0.0
            for st in start_cells:
                best_t = None
                for n, secs, ya in filos:
                    tf = front_time(st, n)
                    tb = best(_vendor_times(bare, {out_cell: 0.0}), targets)
                    if tf is None or tb is None:
                        continue
                    fall = math.sqrt(2.0 * max(floor_y - ya, 0.0) / (rules.gravity * rules.fall_mult))
                    t = tf + squash + secs + fall + _window_need(bare, tb)
                    best_t = t if best_t is None else min(best_t, t)
                if best_t is not None:
                    worst = max(worst, best_t)
            frames = sorted({round(secs / w5m.SIM_DT) for _, secs, _ in filos})
            routes["filo"] = {"from": sorted({tuple(n) for n, _, _ in filos}), "sweeps": len(filos),
                              "feet_y": [round(min(y for _, _, y in filos), 1), round(max(y for _, _, y in filos), 1)],
                              "worst_s": round(worst, 3)}
        for lap in sorted(laps):
            for rname, rt in sorted(routes.items()):
                need = k3 * rt["worst_s"]
                if countdown[lap] + EPS < need:
                    _err(errors, "vuelta %s, fase 3 (%s): la cuenta dura %.1f s y por %s hacen falta %.2f (k = %g x %.2f s)"
                         % (lap, side, countdown[lap], rname, need, k3, rt["worst_s"]))
                windows_out.append({"lap": lap, "phase": 3, "from": "%s, %s" % (rname, side), "k": k3,
                                    "strategy": "debug", "window_s": countdown[lap], "travel_s": rt["worst_s"],
                                    "need_s": round(need, 3)})
        p3_out[side] = {"routes": routes, "start_cells": len(start_cells), "core_cells": len(targets)}
    report["vendor_phase3"] = {"slot_px": [round(v, 1) for v in slot], "pull_run_px_s": round(pull_run, 1),
                               "sides": p3_out}
    windows_out.sort(key=lambda w: (w["lap"], w["phase"], w["from"]))
    report["vendor_windows"] = windows_out
    # F. Marca.
    misses = int(model.get("misses_per_window", 1))
    mark_out = {}
    for lap, entry in sorted(laps.items()):
        mark = float(entry.get("mark_duration_s", 0.0))
        cap = int(entry.get("mark_hits", 0))
        lm = model.get("laps", {}).get(str(lap), {})
        worst = max((h for ws in lm.get("windows", []) for h in ws), default=0)
        if worst > 1:
            _err(errors, "vuelta %s: la pelea torpe pide %d golpes en una ventana y cada ventana se cierra con su golpe"
                 % (lap, worst))
        if cap <= 0:
            _err(errors, "vuelta %s: mark_hits debe ser >= 1 (un golpe por marca)" % lap)
        need = min(worst, 1) + misses
        shots = mark_shots(rules, mark)
        if shots < need:
            _err(errors, "vuelta %s: en la marca de %.2f s caben %d laser(es) y la peor ventana torpe pide %d "
                         "(%d golpe(s) + %d fallado(s))" % (lap, mark, shots, need, min(worst, 1), misses))
        scale = max(rules.debug_world_scale, EPS)
        mark_out[lap] = {"mark_s": mark, "real_with_debug_s": round(mark / scale, 3), "shots": shots,
                         "shots_with_debug": mark_shots(rules, mark / scale), "need": need}
    report["mark"] = mark_out
    # G. Energia.
    check_energy(base, boss, rules, list(upgrades), errors, report, root, lap_fn=energy_lap_vendor)
    charge = max((float(pp.get("amount", 50.0)) for _, _, pp in base.chargers), default=50.0)
    respawn = float(boss.get("respawn_min_energy", 0.0))
    for lap, scen in sorted(report["energy"].items()):
        for name, e in scen.items():
            for p, ph in enumerate(e["phases"]):
                if ph["peak"] > respawn + charge + EPS:
                    _err(errors, "%s, vuelta %s, fase %d: el pico torpe %.1f supera lo que hay al reaparecer (%.0f) mas "
                                 "una carga (%.0f)" % (name, lap, p + 1, ph["peak"], respawn, charge))
    # H. Fichas y cargadores.
    tokens = load_json(os.path.join(root, "data", "economy.json")).get("boss_tokens", {})
    start_tokens = int(tokens.get("start", 12))
    cost = int(tokens.get("priced_platform_cost", 2))
    extra = int(model.get("trap_payments_per_phase", 1))
    tok_out = {}
    for lap in sorted(laps):
        windows1 = (model.get("laps", {}).get(str(lap), {}).get("windows") or [[]])[0]
        need = cost * (len(windows1) + extra)
        if start_tokens < need:
            _err(errors, "vuelta %s, fase 1: %d fichas y la pelea torpe paga %d plataformas (%d ventanas + %d trampa(s)) "
                         "= %d: tendria que fiar" % (lap, start_tokens, len(windows1) + extra, len(windows1), extra, need))
        tok_out[lap] = {"need": need, "spare": start_tokens - need}
    report["vendor_tokens"] = {"start": start_tokens, "cost": cost, "trap_payments": extra, "laps": tok_out,
                               "good_box_bonus": int(tokens.get("good_box_bonus", 2))}
    level_cd = sorted({float(pp.get("cooldown_s", 0.0)) for _, _, pp in base.chargers})
    fps_s = 1.0 / fps
    a = boss.get("arm_sweep", {})
    co = boss.get("coins", {})
    dur = {"arm_sweep": float(a.get("warn_frames", 9)) * fps_s + float(a.get("sweep_s", 0.6)),
           "coins": float(co.get("warn_frames", 9)) * fps_s + float(co.get("fall_s", 0.5))}
    p1 = boss.get("phase1", {})
    att = p1.get("attacks", [])
    cycle1 = sum(dur.get(x, 0.0) for x in att) + float(p1.get("attack_gap_s", 2.5)) * len(att)
    charger_out = {}
    for lap, entry in sorted(laps.items()):
        cd = float(entry.get("charger_cooldown_s", level_cd[0] if level_cd else 0.0))
        cycles = [cycle1, float(bx.get("interval_s", 5.0)), countdown[lap]]
        shortest = min(cycles)
        if cd > CHARGER_ROTATION * shortest + EPS:
            _err(errors, "vuelta %s: los cargadores se enfrian %.1f s y entre ventanas hay %.2f s (alternando %d "
                         "cargadores no hay uno listo en cada ventana)" % (lap, cd, shortest, CHARGER_ROTATION))
        windows = model.get("laps", {}).get(str(lap), {}).get("windows", [])
        for name, e in report["energy"].get(lap, {}).items():
            for p, ph in enumerate(e["phases"]):
                cap = len(base.chargers) * (len(windows[p]) if p < len(windows) else 0)
                if ph["charges"] > cap:
                    _err(errors, "%s, vuelta %s, fase %d: %d cargas y solo hay %d (cargadores x ventanas)"
                         % (name, lap, p + 1, ph["charges"], cap))
        charger_out[lap] = {"cooldown_s": cd, "cycles_s": [round(c, 2) for c in cycles]}
    if laps and level_cd and abs(level_cd[0] - float(laps.get("1", {}).get("charger_cooldown_s", level_cd[0]))) > EPS:
        _err(errors, "los cargadores del nivel se enfrian %g s y Caché pide %g" % (level_cd[0],
                                                                                float(laps["1"]["charger_cooldown_s"])))
    report["seen_chargers"] = {"count": len(base.chargers), "level_cooldown_s": level_cd, "laps": charger_out,
                               "debug_drain_scale": float(level.get("debug_drain_scale", 1.0))}
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


# --- Nodo Maestro (Mundo 6; pasos 13-15 de docs/propuesta-mundo-6.md §11, §10.2) ---
#
# Valores de juego: data/bosses/master_node.json (arena, legibility, data_wave, replicas, mirror, defrag, laps y
# validation_model), data/levels/6-boss.json (geometria, cargadores, debug_drain_scale y debug_world_scale),
# data/audio.json (los sonidos de la legibilidad enganchados a MasterNode) y los de Rules. El rack NO es solido
# (se pasa por delante): la geometria es la del grid. Reglas:
#   A. Las basicas (_basic_geometry): cabe en pantalla (camara fija: todo a la vista), carril del suelo desde P y
#      cargadores a <= arena.charger_max_tiles.
#   B. Avisos de 6-12 cuadros (onda de datos, abanicos y columnas de datos); con el Debug duran 1 / escala mas.
#   C. LAS CUATRO REGLAS DE LEGIBILIDAD (§5.2) declaradas por fase: señal (LED rojo, anillo y sonido), cuenta (numero,
#      arco, tic y cierre), pista de Eco (texto, repetida al fallar y cada repeat_s, hasta el primer golpe) y llave
#      de la fase (1 replicas, 2 real_rack, 3 sectors); sus sonidos existen en data/audio.json y estan enganchados a
#      las senales de MasterNode (window_opened, countdown_ticked, window_closed).
#   D. Nucleo a tiro: desde el suelo hay celdas desde las que el pulso alcanza el nucleo de cada rack (fases 1 y 3:
#      el del centro; fase 2: el de cada hueco) y el laser le llega sin terreno en medio.
#   E. Ventanas con k = window_k: ventana (s del mundo) >= k x (recorrido desde la peor celda de window_from + Debug +
#      poses del pulso y del laser; mejor estrategia de _window_need), por fase y acceso.
#   F. Replicas (fase 1): se desconectan las dos antes de la reconexion: k x (recorrido de la celda de pulso de una a
#      la de la otra + dos pulsos) <= reconnect_s, en los dos sentidos; cada una con una celda de pie a tiro de pulso.
#   G. Espejo (fase 2): el real se distingue por orden (delay_s entre 0,5 s y la ventana), por sonido (real_acted
#      suena y copy_acted no) y por el Debug (la copia no tiene nucleo); el intercambio deja la ventana, el aviso y
#      los dos abanicos antes del siguiente (window + aviso + delay <= swap_s); real_slots usa los dos huecos.
#   H. Desfragmentar (fase 3): los tres sectores en el suelo de la arena (a la vista con la camara fija); una celda
#      del suelo alcanzable fuera de todas las columnas de datos desde la que hacer el Sismo; encendidos lit_s >=
#      k x (comprimirse + salto + caida del Sismo); cada columna cabe en el compas (aviso + caida < beat_s).
#   I. Marca (check_mark) y energia torpe por acceso (energy_lap_vendor: Debug, dashes, el Sismo y un laser fallado).

def _master_rules_text(boss):
    """(nombre, cuadros) de los avisos del Nodo Maestro."""
    return [("fase 1: onda de datos", boss.get("data_wave", {}).get("warn_frames")),
            ("fase 2: abanico", boss.get("mirror", {}).get("fan", {}).get("warn_frames")),
            ("fase 3: columna de datos", boss.get("defrag", {}).get("warn_frames"))]


def _master_core_cells(arena, core, floor_row):
    """Celdas de pie del suelo (alcanzables) desde las que el pulso alcanza el nucleo en `core` y el laser le
    llega (mirando hacia el, sin terreno en medio)."""
    rules = arena.rules
    weak_r = float(load_json(os.path.join(rules.root, "data", "weak_point.json"))["radius_px"])
    out = []
    for node in sorted(arena.reachable):
        if node[1] != floor_row or is_pinched_node(node):
            continue
        for facing in (1.0, -1.0):
            px, py = arena.phone(node, facing)
            if (core[0] - px) * facing < 0:
                continue
            if math.hypot(px - core[0], py - core[1]) > rules.pulse_radius + weak_r + EPS:
                continue
            if abs(py - core[1]) > weak_r:
                continue
            c0, c1 = sorted((int(px // arena.T), int(core[0] // arena.T)))
            if any(arena.solid(c, node[1]) for c in range(c0, c1 + 1)):
                continue
            out.append(node)
            break
    return out


def _sound_hooked(audio, sound, signal):
    nodes = audio.get("nodes", [])
    return sound in audio.get("sounds", {}) and any(
        n.get("class") == "MasterNode" and n.get("signal") == signal and n.get("sound") == sound for n in nodes)


def validate_master_node_arena(level, boss, root=ROOT, upgrades=(), physics_path=None,
                               jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    ab = boss.get("arena", {})
    model = boss.get("validation_model", {})
    laps = boss.get("laps", {})
    fps = anim_fps(boss)
    T = float(level["tile_size"])
    arena = Arena(level, boss, rules)
    report = {"boss": boss.get("id"), "reachable_cells": len(arena.reachable)}
    _basic_geometry(arena, boss, errors, report)
    floor_row = int(ab.get("floor_row", 9))
    floor_y = (floor_row + 1) * T
    core_dy = float(ab.get("core_dy_px", 58.0))
    k = float(model.get("window_k", 1.4))

    # B. Avisos.
    tele = []
    for name, frames in _master_rules_text(boss):
        if not isinstance(frames, (int, float)) or not 6 <= frames <= 12:
            _err(errors, "aviso de %s de %s cuadros (regla: de 6 a 12)" % (name, frames))
        else:
            tele.append((name, "%d cuadros (%.2f s; %.2f s reales con el Debug)" % (
                frames, frames / fps, frames / fps / max(rules.debug_world_scale, EPS))))
    report["telegraphs"] = tele

    # C. Las cuatro reglas de legibilidad por fase.
    audio = load_json(os.path.join(root, "data", "audio.json"))
    keys = {1: "replicas", 2: "real_rack", 3: "sectors"}
    leg_out = {}
    n_phases = max((len(e.get("hits_per_phase", [])) for e in laps.values()), default=3)
    for p in range(1, n_phases + 1):
        leg = boss.get("legibility", {}).get(str(p))
        if not isinstance(leg, dict):
            _err(errors, "fase %d: sin las reglas de legibilidad (legibility.%d)" % (p, p))
            continue
        sig, cd, hint = leg.get("signal", {}), leg.get("countdown", {}), leg.get("hint", {})
        missing = []
        if not (sig.get("led_red") and sig.get("ring")):
            missing.append("señal visual (LED rojo y anillo)")
        if not _sound_hooked(audio, sig.get("sound", ""), "window_opened"):
            missing.append("señal sonora (%s en window_opened)" % sig.get("sound"))
        if not (cd.get("number") and cd.get("arc")):
            missing.append("cuenta (numero y arco)")
        if not _sound_hooked(audio, cd.get("tick_sound", ""), "countdown_ticked"):
            missing.append("tic de la cuenta (%s en countdown_ticked)" % cd.get("tick_sound"))
        if not _sound_hooked(audio, cd.get("close_sound", ""), "window_closed"):
            missing.append("cierre (%s en window_closed)" % cd.get("close_sound"))
        if not str(hint.get("text", "")).strip():
            missing.append("pista de Eco")
        if not (hint.get("repeat_on_miss") and hint.get("until_first_hit") and float(hint.get("repeat_s", 0)) > 0):
            missing.append("repeticion de la pista (al fallar, cada repeat_s y hasta el primer golpe)")
        if leg.get("key") != keys.get(p):
            missing.append("llave de la fase (%s, se esperaba %s)" % (leg.get("key"), keys.get(p)))
        for m in missing:
            _err(errors, "fase %d, legibilidad: falta %s" % (p, m))
        leg_out[p] = {"key": leg.get("key"), "label": sig.get("label"), "hint_repeat_s": hint.get("repeat_s"),
                      "ok": not missing}
    report["master_legibility"] = leg_out

    # D. Nucleo a tiro desde el suelo.
    def rack_cols(col):
        w = int(ab.get("rack", [8, 4, 3, 6])[2])
        return (col + w / 2.0) * T

    base_col = int(ab.get("rack", [8, 4, 3, 6])[0])
    slots = ab.get("mirror_slots", {"left": 4, "right": 13})
    cores = {"centro": (rack_cols(base_col), floor_y - core_dy)}
    for name, col in slots.items():
        cores[name] = (rack_cols(int(col)), floor_y - core_dy)
    core_cells = {}
    for name, core in cores.items():
        cells = _master_core_cells(arena, core, floor_row)
        core_cells[name] = cells
        if not cells:
            _err(errors, "el nucleo del rack %s no se alcanza con el pulso y el laser desde el suelo" % name)
    report["master_core_cells"] = {n: len(c) for n, c in core_cells.items()}

    # Celdas de pulso de cada replica (sobre su repisa) y de window_from.
    shelves = ab.get("replica_shelves", [])
    replicas = ab.get("replicas", [])
    rep_cells = []
    for i, (c, r) in enumerate(replicas):
        rect = (c * T, r * T, T, 3.0 * T)
        cells = [n for n in sorted(arena.reachable) if not is_pinched_node(n)
                 and any(_pulse_to_rect(arena, n, f, rect) for f in (1.0, -1.0))
                 and any(n[1] == int(sh[1]) - 1 and int(sh[0]) <= n[0] < int(sh[0]) + int(sh[2]) for sh in shelves)
                 and not (n[0] == c)]
        rep_cells.append(cells)
        if not cells:
            _err(errors, "replica %d (columna %d): ninguna celda de pie en su repisa la alcanza con el pulso" % (i, c),
                 r, c)
    floor_cells = [n for n in sorted(arena.reachable) if n[1] == floor_row and not is_pinched_node(n)]
    froms = {"replica_shelves": [n for cells in rep_cells for n in cells], "floor": floor_cells,
             "center_floor": [n for n in floor_cells if base_col <= n[0] < base_col + int(ab.get("rack", [8, 4, 3, 6])[2])]}
    window_from = model.get("window_from", {"1": "replica_shelves", "2": "center_floor", "3": "floor"})

    # E. Ventanas.
    windows_out = []
    targets = {1: core_cells.get("centro", []), 3: core_cells.get("centro", [])}
    for lap, entry in sorted(laps.items(), key=lambda kv: int(kv[0])):
        win = entry.get("window_s", [6.0, 5.0, 6.0])
        for p in (1, 2, 3):
            starts = froms.get(window_from.get(str(p), "floor"), floor_cells)
            if p == 2:
                tgt_sets = [core_cells.get(n, []) for n in slots]
            else:
                tgt_sets = [targets[p]]
            worst = 0.0
            worst_from = None
            for tgt in tgt_sets:
                if not tgt:
                    continue
                for a in starts:
                    times = _vendor_times(arena, {a: 0.0})
                    t = min((times[n] for n in tgt if n in times), default=None)
                    if t is None:
                        _err(errors, "vuelta %s fase %d: desde %s no se llega al nucleo" % (lap, p, a), a[1], a[0])
                        continue
                    if t > worst:
                        worst, worst_from = t, a
            need = k * _window_need(arena, worst)
            window_s = float(win[min(p - 1, len(win) - 1)])
            if need > window_s + EPS:
                _err(errors, "vuelta %s fase %d: la ventana de %.2f s no cubre k = %g x (recorrido %.2f s + Debug + "
                             "pulso + laser) = %.2f s" % (lap, p, window_s, k, worst, need))
            windows_out.append({"lap": lap, "phase": p, "from": list(worst_from) if worst_from else None, "k": k,
                                "window_s": window_s, "need_s": round(need, 3), "travel_s": round(worst, 3)})
    report["master_windows"] = windows_out

    # F. Replicas antes de la reconexion.
    rep_out = []
    if len(rep_cells) == 2 and all(rep_cells):
        two_pulses = 2.0 * rules.pulse_pose_s
        for lap, entry in sorted(laps.items(), key=lambda kv: int(kv[0])):
            reconnect = float(entry.get("reconnect_s", 10.0))
            for a_i, b_i in ((0, 1), (1, 0)):
                worst = 0.0
                for a in rep_cells[a_i]:
                    times = _vendor_times(arena, {a: 0.0})
                    t = min((times[n] for n in rep_cells[b_i] if n in times), default=None)
                    if t is None:
                        _err(errors, "replicas: de la %d no se llega a la %d" % (a_i, b_i))
                        continue
                    worst = max(worst, t)
                need = k * (worst + two_pulses)
                if need > reconnect + EPS:
                    _err(errors, "vuelta %s: de la replica %d a la %d hacen falta k x (%.2f s + dos pulsos) = %.2f s "
                                 "y se reconecta a los %.2f s" % (lap, a_i, b_i, worst, need, reconnect))
                rep_out.append({"lap": lap, "from": a_i, "to": b_i, "travel_s": round(worst, 3),
                                "need_s": round(need, 3), "reconnect_s": reconnect})
    report["master_replicas"] = rep_out

    # G. Espejo.
    mirror = boss.get("mirror", {})
    delay = float(mirror.get("delay_s", 1.0))
    fan_warn = float(mirror.get("fan", {}).get("warn_frames", 9)) / fps
    for lap, entry in sorted(laps.items(), key=lambda kv: int(kv[0])):
        win2 = float(entry.get("window_s", [6.0, 5.0, 6.0])[1])
        swap = float(entry.get("swap_s", 8.0))
        if not 0.5 - EPS <= delay <= win2:
            _err(errors, "vuelta %s fase 2: el retraso de la copia (%.2f s) debe ir de 0,5 s a la ventana (%.2f s)"
                 % (lap, delay, win2))
        if win2 + fan_warn + delay > swap - float(mirror.get("flash_s", 0.3)) + EPS:
            _err(errors, "vuelta %s fase 2: ventana + aviso + retraso de la copia (%.2f s) no caben antes del "
                         "siguiente intercambio (%.2f s)" % (lap, win2 + fan_warn + delay, swap))
    nodes = audio.get("nodes", [])
    if not any(n.get("class") == "MasterNode" and n.get("signal") == "real_acted" for n in nodes):
        _err(errors, "fase 2: el real no suena (real_acted sin sonido en data/audio.json)")
    if any(n.get("class") == "MasterNode" and n.get("signal") == "copy_acted" for n in nodes):
        _err(errors, "fase 2: la copia suena (copy_acted con sonido en data/audio.json)")
    if sorted(set(mirror.get("real_slots", []))) != sorted(slots):
        _err(errors, "fase 2: real_slots debe usar los dos huecos (%s)" % ", ".join(sorted(slots)))
    report["master_mirror"] = {"delay_s": delay, "fan_warn_s": round(fan_warn, 3),
                               "real_slots": mirror.get("real_slots", [])}

    # H. Desfragmentar.
    defrag = boss.get("defrag", {})
    cols = [int(c) for c in ab.get("data_columns", [])]
    for c in ab.get("sectors", []):
        if not (1 <= int(c) <= arena.cols - 2) or not arena.solid(int(c), floor_row + 1):
            _err(errors, "sector de la columna %s fuera del suelo de la arena" % c)
    safe = [n for n in floor_cells if n[0] not in cols]
    if not safe:
        _err(errors, "fase 3: ninguna celda del suelo fuera de las columnas de datos para el Sismo")
    abilities = load_json(os.path.join(root, "data", "isak_abilities.json"))
    squash = float(abilities.get("compress", {}).get("squash_s", 0.15))
    quake_s = squash + 2.0 * math.sqrt(2.0 * 1.0 * T / rules.gravity) + 0.35
    lit = float(defrag.get("lit_s", 4.0))
    if lit + EPS < k * quake_s:
        _err(errors, "fase 3: los sectores encendidos %.2f s no dan para k x Sismo (%.2f s)" % (lit, k * quake_s))
    if float(defrag.get("period_s", 10.0)) <= lit + EPS:
        _err(errors, "fase 3: period_s debe ser mayor que lit_s")
    col_s = float(defrag.get("warn_frames", 9)) / fps + float(defrag.get("fall_s", 0.35))
    for lap, entry in sorted(laps.items(), key=lambda kv: int(kv[0])):
        if col_s >= float(entry.get("beat_s", 1.6)) - EPS:
            _err(errors, "vuelta %s fase 3: la columna (aviso + caida %.2f s) no cabe en el compas de %.2f s"
                 % (lap, col_s, float(entry.get("beat_s", 1.6))))
    report["master_defrag"] = {"safe_cells": len(safe), "quake_s": round(quake_s, 3), "lit_s": lit,
                               "column_s": round(col_s, 3)}

    # J. Variantes de Kernel (tanda K7): solo la arena 6-bossk (lap 2 y kernel_variants en el objeto master_node).
    _master_kernel_checks(level, boss, arena, rules, k, laps, floor_cells, rep_cells, cores, core_cells, quake_s, fps,
                          errors, report)

    # I. Marca y energia torpe.
    check_mark(arena, boss, errors, report)
    check_energy(arena, boss, rules, list(upgrades), errors, report, root, lap_fn=energy_lap_vendor)
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


def _master_kernel_checks(level, boss, arena, rules, k, laps, floor_cells, rep_cells, cores, core_cells, quake_s, fps,
                          errors, report):
    """Variantes de Kernel del Nodo Maestro (tanda K7 de docs/propuesta-kernel.md; §5.8 de docs/propuesta-mundo-6.md),
    solo con lap >= 2 y kernel_variants en el objeto master_node del nivel (6-bossk): la arena de Caché no cambia.
      K1. Replica del techo: arriba no la alcanza el pulso; bajada, si (desde una celda de pie); se baja con un golpe
          al suelo de pie en una repisa de las replicas; y desde que cae la primera replica (tras su golpe) hasta que
          cae la ultima (la del techo en medio) caben k x (recorridos + cuatro pulsos) en reconnect_s.
      K2. Espejo con tres huecos y dos copias: el nucleo de cada hueco a tiro desde el suelo; real_slots usa los tres;
          una copia por hueco libre; cada retraso de 0,5 s a la ventana y la ventana + aviso + el retraso mayor caben
          antes del siguiente intercambio; desde el centro del suelo se llega al real de cualquier hueco en k x ventana.
      K3. Sector del nodo de sesion: el nodo y su interruptor estan en el nivel solo en la fase 3; el interruptor a 3-4
          tiles del nodo (radio de su zona); una celda de pie lo alcanza con el pulso; active_s - session_close_s >=
          margen; y en un periodo de los sectores caben k x (pulso + cierre + bajar al suelo fuera de las columnas +
          Sismo)."""
    obj = next((o for o in level.get("objects", []) if o.get("type") == "master_node"), {})
    if int(level.get("lap", 1)) < 2 or not (obj.get("params") or {}).get("kernel_variants"):
        return
    kv = boss.get("kernel_variants", {})
    T = float(level["tile_size"])
    ab = boss.get("arena", {})
    out = {}
    pulse2 = 2.0 * rules.pulse_pose_s

    # K1.
    rv = kv.get("replicas", {})
    if rv:
        up, low = rv.get("ceiling", [9, 1]), rv.get("lowered", [9, 5])
        rect_up = (up[0] * T, up[1] * T, T, 3.0 * T)
        rect_low = (low[0] * T, low[1] * T, T, 3.0 * T)
        stand = [n for n in sorted(arena.reachable) if not is_pinched_node(n)]
        if any(any(_pulse_to_rect(arena, n, f, rect_up) for f in (1.0, -1.0)) for n in stand):
            _err(errors, "Kernel, fase 1: la replica del techo se alcanza con el pulso sin bajarla", up[1], up[0])
        low_cells = [n for n in stand if any(_pulse_to_rect(arena, n, f, rect_low) for f in (1.0, -1.0))
                     and n[0] != low[0]]
        if not low_cells:
            _err(errors, "Kernel, fase 1: bajada, ninguna celda de pie alcanza la replica del techo con el pulso",
                 low[1], low[0])
        shelves = ab.get("replica_shelves", [])
        pound_cells = [n for n in stand if any(n[1] == int(sh[1]) - 1 and int(sh[0]) <= n[0] < int(sh[0]) + int(sh[2])
                                               for sh in shelves)]
        if not pound_cells:
            _err(errors, "Kernel, fase 1: ninguna celda de pie en una repisa de las replicas para el golpe al suelo")
        chain = []
        if low_cells and len(rep_cells) == 2 and all(rep_cells):
            for lap, entry in sorted(laps.items(), key=lambda kv_: int(kv_[0])):
                if int(lap) < 2:
                    continue
                reconnect = float(entry.get("reconnect_s", 10.0))
                for a_i, b_i in ((0, 1), (1, 0)):
                    t1 = 0.0
                    for a in rep_cells[a_i]:
                        times = _vendor_times(arena, {a: 0.0})
                        t1 = max(t1, min((times[n] for n in low_cells if n in times), default=math.inf))
                    t2 = 0.0
                    for c in low_cells:
                        times = _vendor_times(arena, {c: 0.0})
                        t2 = max(t2, min((times[n] for n in rep_cells[b_i] if n in times), default=math.inf))
                    need = k * (t1 + t2 + 2.0 * pulse2)
                    if need > reconnect + EPS:
                        _err(errors, "Kernel, vuelta %s fase 1: de la replica %d al techo y a la %d hacen falta k x "
                                     "(%.2f + %.2f s + cuatro pulsos) = %.2f s y se reconecta a los %.2f s"
                             % (lap, a_i, b_i, t1, t2, need, reconnect))
                    chain.append({"lap": lap, "from": a_i, "to": b_i, "travel_s": round(t1 + t2, 3),
                                  "need_s": round(need, 3), "reconnect_s": reconnect})
        out["ceiling"] = {"low_cells": len(low_cells), "pound_cells": len(pound_cells), "chain": chain}

    # K2.
    mv = kv.get("mirror", {})
    if mv:
        slots = mv.get("slots", {})
        delays = [float(d) for d in mv.get("copy_delays_s", [])]
        floor_y = (int(ab.get("floor_row", 9)) + 1) * T
        w = int(ab.get("rack", [8, 4, 3, 6])[2])
        slot_cells = {}
        for name, col in slots.items():
            core = ((int(col) + w / 2.0) * T, floor_y - float(ab.get("core_dy_px", 58.0)))
            slot_cells[name] = _master_core_cells(arena, core, int(ab.get("floor_row", 9)))
            if not slot_cells[name]:
                _err(errors, "Kernel, fase 2: el nucleo del hueco %s no se alcanza desde el suelo" % name)
        if sorted(set(mv.get("real_slots", []))) != sorted(slots):
            _err(errors, "Kernel, fase 2: real_slots debe usar los %d huecos (%s)" % (len(slots), ", ".join(sorted(slots))))
        if len(delays) != max(len(slots) - 1, 0):
            _err(errors, "Kernel, fase 2: %d copias para %d huecos libres" % (len(delays), max(len(slots) - 1, 0)))
        mirror = boss.get("mirror", {})
        fan_warn = float(mirror.get("fan", {}).get("warn_frames", 9)) / fps
        base_col = int(ab.get("rack", [8, 4, 3, 6])[0])
        center = [n for n in floor_cells if base_col <= n[0] < base_col + w]
        travels = []
        for lap, entry in sorted(laps.items(), key=lambda kv_: int(kv_[0])):
            if int(lap) < 2:
                continue
            win2 = float(entry.get("window_s", [6.0, 5.0, 6.0])[1])
            swap = float(entry.get("swap_s", 8.0))
            for d in delays:
                if not 0.5 - EPS <= d <= win2:
                    _err(errors, "Kernel, vuelta %s fase 2: el retraso de una copia (%.2f s) debe ir de 0,5 s a la "
                                 "ventana (%.2f s)" % (lap, d, win2))
            if delays and win2 + fan_warn + max(delays) > swap - float(mirror.get("flash_s", 0.3)) + EPS:
                _err(errors, "Kernel, vuelta %s fase 2: ventana + aviso + la copia mas lenta (%.2f s) no caben antes "
                             "del siguiente intercambio (%.2f s)" % (lap, win2 + fan_warn + max(delays), swap))
            worst = 0.0
            for name, tgt in slot_cells.items():
                for a in center:
                    times = _vendor_times(arena, {a: 0.0})
                    worst = max(worst, min((times[n] for n in tgt if n in times), default=math.inf))
            need = k * _window_need(arena, worst)
            if need > win2 + EPS:
                _err(errors, "Kernel, vuelta %s fase 2: la ventana de %.2f s no cubre k x (recorrido %.2f s + Debug + "
                             "pulso + laser) = %.2f s hasta el hueco mas lejano" % (lap, win2, worst, need))
            travels.append({"lap": lap, "travel_s": round(worst, 3), "need_s": round(need, 3), "window_s": win2})
        out["mirror"] = {"slots": sorted(slots), "copy_delays_s": delays, "windows": travels}

    # K3.
    dv = kv.get("defrag", {})
    if dv:
        objs = {(o.get("params") or {}).get("id"): o for o in level.get("objects", [])}
        node, sw = objs.get(dv.get("session_id")), objs.get(dv.get("switch_id"))
        w6 = load_json(os.path.join(ROOT, "data", "world6_objects.json"))
        air = w6.get("airplane_switch", {})
        radius = float(air.get("radius_tiles", 4))
        close_s = float(air.get("session_close_s", 3.0))
        d3 = {}
        if not node or node.get("type") != "session_node" or not sw or sw.get("type") != "airplane_switch":
            _err(errors, "Kernel, fase 3: falta el nodo de sesion %s o su interruptor %s en el nivel"
                 % (dv.get("session_id"), dv.get("switch_id")))
        else:
            for o in (node, sw):
                if o.get("active_in_phase") != [3]:
                    _err(errors, "Kernel, fase 3: %s debe estar solo en la fase 3 (active_in_phase [3])"
                         % (o.get("params") or {}).get("id"))
            h = int((node.get("params") or {}).get("height_tiles", 3))
            nc = (node["x"] + 0.5, node["y"] + h / 2.0)
            sc = (sw["x"] + 0.5, float(sw["y"]))
            dist = math.hypot(nc[0] - sc[0], nc[1] - sc[1])
            if not 3.0 - EPS <= dist < radius - EPS:
                _err(errors, "Kernel, fase 3: el interruptor esta a %.1f tiles del nodo (de 3 a %g)" % (dist, radius))
            hit = air.get("hit_rect", [8, 8, 48, 120])
            rect = (sw["x"] * T + hit[0], sw["y"] * T + hit[1] - T, hit[2], hit[3])
            sw_cells = [n for n in sorted(arena.reachable) if not is_pinched_node(n)
                        and any(_pulse_to_rect(arena, n, f, rect) for f in (1.0, -1.0))]
            if not sw_cells:
                _err(errors, "Kernel, fase 3: ninguna celda de pie alcanza el interruptor %s con el pulso" % sw_cells)
            active = float((sw.get("params") or {}).get("active_s", air.get("active_s", 6.0)))
            margin = 1.5
            if active - close_s < margin - EPS:
                _err(errors, "Kernel, fase 3: la zona (%.1f s) no deja %.1f s tras cerrar el nodo (%.1f s)"
                     % (active, margin, close_s))
            cols = [int(c) for c in ab.get("data_columns", [])]
            safe = [n for n in floor_cells if n[0] not in cols]
            back = math.inf
            for a in sw_cells:
                times = _vendor_times(arena, {a: 0.0})
                back = min(back, min((times[n] for n in safe if n in times), default=math.inf))
            defrag = boss.get("defrag", {})
            period = float(defrag.get("period_s", 10.0))
            need = k * (rules.pulse_pose_s + close_s + back + quake_s)
            if need > period + EPS:
                _err(errors, "Kernel, fase 3: interruptor + cierre + bajar + Sismo = k x %.2f s = %.2f s no cabe en "
                             "un periodo de los sectores (%.2f s)" % (need / k, need, period))
            d3 = {"distance_tiles": round(dist, 2), "switch_cells": len(sw_cells), "back_s": round(back, 3),
                  "need_s": round(need, 3), "period_s": period, "sector": int(dv.get("sector_index", 1))}
        out["defrag"] = d3
    report["master_kernel"] = out


# --- Jefe final Isak Optimizado (Mundo 6, Caché; paso 23 de docs/propuesta-mundo-6.md §11, §10.2) ---
#
# Valores de juego: data/bosses/isak_optimized.json (arena, moves, series, cables, airplane, legibility, laps y
# validation_model), data/levels/6-final.json (geometria, cargadores, aparatos, debug_drain_scale y
# debug_world_scale) y los de Rules. La copia NO es solida (es señal). POR VUELTA: solo las vueltas con entrada en
# laps (Caché); Kernel y Raíz sin diseñar se informan (§7.9). Reglas:
#   A. Las basicas (_basic_geometry): cabe en pantalla, carril del suelo desde P y cargadores a
#      <= arena.charger_max_tiles. A2. Sin trampas: desde toda celda alcanzable se vuelve al carril del suelo.
#   B. Avisos de 6-12 cuadros en TODOS los movimientos de la copia (moves.<id>.warn_frames); con el Debug duran
#      1 / debug_world_scale mas en tiempo real.
#   C. Legibilidad declarada por fase (§7.2): señal (rotulo, brillo o parpadeo) con su sonido, cuenta (segmentos y
#      tic; la fase 2 «sin cuenta» con su contador), pista de la voz de Isak (hint_speaker isak; texto, repetida al
#      fallar, cada repeat_s y hasta el primer acierto) y la llave (recalc, cables, devices). Los sonidos que aun
#      no esten en data/audio.json salen como aviso (paso 25).
#   D. Fase 1: cada serie deja un hueco >= recalc_s alcanzable con pulso + laser: la copia acaba a lo sumo a
#      d_max (el Filo pasa over_tiles mas alla de Isak; el golpe al suelo y el pulso obligan a quedarse a su
#      radio) y k x (acercarse hasta el alcance del pulso + pose del pulso) <= recalc_s; aturdida, k x pose del
#      laser <= stun_s; hay celdas del suelo a tiro de pulso de la copia en todo x_range.
#   E. Fase 2: cada conector se ENCUENTRA (una celda alcanzable a reveal_tiles o menos de su centro) y se corta
#      con SU gesto desde una celda alcanzable: compress_touch (una celda COMPRIMIDA cuyo cuerpo lo toca), pulse
#      (pulso desde una celda de pie), ground_pound (golpe al suelo de pie sobre su superficie: la onda de 1,5
#      tiles lo toca) y laser_window (el laser desde una celda de pie da en window_rect sin terreno en medio).
#   F. Fase 3: hay tres aparatos (airplane.devices) con blocks_attacks e inertes al empezar (armed false); cada uno
#      se enciende con el pulso desde una celda alcanzable DENTRO de su zona (radio radius_tiles: la celda
#      segura antes de la primera serie; ningun ataque entra, lo hace IsakOptimized.is_isak_shielded); la serie al
#      vacio cae dentro de los active_s: k x (ataque que ya dana + doubt_s + preparacion y aviso del primer
#      movimiento de A o B) <= active_s; el punto del vacio (void_margin_tiles mas alla del borde) cabe en
#      x_range por algun lado; ninguna zona toca el espejo de la pared.
#   G. Energia torpe por acceso (validation_model): por ventana de la fase 1 un laser y uno fallado, por cable de
#      la fase 2 debug_s_per_cable de Debug (drain x debug_drain_scale) y los dos laseres de la ventana, y los
#      dashes de cada fase: el pico <= maximo - min_margin.

def _final_telegraphs(boss, rules, errors, report):
    fps = anim_fps(boss)
    tele = []
    for mid, m in sorted(boss.get("moves", {}).items()):
        frames = m.get("warn_frames")
        if not isinstance(frames, (int, float)) or not 6 <= frames <= 12:
            _err(errors, "aviso de %s de %s cuadros (regla: de 6 a 12)" % (mid, frames))
            continue
        tele.append((mid, "%d cuadros (%.2f s; %.2f s reales con el Debug)" % (
            frames, frames / fps, frames / fps / max(rules.debug_world_scale, EPS))))
    report["telegraphs"] = tele


def _final_legibility(boss, root, errors, warnings, report):
    audio = load_json(os.path.join(root, "data", "audio.json"))
    sounds = audio.get("sounds", {})
    keys = {1: "recalc", 2: "cables", 3: "devices"}
    out = {}
    lap1 = boss.get("laps", {}).get("1", {})
    for p in range(1, len(lap1.get("phases", [])) + 1):
        leg = boss.get("legibility", {}).get(str(p))
        if not isinstance(leg, dict):
            _err(errors, "fase %d: sin las reglas de legibilidad (legibility.%d)" % (p, p))
            continue
        sig, cd, hint = leg.get("signal", {}), leg.get("countdown", {}), leg.get("hint", {})
        missing = []
        if not (sig.get("label") or sig.get("glow") or sig.get("blink")):
            missing.append("señal visual (rotulo, brillo o parpadeo)")
        if not sig.get("sound"):
            missing.append("señal sonora")
        if not (int(cd.get("segments", 0)) > 0 and cd.get("tick_sound")) and not (cd.get("none") and cd.get("counter")):
            missing.append("cuenta (segmentos y tic) o, sin cuenta, el contador")
        if not str(hint.get("text", "")).strip():
            missing.append("pista")
        if not (hint.get("repeat_on_miss") and hint.get("until_first_hit") and float(hint.get("repeat_s", 0)) > 0):
            missing.append("repeticion de la pista (al fallar, cada repeat_s y hasta el primer acierto)")
        if leg.get("key") != keys.get(p):
            missing.append("llave de la fase (%s, se esperaba %s)" % (leg.get("key"), keys.get(p)))
        for m in missing:
            _err(errors, "fase %d, legibilidad: falta %s" % (p, m))
        for snd in (sig.get("sound"), cd.get("tick_sound")):
            if snd and snd not in sounds:
                warnings.append({"message": "fase %d: el sonido %s aun no esta en data/audio.json (paso 25)" % (p, snd),
                                 "row": None, "col": None, "object": None})
        out[p] = {"key": leg.get("key"), "label": sig.get("label"), "hint_repeat_s": hint.get("repeat_s"),
                  "ok": not missing}
    if boss.get("hint_speaker") != "isak":
        _err(errors, "las pistas del jefe final son la voz interior de Isak (hint_speaker isak)")
    report["final_legibility"] = out


def _ground_pound_hits(arena, node, rect):
    """Golpe al suelo de pie en `node`: la onda (1,5 tiles a cada lado, 1 tile de alto sobre los pies) toca rect."""
    fx, fy = arena.feet(node)
    r = 1.5 * arena.T
    wx, wy, ww, wh = fx - r, fy - arena.T, 2.0 * r, arena.T
    x, y, w, h = rect
    return wx < x + w and x < wx + ww and wy < y + h and y < wy + wh


def validate_final_arena(level, boss, root=ROOT, upgrades=(), physics_path=None,
                         jump_efficiency=vl.DEFAULT_JUMP_EFFICIENCY, limit=vl.DEFAULT_LIMIT):
    errors, warnings = [], []
    rules = vl.Rules(root, physics_path, jump_efficiency, limit, True)
    rules.set_level_debug_world_scale(level.get("debug_world_scale"))
    ab = boss.get("arena", {})
    model = boss.get("validation_model", {})
    laps = boss.get("laps", {})
    T = float(level["tile_size"])
    k = float(model.get("window_k", 1.4))
    arena = Arena(level, boss, rules, keep_types=("airplane_switch",))
    report = {"boss": boss.get("id"), "reachable_cells": len(arena.reachable)}
    _basic_geometry(arena, boss, errors, report)
    report["final_laps"] = {str(n): ("diseñada" if str(n) in laps else "sin diseñar") for n in (1, 2, 3)}
    # A2. Sin trampas: desde toda celda alcanzable se vuelve al carril del suelo (el bot cayo en un pasillo de 1
    # tile entre el armario y la pared del que no se salia).
    lane = set((c[0], c[1]) for c in arena.lane_cells("floor")) if "floor" in arena.lanes else set()
    traps = [n for n in sorted(arena.reachable) if (n[0], n[1]) not in lane and not is_pinched_node(n)
             and not any((c[0], c[1]) in lane and not is_pinched_node(c) for c in _vendor_times(arena, {n: 0.0}))]
    for n in traps:
        _err(errors, "trampa: desde la celda (%d, %d) no se vuelve al suelo de la arena" % (n[0], n[1]), n[1], n[0])
    report["final_traps"] = len(traps)
    standing = [n for n in sorted(arena.reachable) if not is_pinched_node(n)]
    pinched = [n for n in sorted(arena.reachable) if is_pinched_node(n)]
    floor_row = int(ab.get("floor_row", 9))
    moves = boss.get("moves", {})

    # B y C.
    _final_telegraphs(boss, rules, errors, report)
    _final_legibility(boss, root, errors, warnings, report)

    # D. Fase 1: el hueco del «Recalculando».
    xr = ab.get("x_range", [1, 15])
    floor_cells = [n for n in standing if n[1] == floor_row and int(xr[0]) <= n[0] <= int(xr[1])]
    missing_cols = [c for c in range(int(xr[0]), int(xr[1]) + 1)
                    if not any(abs(n[0] - c) <= 1 for n in floor_cells)]
    if missing_cols:
        _err(errors, "fase 1: columnas de x_range sin celda del suelo a tiro de pulso de la copia: %s" % missing_cols)
    d_max = max(float(moves.get("edge", {}).get("over_tiles", 2.0)),
                float(moves.get("pound", {}).get("radius_tiles", 1.5)) + 0.5) * T
    reach = rules.pulse_radius + 16.0
    approach = max(d_max - reach, 0.0) / rules.run_speed
    d_out = []
    for lap, entry in sorted(laps.items(), key=lambda kv: int(kv[0])):
        recalc = float(entry.get("recalc_s", 1.5))
        stun = float(entry.get("stun_s", 2.0))
        need = k * (approach + rules.pulse_pose_s)
        if need > recalc + EPS:
            _err(errors, "vuelta %s fase 1: el «Recalculando» de %.2f s no cubre k x (acercarse %.2f s + pulso) = "
                         "%.2f s" % (lap, recalc, approach, need))
        need_stun = k * (rules.laser_pose_s + 0.25)
        if need_stun > stun + EPS:
            _err(errors, "vuelta %s fase 1: aturdida %.2f s no da para k x laser (%.2f s)" % (lap, stun, need_stun))
        d_out.append({"lap": lap, "recalc_s": recalc, "need_s": round(need, 3), "stun_s": stun,
                      "need_stun_s": round(need_stun, 3), "d_max_tiles": round(d_max / T, 2)})
    report["final_duel"] = d_out

    # E. Fase 2: conectores.
    cables = boss.get("cables", {})
    reveal = float(cables.get("reveal_tiles", 4.5)) * T
    c_out = []
    for c in cables.get("list", []):
        rect = [float(v) for v in c.get("rect", [0, 0, 0, 0])]
        center = (rect[0] + rect[2] / 2.0, rect[1] + rect[3] / 2.0)
        gesture = c.get("gesture")
        found = [n for n in sorted(arena.reachable)
                 if math.hypot(_body_center(arena, n)[0] - center[0], _body_center(arena, n)[1] - center[1]) <= reveal]
        if not found:
            _err(errors, "fase 2: el conector %s no se encuentra con el Debug desde ninguna celda" % c.get("id"))
        cells = []
        if gesture == "compress_touch":
            for n in pinched:
                fx, fy = arena.feet(n)
                bx, by, bw, bh = fx - 16.0, fy - 40.0, 32.0, 40.0
                if bx < rect[0] + rect[2] and rect[0] < bx + bw and by < rect[1] + rect[3] and rect[1] < by + bh:
                    cells.append(n)
        elif gesture == "pulse":
            cells = [n for n in standing if any(_pulse_to_rect(arena, n, f, rect) for f in (1.0, -1.0))]
        elif gesture == "ground_pound":
            cells = [n for n in standing if _ground_pound_hits(arena, n, rect)]
        elif gesture == "laser_window":
            wr = [float(v) for v in c.get("window_rect", [64, 192, 14, 192])]
            cells = [n for n in standing if _laser_to_rect(arena, n, -1.0, wr)]
        else:
            _err(errors, "fase 2: gesto desconocido %s en el conector %s" % (gesture, c.get("id")))
        if not cells:
            _err(errors, "fase 2: el conector %s no se corta con su gesto (%s) desde ninguna celda alcanzable"
                 % (c.get("id"), gesture))
        c_out.append({"id": c.get("id"), "gesture": gesture, "cells": len(cells), "found_from": len(found)})
    gestures = [c.get("gesture") for c in cables.get("list", [])]
    if len(set(gestures)) != len(gestures):
        _err(errors, "fase 2: cada conector se corta con un gesto distinto")
    report["final_cables"] = c_out

    # F. Fase 3: aparatos.
    ap = boss.get("airplane", {})
    sw_cfg = load_json(os.path.join(root, "data", "world6_objects.json")).get("airplane_switch", {})
    hit = [float(v) for v in sw_cfg.get("hit_rect", [8, 8, 48, 120])]
    objs = {o.get("params", {}).get("id"): o for o in level.get("objects", []) if o.get("type") == "airplane_switch"}
    m = ab.get("mirror", [19, 6, 3])
    mirror_rect = (float(m[0]) * T, float(m[1]) * T, T, float(m[2]) * T)
    x_lo, x_hi = (float(xr[0]) + 0.5) * T, (float(xr[1]) + 0.5) * T
    acting = max(float(v.get("act_s", 0.3)) for v in moves.values()) if moves else 0.0
    first_moves = []
    for sid in boss.get("phase_series", {}).get("3", []):
        first = (boss.get("series", {}).get(sid) or [None])[0]
        if first:
            mv = moves.get(first, {})
            first_moves.append(float(mv.get("prep_s", 0.0)) + float(mv.get("warn_frames", 9)) / anim_fps(boss))
    if "C" in boss.get("phase_series", {}).get("3", []):
        _err(errors, "fase 3: la copia nunca usa el Sismo (serie C) en esta fase")
    f_out = []
    for dev_id in ap.get("devices", []):
        o = objs.get(dev_id)
        if o is None:
            _err(errors, "fase 3: falta el aparato %s en la arena" % dev_id)
            continue
        params = o.get("params", {})
        if not params.get("blocks_attacks"):
            _err(errors, "fase 3: el aparato %s no bloquea ataques (blocks_attacks)" % dev_id, o["y"], o["x"])
        if params.get("armed", True):
            _err(errors, "fase 3: el aparato %s debe empezar inerte (armed false)" % dev_id, o["y"], o["x"])
        radius = float(params.get("radius_tiles", sw_cfg.get("radius_tiles", 4))) * T
        active = float(params.get("active_s", sw_cfg.get("active_s", 6.0)))
        cx, cy = (o["x"] + 0.5) * T, o["y"] * T
        rect = (o["x"] * T + hit[0], o["y"] * T + hit[1] - T, hit[2], hit[3])
        inside = []
        for n in standing:
            bx, by = _body_center(arena, n)
            if math.hypot(bx - cx, by - cy) > radius:
                continue
            if any(_pulse_to_rect(arena, n, f, rect) for f in (1.0, -1.0)):
                inside.append(n)
        if not inside:
            _err(errors, "fase 3: el aparato %s no se enciende con el pulso desde una celda dentro de su zona" % dev_id,
                 o["y"], o["x"])
        need = k * (acting + float(boss.get("doubt_s", 0.3)) + (max(first_moves) if first_moves else 0.0))
        if need > active + EPS:
            _err(errors, "fase 3: la serie al vacio del %s no cae dentro de la zona: k x %.2f s > %.2f s"
                 % (dev_id, need / k, active))
        margin = float(ap.get("void_margin_tiles", 1.0)) * T
        sides = [x for x in (cx - radius - margin, cx + radius + margin) if x_lo <= x <= x_hi]
        if not sides:
            _err(errors, "fase 3: el punto del vacio del %s no cabe en el cuarto por ningun lado" % dev_id)
        mx = min(max(cx, mirror_rect[0]), mirror_rect[0] + mirror_rect[2])
        my = min(max(cy, mirror_rect[1]), mirror_rect[1] + mirror_rect[3])
        if math.hypot(cx - mx, cy - my) < radius - EPS:
            _err(errors, "fase 3: la zona del %s toca el espejo de la pared" % dev_id)
        f_out.append({"id": dev_id, "safe_cells": len(inside), "void_need_s": round(need, 3), "active_s": active,
                      "void_sides": len(sides)})
    report["final_devices"] = f_out

    # G. Energia torpe.
    drain = rules.debug_drain * float(level.get("debug_drain_scale", 1.0))
    top = 100.0
    e_out = []
    for lap, entry in sorted(laps.items(), key=lambda kv: int(kv[0])):
        lm = model.get("laps", {}).get(lap, {})
        min_margin = float(model.get("min_margin", 30.0))
        dashes = lm.get("dashes", [3, 0, 3])
        missed = int(lm.get("lasers_missed", 1))
        p1 = (1 + missed) * 10.0 + float(dashes[0]) * 10.0
        p2 = float(lm.get("debug_s_per_cable", 4.0)) * drain + 2.0 * 10.0 + float(dashes[1]) * 10.0
        p3 = float(dashes[2]) * 10.0
        peak = max(p1, p2, p3)
        if peak > top - min_margin + EPS:
            _err(errors, "vuelta %s: el pico de energia torpe (%.0f) deja menos de %g de margen" % (lap, peak, min_margin))
        e_out.append({"lap": lap, "phase_peaks": [p1, p2, p3], "peak": peak, "margin": top - peak})
    report["final_energy"] = e_out
    return {"ok": not errors, "errors": errors, "warnings": warnings, "path": [], "boss": report}


def is_pinched_node(n):
    return bool(getattr(n, "pinched", False))


def _vendor_times(arena, sources):
    """Como _travel_times, pero las bajadas cuentan la caida real (raiz(2 h / (g x fall_mult))) en vez de un
    salto por cada 2 filas: la ventana de El Vendedor empieza al bajar del techo de la maquina."""
    r = arena.rules
    T = arena.T

    def cost(a, b):
        dx = abs(a[0] - b[0]) * T / r.run_speed
        dy = b[1] - a[1]
        if dy > 0:
            fall = math.sqrt(2.0 * dy * T / (r.gravity * r.fall_mult))
            return max(dx, fall)
        return dx + math.ceil(-dy / 2.0) * CLIMB_S

    best = {n: float(t) for n, t in sources.items() if n in arena.reachable}
    heap = [(t, i, n) for i, (n, t) in enumerate(best.items())]
    heapq.heapify(heap)
    seq = len(heap)
    while heap:
        t, _, n = heapq.heappop(heap)
        if t > best.get(n, float("inf")) + EPS:
            continue
        for e in arena.model.edges(n, arena.model.initial, False):
            if max(e["h"], e["v"]) > r.limit + EPS:
                continue
            to = e["to"]
            if is_pinched_node(to) != is_pinched_node(n):
                continue
            nt = t + cost(n, to)
            if nt + EPS < best.get(to, float("inf")):
                best[to] = nt
                seq += 1
                heapq.heappush(heap, (nt, seq, to))
    return best


def format_text(path, result):
    out = []
    status = "OK" if result["ok"] else "FALLA"
    out.append("%s: %s (%d error(es), %d aviso(s))" % (path, status, len(result["errors"]), len(result["warnings"])))
    rep = result.get("boss") or {}
    if rep:
        out.append("  arena de jefe: %s; %d celdas de pie alcanzables desde P" % (rep.get("boss"),
                                                                                rep.get("reachable_cells", 0)))
        if "sweep_busy_s" in rep:
            out.append("  carriles: barrido %.2f s cada %.2f s; rafaga %.2f s cada %.2f s; nunca los dos a la vez"
                       % (rep["sweep_busy_s"], rep["sweep_interval_s"], rep["burst_busy_s"], rep["burst_every_s"]))
        if "burst_dash" in rep:
            bd = rep["burst_dash"]
            out.append("  rafaga con el dash: notificaciones cada %.2f s, el dash vuelve en %.2f s; cada una pasa en "
                       "%.2f s (invulnerable %.2f s)" % (bd["spacing_s"], bd["dash_cycle_s"], bd["pass_s"],
                                                       bd["invulnerable_s"]))
        if "charger_worst_tiles" in rep:
            out.append("  cargadores: el mas cercano a %g tiles como mucho; el segundo, a %g"
                       % (rep["charger_worst_tiles"], rep["charger_second_worst_tiles"]))
        if rep.get("telegraphs"):
            out.append("  avisos: " + "; ".join("%s %s" % (n, f) for n, f in rep["telegraphs"]))
        if "debug_world_scale" in rep:
            out.append("  mundo con el Debug: x%g (los avisos duran x%.2f en tiempo real con el Debug)"
                       % (rep["debug_world_scale"], 1.0 / max(rep["debug_world_scale"], EPS)))
        for w in rep.get("windows", []):
            out.append("  ventana fase %d en %s: %.2f s (hacen falta %.2f; recorrido %.2f s; pulso desde %d celdas, "
                       "laser desde %d)" % (w["phase"], w["spot"], w["window_s"], w["need_s"], w["travel_s"],
                                            w["pulse_cells"], w["laser_cells"]))
        for lap, p3 in sorted((rep.get("phase3") or {}).items()):
            out.append("  fase 3, vuelta %s: compas %s s, %d copias, %d lanzamientos por ronda, parpadeo %.2f"
                       % (lap, "/".join("%g" % v for v in p3["tempo_steps_s"]), p3["copies"],
                          p3["launches_per_round"], p3["blink_on_fraction"]))
        cc = rep.get("center_climb")
        if cc and cc.get("path"):
            out.append("  subida a la central (fase 3): %s (caminos: %s); %s; llega a %s; %d celda(s) para el pulso "
                       "fuera de las campanas" % (cc["path"], ", ".join(cc["paths"]), "; ".join(cc["moves"][-2:]),
                                                  list(cc["landing"]), cc["safe_pulse_cells"]))
            for lap, c in sorted(cc["laps"].items()):
                out.append("    vuelta %s: lateral encendida %.2f s (margen %.2f s tras aterrizar y despegar antes del "
                           "aviso), espera %.2f s; ventana %.2f s (hacen falta %.2f)"
                           % (lap, c["on_s"], c["margin_s"], c["wait_s"], c["window_s"], c["need_s"]))
        for row in rep.get("clips", []):
            out.append("  fase %d (x%g): %s" % (row["phase"], row["speed_scale"], "; ".join(
                "%s aviso %d cuadros del mundo, %s" % c for c in row["clips"])))
        cv = rep.get("conveyor")
        if cv:
            out.append("  cinta: %d tarjetas por columna cada %.2f tiles a %g px/s; util de %.0f a %.0f px sobre el suelo "
                       "(barra a %.0f); espera maxima %.2f s del mundo a x1; tarjetas del modelo en la fila %d"
                       % (cv["cards"], cv["spacing_px"] / 64.0, cv["speed_px_s"], cv["lo_px"], cv["hi_px"],
                          cv["bar_rise_px"], cv["worst_wait_s"], cv["snapshot_row"]))
        if "bar_cells" in rep:
            out.append("  barra: %d de %d celdas alcanzables por la cinta; cabezal en marcha durante el golpe: %s px"
                       % (rep["bar_cells"][0], rep["bar_cells"][1],
                          ", ".join("vuelta %s %g" % kv for kv in sorted(rep.get("playhead_drift_px", {}).items()))))
        if rep.get("laser"):
            la = rep["laser"]
            out.append("  laser a la pantalla: slots %s; desde %d celdas de la barra y %d de %d del suelo"
                       % (", ".join("%s %s" % (k, "si" if v else "NO") for k, v in sorted(la["slots"].items())),
                          la["bar_cells"], la["floor_cells"], la["floor_total"]))
        for w in rep.get("aw_windows", []):
            out.append("  ventana vuelta %s fase %d: %.2f s; desde la barra hacen falta %.2f (recorrido %.2f s); desde el "
                       "suelo %.2f (espera a la tarjeta %.2f s)%s" % (w["lap"], w["phase"], w["window_s"], w["need_bar_s"],
                                                                     w["travel_bar_s"], w["need_floor_s"], w["card_wait_s"],
                                                                     "" if w["floor_required"] else " [solo informa]"))
        cf = rep.get("cur_flash")
        if cf:
            out.append("  flash (aviso %.2f s): %s" % (cf["warn_s"], "; ".join(
                "desde %s %d celdas tapadas, %.2f s desde el peor suelo" % (n, v["covered"], v["worst_s"] or 0.0)
                for n, v in cf["sources"].items())))
            fl = rep["cur_floor_filter"]
            out.append("  filtro de suelo (entra en %.2f s): %s" % (fl["enter_s"], "; ".join(
                "vuelta %s %s, celda sin pincho a %.2f s" % (lap, v["mode"], v["worst_s"]) for lap, v in sorted(fl["laps"].items()))))
            cr = rep["cur_crop"]
            out.append("  recorte: salir andando %.2f s (aviso %.2f s); el dash cruza %g px de %g" % (
                cr["walk_s"], cr["warn_s"], cr["dash_px"], cr["escape_px"]))
            out.append("  plataformas de likes: %d de %d celdas alcanzables; lente %s" % (
                rep["platform_cells"][0], rep["platform_cells"][1], "; ".join(
                    "%s: pulso desde %d celdas, laser desde %d" % (s, v["pulse_cells"], v["laser_cells"])
                    for s, v in sorted(rep["cur_reach"].items()))))
        for w in rep.get("cur_windows", []):
            out.append("  ventana vuelta %s fase %d desde %s (k = %g): %.2f s; hacen falta %.2f (recorrido %.2f s%s)" % (
                w["lap"], w["phase"], w["from"], w["k"], w["window_s"], w["need_s"], w["travel_s"],
                "; giro del cazador %.2f s" % w["turn_s"] if "turn_s" in w else ""))
            if "miss_need_s" in w:
                out.append("    con una diagonal fallada (x%g): hacen falta %.2f (reintento %.2f s)" % (
                    w["miss_k"], w["miss_need_s"], w["retry_s"]))
        ch = rep.get("cur_hunter")
        if ch:
            out.append("  cazador (fase 2): reposo %s, esquinas %s; %d celda(s) de pie (%s); giro %.2f s por paso, congelado "
                       "%.2f s" % (ch["rest"], ", ".join("%s %s" % kv for kv in sorted(ch["corners"].items())),
                                   len({tuple(c[0]) for c in ch["cells"]}),
                                   ", ".join(sorted({"%s %s" % (c[2], c[0]) for c in ch["cells"]})), ch["turn_s"],
                                   ch["freeze_s"]))
        cfr = rep.get("cur_frames")
        if cfr:
            out.append("  marcos que se cierran (aviso + cierre %.2f s): %s" % (cfr["close_s"], "; ".join(
                "%s, marco pequeno %s libre, peor celda %s a %.2f s (a %d tiles)" % (s, v["rect"], v["worst_cell"],
                                                                                     v["worst_s"], v["max_tiles"])
                for s, v in sorted(cfr["sides"].items()))))
        sd = rep.get("seen_dodge")
        if sd:
            out.append("  esquivar: columna de una burbuja que cae %.2f s andando (aviso %.2f); zona %.2f s (aviso %.2f); "
                       "embestida pasa en %.2f s (dash %.2f s) y su borde de arriba a %g px (salto %g)" % (
                           sd["bubble_walk_s"], sd["bubble_warn_s"], sd["zone_walk_s"], sd["zone_warn_s"],
                           sd["charge_pass_s"], sd["dash_invulnerable_s"], sd["charge_top_px"], sd["jump_px"]))
            s2 = rep["seen_phase2"]
            out.append("  fase 2: escudo a tiro de pulso desde %d celda(s) de burbuja fija %s y %d del suelo; Stickers a "
                       "tiro de pulso desde %d celda(s) del suelo; subir %s s + pulsos %.2f s (%d capa(s); tandas cada "
                       "%g s)" % (len(s2["shield_cells"]), s2["shield_cells"], s2["floor_cells"], len(s2["clean_cells"]),
                                  "?" if s2["climb_s"] is None else "%.2f" % s2["climb_s"], s2["pulse_cycle_s"],
                                  s2["shield_layers"], s2["sticker_interval_s"]))
            s3 = rep["seen_phase3"]
            out.append("  fase 3: «escribiendo…» a tiro de pulso desde %d celda(s) del suelo y %d de burbuja fija; "
                       "aturdido a tiro desde %s; mensaje %g s (se espera: nada ataca)" % (
                           s3["typing_floor_cells"], s3["typing_bubble_cells"],
                           ", ".join("%s %d" % kv for kv in sorted(s3["stun_cells"].items())), s3["message_freeze_s"]))
        for w in rep.get("seen_windows", []):
            out.append("  ventana vuelta %s fase %d desde %s (k = %g, %s): %.2f s; hacen falta %.2f (recorrido %.2f s)" % (
                w["lap"], w["phase"], w["from"], w["k"], "Debug ya activo" if w["strategy"] == "debug_on" else "con el Debug",
                w["window_s"], w["need_s"], w["travel_s"]))
        vd = rep.get("vendor_dodge")
        if vd:
            out.append("  esquivar: columna de una moneda %.2f s andando (aviso %.2f)" % (vd["coin_walk_s"], vd["coin_warn_s"]))
            for lap, p1 in sorted(rep["vendor_phase1"].items()):
                out.append("  fase 1, vuelta %s: buenas %s, trampas %s; %s (la plataforma dura %g s)" % (
                    lap, "/".join(p1["good"]), "/".join(p1["traps"]), "; ".join(
                        "%s: %s, etiqueta a tiro desde %d celda(s), de pagar al techo %s s, «Cancelar» desde %d celda(s)"
                        % (sd, v["platform"], v["pay_cells"], "?" if v["pay_to_roof_s"] is None else "%.2f" % v["pay_to_roof_s"],
                           v["core_cells"]) for sd, v in sorted(p1["sides"].items())), p1["life_s"]))
            p2 = rep["vendor_phase2"]
            out.append("  fase 2: tunel de la bandeja %.2f s comprimido; procesando %g s; %s" % (
                p2["tunnel_s"], p2["refund_s"], "; ".join("tanda %d: ticket en %s (%s), se abre desde %d celda(s)%s" % (
                    b["batch"], b["ticket"], b["side"], b["openers"],
                    ", espera %.1f s a que la boca quede libre" % b["mouth_wait_s"] if b["mouth_wait_s"] else "")
                    for b in p2["batches"])))
            p3 = rep["vendor_phase3"]
            for sd, v in sorted(p3["sides"].items()):
                parts = []
                rt = v["routes"]
                if "embestida" in rt:
                    parts.append("Embestida desde %s (%.2f s; aterriza en %s) peor %.2f s" % (
                        rt["embestida"]["from"], rt["embestida"]["seconds"], rt["embestida"]["land_px"],
                        rt["embestida"]["worst_s"]))
                if "filo" in rt:
                    parts.append("Filo desde %s (%d tramo(s), pies entre %s y %s px) peor %.2f s" % (
                        [list(n) for n in rt["filo"]["from"]], rt["filo"]["sweeps"], rt["filo"]["feet_y"][0],
                        rt["filo"]["feet_y"][1], rt["filo"]["worst_s"]))
                out.append("  fase 3 (%s): ranura %s; tiron alejandose %g px/s; %s" % (
                    sd, p3["slot_px"], p3["pull_run_px_s"], "; ".join(parts) or "sin caminos"))
            vt = rep["vendor_tokens"]
            out.append("  fichas: %d al empezar, %d por plataforma (+%d por caja buena); fase 1 torpe: %s" % (
                vt["start"], vt["cost"], vt["good_box_bonus"], ", ".join(
                    "vuelta %s paga %d (sobran %d)" % (lap, v["need"], v["spare"]) for lap, v in sorted(vt["laps"].items()))))
        for p, leg in sorted((rep.get("master_legibility") or {}).items()):
            out.append("  fase %s, legibilidad: llave %s, señal «%s», pista cada %s s: %s" % (
                p, leg["key"], leg["label"], leg["hint_repeat_s"], "las cuatro reglas" if leg["ok"] else "INCOMPLETA"))
        mk = rep.get("master_kernel")
        if mk:
            c = mk.get("ceiling", {})
            if c:
                out.append("  Kernel, replica del techo: %d celda(s) que la alcanzan bajada, %d para el golpe; cadena %s"
                           % (c.get("low_cells", 0), c.get("pound_cells", 0), ", ".join(
                               "%.2f/%.2f s" % (x["need_s"], x["reconnect_s"]) for x in c.get("chain", []))))
            m2 = mk.get("mirror", {})
            if m2:
                out.append("  Kernel, espejo: huecos %s, copias a %s s; %s" % (", ".join(m2.get("slots", [])), "/".join(
                    "%g" % d for d in m2.get("copy_delays_s", [])), ", ".join(
                    "ventana %g s cubre %.2f s" % (x["window_s"], x["need_s"]) for x in m2.get("windows", []))))
            d3 = mk.get("defrag", {})
            if d3:
                out.append("  Kernel, sector %d con nodo de sesion: interruptor a %.1f tiles, %d celda(s) de pulso, "
                           "ciclo %.2f s de %.2f s" % (d3.get("sector", 1), d3.get("distance_tiles", 0),
                                                       d3.get("switch_cells", 0), d3.get("need_s", 0),
                                                       d3.get("period_s", 0)))
        for r in rep.get("master_replicas", []):
            out.append("  replicas, vuelta %s: de la %d a la %d %.2f s (con k y dos pulsos %.2f s; reconexion %g s)" % (
                r["lap"], r["from"], r["to"], r["travel_s"], r["need_s"], r["reconnect_s"]))
        if rep.get("master_defrag"):
            md = rep["master_defrag"]
            out.append("  fase 3: %d celda(s) del suelo fuera de las columnas; Sismo %.2f s; sectores %g s; columna %.2f s"
                       % (md["safe_cells"], md["quake_s"], md["lit_s"], md["column_s"]))
        if rep.get("final_laps"):
            out.append("  jefe final por vueltas: %s" % ", ".join(
                "%s %s" % ({"1": "Caché", "2": "Kernel", "3": "Raíz"}[k], v) for k, v in sorted(rep["final_laps"].items())))
        for p, leg in sorted((rep.get("final_legibility") or {}).items()):
            out.append("  fase %s, legibilidad: llave %s, señal «%s», pista cada %s s: %s" % (
                p, leg["key"], leg["label"] or "-", leg["hint_repeat_s"], "completa" if leg["ok"] else "INCOMPLETA"))
        for d in rep.get("final_duel", []):
            out.append("  fase 1, vuelta %s: «Recalculando» %.2f s (hacen falta %.2f; la copia acaba a %.2f tiles como "
                       "mucho); aturdida %.2f s (hacen falta %.2f)" % (d["lap"], d["recalc_s"], d["need_s"],
                                                                     d["d_max_tiles"], d["stun_s"], d["need_stun_s"]))
        for c in rep.get("final_cables", []):
            out.append("  fase 2, conector %s (%s): %d celda(s) que lo cortan; se encuentra desde %d" % (
                c["id"], c["gesture"], c["cells"], c["found_from"]))
        for d in rep.get("final_devices", []):
            out.append("  fase 3, %s: %d celda(s) seguras que lo encienden; serie al vacio en %.2f s (con k) de %g s; "
                       "vacio por %d lado(s)" % (d["id"], d["safe_cells"], d["void_need_s"], d["active_s"], d["void_sides"]))
        for e in rep.get("final_energy", []):
            out.append("  energia torpe, vuelta %s: picos por fase %s; pico %.0f (margen %.0f)" % (
                e["lap"], "/".join("%.0f" % v for v in e["phase_peaks"]), e["peak"], e["margin"]))
        for w in rep.get("master_windows", []):
            out.append("  ventana vuelta %s fase %d desde %s (k = %g): %.2f s; hacen falta %.2f (recorrido %.2f s)" % (
                w["lap"], w["phase"], w["from"], w["k"], w["window_s"], w["need_s"], w["travel_s"]))
        for w in rep.get("vendor_windows", []):
            out.append("  ventana vuelta %s fase %d desde %s (k = %g, %s): %.2f s; hacen falta %.2f (recorrido %.2f s)" % (
                w["lap"], w["phase"], w["from"], w["k"], "Debug ya activo" if w["strategy"] == "debug_on" else "con el Debug",
                w["window_s"], w["need_s"], w["travel_s"]))
        for lap, m in sorted((rep.get("mark") or {}).items()):
            out.append("  marca, vuelta %s: %g s del mundo (%g s reales con el Debug); caben %d laser(es) sin el Debug "
                       "y %d con el; la peor ventana torpe pide %d" % (lap, m["mark_s"], m["real_with_debug_s"],
                                                                      m["shots"], m["shots_with_debug"], m["need"]))
            if "pause_hits" in m:
                out[-1] += "; cada pausa acaba tras %d impacto(s) de laser (pause_hits)" % m["pause_hits"]
            if "mark_hits" in m:
                out[-1] += "; %d golpe(s) por marca (mark_hits); fase 2, con el cazador congelado: %d" % (
                    m["mark_hits"], m["phase2_shots"])
        rv = rep.get("ray_volleys")
        if rv:
            out.append("  rayos en tandas: %s (respiro de %g s del mundo entre tandas, /speed_scale)"
                       % ("; ".join("vuelta %s fases %s" % (lap, "/".join(str(v) for v in vols))
                                    for lap, vols in sorted(rv["laps"].items())), rv["gap_s"]))
        for lap, scen in sorted((rep.get("energy") or {}).items()):
            for name, e in scen.items():
                peaks = " / ".join("%g (%g)" % (ph["peak"], ph["margin"]) for ph in e["phases"])
                out.append("  energia vuelta %s, %s (max %g, Debug %g/s, laser %g x%d, dash %g): picos torpes %s; "
                           "gasto %g, %d cargas, desvio %g s" % (lap, name, e["energy_max"], e["debug_drain_per_s"],
                                                                 e["laser_cost"], e["laser_damage"], e["dash_cost"],
                                                                 peaks, e["total_spend"], e["total_charges"],
                                                                 e["total_detour_s"]))
    ak = rep.get("kernel") if rep else None
    if ak:
        a = ak["aim"]
        out.append("  Kernel, mira de Aviso: bloqueo %g cuadros, mira %g cuadros, salir del rayo %g s, fase 1 cada %g s"
                   % (a["lock_frames"], a["aim_frames"], a["step_out_s"], a["every_s"]))
        sm = ak["summon"]
        out.append("  Kernel, invocaciones: %d sitios (pulso desde %s celdas), tope %d" % (
            sm["spots"], "/".join(str(n) for n in sm["pulse_cells"]), sm["max_alive"]))
        co = ak["corrupt"]
        out.append("  Kernel, arena corrupta: aviso %g s, activa %g s; %s" % (co["warn_s"], co["active_s"], "; ".join(
            "turno %d %s: suelo seguro %d tiles, salir %g s" % (t["turn"], "+".join(t["zones"]), t["safe_run_tiles"],
                                                              t["worst_exit_s"]) for t in co["turns"])))
        for w in ak.get("windows", []):
            out.append("  Kernel, ventana fase %d en %s: %.2f s (hacen falta %.2f; recorrido %.2f s)"
                       % (w["phase"], w["spot"], w["window_s"], w["need_s"], w["travel_s"]))
        for lap, m in sorted(ak.get("mark", {}).items()):
            out.append("  Kernel, marca: %g s del mundo, %d golpes por marca; caben %d laser(es), la peor ventana torpe "
                       "pide %d" % (m["mark_s"], ak.get("mark_hits", 0), m["shots"], m["need"]))
        for lap, scen in sorted((ak.get("energy") or {}).items()):
            for name, e in scen.items():
                peaks = " / ".join("%g (%g)" % (ph["peak"], ph["margin"]) for ph in e["phases"])
                out.append("  Kernel, energia (4 fases), %s: picos torpes %s; gasto %g, %d cargas" % (
                    name, peaks, e["total_spend"], e["total_charges"]))
    apk = rep.get("autoplay_kernel") if rep else None
    if apk:
        s = apk["stories"]
        out.append("  Kernel, Historias: %d, aviso %g s, fuera %g s; salir en el peor caso %s" % (
            s["segments"], s["warn_s"], s["off_s"],
            ", ".join("fase %s %g s" % (p, t) for p, t in sorted(s["worst_exit_s"].items()))))
        r = apk["rec"]
        out.append("  Kernel, REC: «▶» %g cuadros, apartarse %g s, grabacion %g s, vueltas %s" % (
            r["play_delay_frames"], r["dodge_s"], r["record_s"], "/".join(str(v) for v in r["loops_per_phase"])))
        u = apk["upload"]
        out.append("  Kernel, Subida: %d parejas (%d en la barra); hueco desde la barra %g s (llegan a %g s), desde el "
                   "suelo %g s (llegan a %g s)" % (u["pairs"], u["bar_pairs"], u["worst_bar_s"], u["bar_budget_s"],
                                                   u["worst_floor_s"], u["floor_budget_s"]))
        for w in apk.get("windows", []):
            out.append("  Kernel, ventana fase %d: %.2f s; desde la barra hacen falta %.2f (recorrido %.2f s)"
                       % (w["phase"], w["window_s"], w["need_bar_s"], w["travel_bar_s"]))
        for lap, m in sorted(apk.get("mark", {}).items()):
            out.append("  Kernel, pausa: %g s del mundo; caben %d laser(es), la peor ventana torpe pide %d"
                       % (m["mark_s"], m["shots"], m["need"]))
        for lap, scen in sorted((apk.get("energy") or {}).items()):
            for name, e in scen.items():
                peaks = " / ".join("%g (%g)" % (ph["peak"], ph["margin"]) for ph in e["phases"])
                out.append("  Kernel, energia (4 fases), %s: picos torpes %s; gasto %g, %d cargas" % (
                    name, peaks, e["total_spend"], e["total_charges"]))
    sc = rep.get("seen_chargers") if rep else None
    if sc:
        out.append("  cargadores: %d, %s; Debug x%g; ciclos entre ventanas por fase: %s" % (
            sc["count"], ", ".join("vuelta %s %g s" % (lap, v["cooldown_s"]) for lap, v in sorted(sc["laps"].items())),
            sc["debug_drain_scale"], "; ".join("vuelta %s %s s" % (lap, " / ".join("%g" % c for c in v["cycles_s"]))
                                                for lap, v in sorted(sc["laps"].items()))))
    cc = rep.get("cur_chargers") if rep else None
    if cc:
        out.append("  cargadores: %d, %s; Debug x%g; ciclos entre ventanas por fase: %s" % (
            cc["count"], ", ".join("vuelta %s %g s" % (lap, v["cooldown_s"]) for lap, v in sorted(cc["laps"].items())),
            cc["debug_drain_scale"], "; ".join("vuelta %s %s s" % (lap, " / ".join("%g" % c for c in v["cycles_s"]))
                                                for lap, v in sorted(cc["laps"].items()))))
        li = rep["cur_likes"]
        out.append("  likes al empezar cada fase >= %d (umbral de las plataformas %s)" % (
            li["min_likes"], "/".join(str(t) for t in li["thresholds"])))
    for e in result["errors"]:
        where = ""
        if e.get("row") is not None and e.get("col") is not None:
            where = "fila %d, columna %d: " % (e["row"], e["col"])
        out.append("  ERROR: " + where + e["message"])
    for w in result["warnings"]:
        out.append("  aviso: " + w["message"])
    return "\n".join(out)


def main(argv):
    parser = argparse.ArgumentParser(description="Valida una arena de jefe (kind boss).")
    parser.add_argument("levels", nargs="+")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--upgrades", default="")
    args = parser.parse_args(argv[1:])
    failed = False
    outputs = {}
    import validate_level_schema
    for path in args.levels:
        level = load_json(path)
        schema = validate_level_schema.validate_level(level, ROOT)
        if schema:
            result = {"ok": False, "errors": [{"message": "esquema: " + e, "row": None, "col": None, "object": None}
                                              for e in schema], "warnings": [], "path": []}
        else:
            ups = [u.strip() for u in args.upgrades.split(",") if u.strip()]
            result = validate_arena(level, upgrades=ups)
        failed = failed or not result["ok"]
        if args.json:
            outputs[path] = result
        else:
            print(format_text(path, result))
    if args.json:
        print(json.dumps(outputs, ensure_ascii=False, indent=1, default=list))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
