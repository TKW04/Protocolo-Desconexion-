"""Scroll forzado del Mundo 2 para el validador (2026-10-22, paso 9 de docs/propuesta-mundo-2.md §7.1).

ScrollSim reproduce scripts/player/scroll_camera.gd (ScrollCamera) con la seccion `scroll` del nivel y
data/camera_scroll.json: el borde de abajo de la vista sube en tiempo del mundo con la velocidad del tramo
(stages, por la fila del borde de abajo; default_speed_tiles_s fuera), se para en el inicio hasta que los
pies de Isak suben por encima de start_resume_row, en cada parada (stops) hasta que suben por encima de su
resume_row (salvo las paradas `respawn_only`, que solo cuentan al reaparecer) y arriba del todo; las inversiones (reverses) lo hacen bajar duration_s (con `trigger`, zona de celdas
[columna, fila, ancho, alto], las arma Isak al entrar con los pies y empiezan reverse_warn_s despues; at_row es el
respaldo; 2-3, paso 14). El plan del camino
(tools/level_plan.py, check_scroll) lo avanza con los pies de Isak cuadro a cuadro.

Camara por secciones (camera.vertical "sections", 2026-11-03, paso 6 de docs/propuesta-mundo-6.md; como
scripts/player/section_camera.gd): el scroll solo vive en la banda scroll.section = [y_from, y_to]. Fuera (o en la
parada de entrada) no hay borde que dane ni techo de carga; al entrar los pies en la banda arranca parado con el
borde de abajo en el de la banda; arriba se para con el borde de arriba de la vista en y_from; al salir por arriba
la banda queda hecha; si baja desde la parada de entrada, vuelve a estar pendiente.
"""
import json
import math
import os

VIEW_H = 720.0


def _band_reveal(root):
    """band_top_reveal_px de data/camera_sections.json (2026-11-04): la parada de arriba de la banda deja ver esos px
    por encima de y_from (el techo de salida), como scripts/player/scroll_camera.gd."""
    path = os.path.join(root, "data", "camera_sections.json")
    if not os.path.exists(path):
        return 0.0
    with open(path, encoding="utf-8") as handle:
        return float(json.load(handle).get("band_top_reveal_px", 0.0))


def load_config(root):
    with open(os.path.join(root, "data", "camera_scroll.json"), encoding="utf-8") as handle:
        return json.load(handle)


class ScrollSim:
    def __init__(self, level, root, tile=64.0, view_h=VIEW_H):
        cfg = load_config(root)
        self.cfg = cfg
        self.T = float(tile)
        self.view_h = float(view_h)
        scroll = level.get("scroll", {})
        rows = len(level["grid"])
        self.level_bottom = rows * self.T
        self.default_speed = float(scroll.get("default_speed_tiles_s", 0.5)) * self.T
        self.stages = [(float(s["y_from"]) * self.T, (float(s["y_to"]) + 1.0) * self.T,
                        float(s["speed_tiles_s"]) * self.T) for s in scroll.get("stages", [])]
        self.stops = sorted(({"id": str(s["id"]), "line": (float(s["at_row"]) + 1.0) * self.T,
                              "resume": float(s["resume_row"]) * self.T, "done": False,
                              "respawn_only": bool(s.get("respawn_only", False))}
                             for s in scroll.get("stops", [])), key=lambda s: -s["line"])
        self.reverses = [{"line": (float(r["at_row"]) + 1.0) * self.T, "duration": float(r["duration_s"]),
                          "speed": float(r["speed_tiles_s"]) * self.T, "done": False, "armed": -1.0,
                          "zone": tuple(float(v) * self.T for v in r["trigger"]) if r.get("trigger") else None}
                         for r in scroll.get("reverses", [])]
        self.reverse_warn_s = float(cfg.get("reverse_warn_s", 1.0))
        self.start_line = min((float(scroll["start_bottom_row"]) + 1.0) * self.T, self.level_bottom) \
            if "start_bottom_row" in scroll else self.level_bottom
        self.start_resume = float(scroll.get("start_resume_row", 0)) * self.T
        self.ceiling_px = float(cfg.get("ceiling_above_view_px", 128.0))
        self.band = None
        self.band_reveal = 0.0
        section = scroll.get("section")
        if level.get("camera", {}).get("vertical") == "sections" and isinstance(section, list) and len(section) == 2:
            self.band = (float(section[0]) * self.T, (float(section[1]) + 1.0) * self.T)
            self.band_reveal = _band_reveal(root)
            self.level_bottom = self.band[1]
            self.start_line = min((float(scroll["start_bottom_row"]) + 1.0) * self.T, self.band[1]) \
                if "start_bottom_row" in scroll else self.band[1]
        self.mode = "tower" if self.band else "scroll"
        self.done = False
        self.restart()

    def restart(self):
        for s in self.stops:
            s["done"] = False
        for r in self.reverses:
            r["done"] = False
            r["armed"] = -1.0
        self.bottom = self.start_line
        self.parked = -1
        self.reversing = -1
        self.reverse_left = 0.0
        self.started_at = None
        self.time = 0.0

    @property
    def top(self):
        return self.bottom - self.view_h

    def top_limit(self):
        if self.band:
            return max(self.band[0] - self.band_reveal, 0.0) + self.view_h
        return self.view_h

    def active(self):
        """Borde que dana y techo de carga activos (con banda: scroll encendido y fuera de la parada de entrada)."""
        return self.band is None or (self.mode == "scroll" and self.parked != -1)

    def _band_update(self, feet):
        top, bot = self.band
        if self.mode == "tower":
            if not self.done and top <= feet < bot:
                time, started = self.time, self.started_at
                self.restart()
                self.time, self.started_at = time, started
                self.mode = "scroll"
            elif feet < top:
                self.done = True
        elif feet < top:
            self.done = True
            self.mode = "tower"
        elif feet > bot and self.parked == -1:
            self.mode = "tower"

    def speed_at(self, bottom):
        row_line = bottom - 0.5
        for top, bot, speed in self.stages:
            if top <= row_line <= bot:
                return speed
        return self.default_speed

    def damaging_edge(self):
        return "top" if self.reversing >= 0 else "bottom"

    def ceiling(self):
        """y minima de la cabeza (techo de carga), -inf al invertir."""
        if not self.active():
            return -math.inf
        return -math.inf if self.reversing >= 0 else self.top - self.ceiling_px

    def move_ceiling(self, to_feet, hh):
        """Techo de carga para un movimiento que acaba con los pies en `to_feet`: con banda (secciones), si sale de
        ella por arriba, el techo solo cuenta mientras los pies siguen dentro."""
        ceiling = self.ceiling()
        if self.band is not None and to_feet < self.band[0]:
            # Al cruzar los pies el borde de arriba de la banda la cabeza esta en band_top - hh: si el techo ya no
            # llega ahi, el resto del arco va por la torre (sin techo); si no, hay que esperar al scroll.
            return -math.inf if ceiling <= self.band[0] - hh + 1e-6 else ceiling
        return ceiling

    def _start_reverse(self, i):
        rev = self.reverses[i]
        rev["done"] = True
        rev["armed"] = -1.0
        self.reversing = i
        self.reverse_left = rev["duration"]
        self.parked = -2

    def step(self, feet, dt, x=None):
        """Avanza `dt` s del mundo con los pies de Isak en la y `feet` (y la x `x`, para las zonas que arman una
        inversion; sin x no se arman)."""
        self.time += dt
        if self.band:
            self._band_update(feet)
            if self.mode == "tower":
                return
        if self.parked != -2:
            resume = self.start_resume if self.parked == -1 else self.stops[self.parked]["resume"]
            if feet < resume:
                if self.parked >= 0:
                    self.stops[self.parked]["done"] = True
                elif self.started_at is None:
                    self.started_at = self.time
                self.parked = -2
            else:
                return
        if self.reversing >= 0:
            rev = self.reverses[self.reversing]
            self.bottom = min(self.bottom + rev["speed"] * dt, self.level_bottom)
            self.reverse_left -= dt
            if self.reverse_left <= 0.0:
                self.reversing = -1
            return
        for i, rev in enumerate(self.reverses):
            if rev["done"] or rev["zone"] is None:
                continue
            if rev["armed"] < 0.0:
                zx, zy, zw, zh = rev["zone"]
                if x is not None and zx <= x < zx + zw and zy <= feet - 1.0 < zy + zh:
                    rev["armed"] = self.reverse_warn_s
            else:
                rev["armed"] -= dt
                if rev["armed"] <= 0.0:
                    self._start_reverse(i)
                    return
        speed = self.speed_at(self.bottom)
        nxt = max(self.bottom - speed * dt, self.top_limit())
        for i, stop in enumerate(self.stops):
            # respawn_only (Kernel del Mundo 2, 2026-11-10): no para al cruzarla (solo al reaparecer tras morir,
            # que el plan no recorre).
            if not stop["done"] and not stop["respawn_only"] and nxt <= stop["line"] <= self.bottom:
                nxt = stop["line"]
                self.parked = i
                break
        for i, rev in enumerate(self.reverses):
            if not rev["done"] and nxt <= rev["line"] <= self.bottom:
                nxt = rev["line"]
                self._start_reverse(i)
                break
        self.bottom = nxt

    def is_parked(self):
        return self.parked != -2 or (self.band is not None and self.mode == "tower")

    def margin(self, feet, head):
        """Distancia (px) de Isak al borde que dana: pies sobre el de abajo o cabeza bajo el de arriba."""
        if not self.active():
            return math.inf
        if self.damaging_edge() == "top":
            return head - self.top
        return self.bottom - feet

    def copy_state(self):
        return (self.bottom, self.parked, self.reversing, self.reverse_left, self.started_at, self.time,
                tuple(s["done"] for s in self.stops), tuple((r["done"], r["armed"]) for r in self.reverses),
                self.mode, self.done)

    def restore(self, st):
        (self.bottom, self.parked, self.reversing, self.reverse_left, self.started_at, self.time,
         stops, revs, self.mode, self.done) = st
        for s, d in zip(self.stops, stops):
            s["done"] = d
        for r, (d, a) in zip(self.reverses, revs):
            r["done"], r["armed"] = d, a
