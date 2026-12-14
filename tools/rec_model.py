"""Grabadora REC (rec_recorder) en el validador (Kernel M2, 2026-11-12; comportamiento en
data/enemies/rec_recorder.json y scripts/enemies/rec_recorder.gd).

Solo con enemigos `rec_recorder` en el nivel (sin ellos nada cambia: la salida de los demas niveles es la misma).
El plan del camino (tools/level_plan.py) la simula cuadro a cuadro a lo largo del camino, como el Aviso
(tools/warning_model.py): flota quieta; si el centro de Isak esta a <= sight_tiles de su lente y la linea lente-Isak
no cruza terreno, GRABA record_s (los centros de Isak de cada cuadro; se completa aunque Isak salga de la vista);
despues de play_delay_s REPRODUCE: la Repeticion (caja ghost_size_px centrada en los puntos grabados) recorre el
recorrido a play_speed veces la velocidad original, loops veces con loop_gap_s entre vueltas. DA si su caja, con
MARGIN_PX de holgura, corta el cuerpo de Isak (su caja sin hurt_inset_px) y no esta en la invulnerabilidad del dash;
al dar se disuelve y la Grabadora se enfria cooldown_s. Un golpe se resuelve con un PULSO insertado que la aturde
antes (desde una celda de pie con el pulso a su cuerpo, entre el inicio de la grabacion y el golpe; aturdida stun_s,
cancela grabacion y Repeticion) o, si no llega, con una ESPERA corta (WAIT_EXTRA_S, por orden) en el paso donde
empieza la grabacion (cambia la fase: la Repeticion sale cuando Isak ya se ha ido); si nada lo esquiva, ERROR.

Salida: «Grabadora <id>: N grabacion(es), M reproduccion(es), K aturdida(s) con el pulso» y result["rec_recorders"].
"""
import json
import math
import os

import world3_model as w3
from warning_model import _blocked

TYPE = "rec_recorder"
MARGIN_PX = 6.0
MAX_FIXES = 24
WAIT_EXTRA_S = (0.3, 0.3, 0.4, 0.5)
WAIT_KINDS = w3.WAIT_KINDS + ("wait_phase", "wait_scroll", "wait_beat")


def _apply_fix(steps, fix):
    """Como world3_model._apply_fix, pero la primera mitad de una espera partida es siempre una espera simple
    (`wait`): una wait_phase o un wait_scroll partidos harian esperar al bot dos veces su condicion."""
    pos, off = fix["pos"], fix.get("offset", 0)
    if off and steps[pos]["action"] in ("wait_phase", "wait_scroll", "wait_beat"):
        s = steps[pos]
        new = fix["step"]
        a = {"action": "wait", "at": s.get("at"), "state": s["state"], "seconds": off * w3.DT_SIM,
             "reason": "antes del pulso a la Grabadora (parte de la espera %s)" % s["action"]}
        b = {k: v for k, v in s.items() if not k.startswith("_")}
        # El pulso se descuenta del resto de la espera: el bot vuelve a sincronizar la fase (o el techo del scroll)
        # al final de `b`, asi que el camino no se alarga y el scroll no cambia.
        b["seconds"] = max(0.0, s.get("seconds", 0.0) - off * w3.DT_SIM - fix.get("dur", 0.0))
        return steps[:pos] + [a, new, b] + steps[pos + 1:]
    return w3._apply_fix(steps, fix)


def has_recorders(level):
    return any(e.get("type") == TYPE for e in level.get("enemies", []))


def _data(root):
    with open(os.path.join(root, "data", "enemies", "%s.json" % TYPE), encoding="utf-8") as fh:
        return json.load(fh)


def _recorders(planner):
    level = planner.v.level
    T = planner.T
    base = _data(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = []
    for e in level.get("enemies", []):
        if e.get("type") != TYPE:
            continue
        p = dict(base)
        p.update(e.get("params", {}))
        feet = ((e["x"] + 0.5) * T, (e["y"] + 1) * T)
        cx, cy = feet[0], feet[1] - float(p["center_y_px"])
        bw, bh = (float(v) for v in p["body_size"])
        lens = tuple(float(v) for v in p.get("lens_offset", [0, 0]))
        out.append({"id": e["id"], "p": p, "body": (cx - bw / 2, cy - bh / 2, cx + bw / 2, cy + bh / 2),
                    "lens": (cx + lens[0], cy + lens[1]), "sight": float(p["sight_tiles"]) * T,
                    "record": float(p["record_s"]), "delay": float(p["play_delay_s"]),
                    "speed": float(p["play_speed"]), "loops": max(int(p["loops"]), 1),
                    "gap": float(p["loop_gap_s"]), "ghost": tuple(float(v) for v in p["ghost_size_px"]),
                    "inset": tuple(float(v) for v in p.get("hurt_inset_px", [0.0, 0.0])),
                    "cooldown": float(p["cooldown_s"]), "stun": float(p["stun_s"]),
                    "start_delay": float(p.get("start_delay_s", 0.0))})
    return out


ONE_WAY_PX = 12.0


def _los_blocked(world, grid, a, b, T):
    """La linea de vista a-b cruza terreno: como warning_model._blocked (solidos y plataformas finas) y ademas la
    tabla de 12 px de las plataformas de una via ('-'): en el juego la lente mira con un rayo sobre la capa del mundo
    y la colision de una via lo corta (la Grabadora no ve a Isak a traves de la tarjeta que tiene encima)."""
    if _blocked(world, a, b, T) is not None:
        return True
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = max(1, int(math.hypot(dx, dy) / 4.0))
    for j in range(1, n + 1):
        px, py = a[0] + dx * j / n, a[1] + dy * j / n
        c, r = int(math.floor(px / T)), int(math.floor(py / T))
        if 0 <= r < len(grid) and 0 <= c < len(grid[r]) and grid[r][c] == "-" and r * T <= py <= r * T + ONE_WAY_PX:
            return True
    return False


def _rects_gap(a, b):
    dx = max(b[0] - a[2], a[0] - b[2], 0.0)
    dy = max(b[1] - a[3], a[1] - b[3], 0.0)
    return math.hypot(dx, dy)


class _Sim:
    def __init__(self, planner, recs, steps, tries=None):
        self.p = planner
        self.m = planner.m
        self.T = planner.T
        self.recs = recs
        self.steps = steps
        self.frames, self.first = w3._step_frames(planner, steps)
        self.end = min(w3._end_frame(steps, self.first), len(self.frames))
        self.fix = None
        self.errors = []
        self.tries = tries if tries is not None else {}

    def insertion(self, g):
        i, k = self.frames[g][0], self.frames[g][1]
        s = self.steps[i]
        if s["action"] == "move":
            n = len(self.p.samples(s))
            if s["kind"] == "walk" and k >= n / 2:
                node, pos, frame = s["to"], i + 1, self.first[i + 1]
            else:
                node, pos, frame = s["from"], i, self.first[i]
            off = 0
        elif s["action"] in WAIT_KINDS:
            # Tambien dentro de una espera del scroll, de fase o de compas (en un nivel con scroll forzado Isak se
            # queda quieto en ellas y es donde la Grabadora lo pilla): _apply_fix parte la espera en una espera
            # simple de `off` cuadros, el pulso y el resto de la espera original (que sigue sincronizando al bot).
            node = s.get("at")
            pos, off, frame = i, k, g
            if k == 0:
                frame = self.first[i]
        else:
            node = s.get("at")
            pos, off, frame = i + 1, 0, self.first[i + 1]
        if node is None or w3.is_pinched(node):
            return None
        return (pos, off, tuple(node), frame)

    def wait_fix(self, rec_f, d, attempt):
        if attempt >= len(WAIT_EXTRA_S):
            return None
        cand = self.insertion(rec_f)
        if cand is None:
            return None
        pos, off, node, _frame = cand
        state = self.steps[self.frames[rec_f][0]]["state"]
        step = {"action": "wait", "at": node, "seconds": WAIT_EXTRA_S[attempt], "state": state,
                "reason": "esperar para que la Repeticion de la Grabadora %s salga con Isak ya en marcha" % d["id"]}
        return {"pos": pos, "offset": off, "step": step}

    def pulse_fix(self, frames, body, rid):
        """Pulso desde una celda de pie entre el inicio de la grabacion (min(frames)) y el golpe (max(frames)): un
        pulso anterior a la grabacion la aturde en reposo y no sirve (al despertar vuelve a grabar)."""
        seen = set()
        for g in sorted(frames):
            cand = self.insertion(g)
            if cand is None or cand in seen:
                continue
            seen.add(cand)
            pos, off, node, frame = cand
            if frame > max(frames) or frame < min(frames):
                continue
            state = self.steps[self.frames[g][0]]["state"]
            if not self.m.has_pulse(state):
                continue
            shot = self.m.pulse_shot([body], node, state)
            if shot is None:
                continue
            step = {"action": "pulse", "at": node, "shot": shot, "state": state,
                    "target": {"type": TYPE, "id": rid}}
            return {"pos": pos, "offset": off, "step": step, "dur": self.p.duration(step)}
        return None

    def run(self):
        T, rules, m = self.T, self.p.rules, self.m
        sts = []
        for d in self.recs:
            sts.append({"d": d, "state": "cooldown" if d["start_delay"] > 0 else "idle",
                        "t": 0.0 if d["start_delay"] <= 0 else d["cooldown"] - d["start_delay"],
                        "left": 0.0, "points": [], "rec_f": None, "loop": 0, "idx": 0.0, "moving": False,
                        "records": 0, "plays": 0, "stuns": 0, "hits": [], "min_gap": None})
        for f in range(self.end):
            i, k, x, feet, air, debug, action, dinv = self.frames[f]
            s = self.steps[i]
            state = s["state"]
            hh = m.hh
            dt = w3.DT_SIM * (rules.debug_world_scale if debug else 1.0)
            world = m.world(state, False)
            irect = (x - m.hw, feet - hh, x + m.hw, feet)
            c = (x, feet - hh * 0.5)
            pulse = action == "pulse" and k == 0
            facings = ()
            if pulse:
                shot = s.get("shot")
                facings = (shot["facing"],) if shot else (1.0, -1.0)
            for st in sts:
                d = st["d"]
                if st["state"] == "defeated":
                    continue
                if st["state"] == "stunned":
                    st["left"] -= dt
                    if st["left"] <= 0.0:
                        st["state"], st["t"] = "cooldown", 0.0
                    continue
                if pulse and w3._pulse_reach(rules, x, feet, facings, d["body"]):
                    st["state"], st["left"], st["points"], st["moving"] = "stunned", d["stun"], [], False
                    st["stuns"] += 1
                    continue
                st["t"] += dt
                if st["state"] == "idle":
                    sees = math.hypot(c[0] - d["lens"][0], c[1] - d["lens"][1]) <= d["sight"] + w3.EPS \
                        and not _los_blocked(world, m.grid, d["lens"], c, T)
                    if sees:
                        st["state"], st["t"], st["points"], st["rec_f"] = "record", 0.0, [c], f
                        st["records"] += 1
                elif st["state"] == "record":
                    st["points"].append(c)
                    if st["t"] >= d["record"] - 0.0001:
                        st["state"], st["t"], st["loop"], st["idx"], st["moving"] = "play", 0.0, 0, 0.0, False
                        st["plays"] += 1
                elif st["state"] == "play":
                    wait = d["delay"] if st["loop"] == 0 else d["gap"]
                    if not st["moving"]:
                        if st["t"] >= wait - 0.0001:
                            st["moving"], st["idx"] = True, 0.0
                        else:
                            continue
                    else:
                        st["idx"] += d["speed"] * dt / w3.DT_SIM
                    n = len(st["points"])
                    if st["idx"] >= n - 1:
                        st["loop"] += 1
                        if st["loop"] >= d["loops"]:
                            st["state"], st["t"], st["moving"] = "cooldown", 0.0, False
                        else:
                            st["t"], st["moving"] = 0.0, False
                        continue
                    j = int(st["idx"])
                    frac = st["idx"] - j
                    gx = st["points"][j][0] + (st["points"][j + 1][0] - st["points"][j][0]) * frac
                    gy = st["points"][j][1] + (st["points"][j + 1][1] - st["points"][j][1]) * frac
                    gw, gh = d["ghost"]
                    ghost = (gx - gw / 2, gy - gh / 2, gx + gw / 2, gy + gh / 2)
                    ix, iy = d["inset"]
                    hurt = (irect[0] + ix, irect[1] + iy, irect[2] - ix, irect[3])
                    gap = _rects_gap(ghost, hurt)
                    if st["min_gap"] is None or gap < st["min_gap"]:
                        st["min_gap"] = gap
                    if gap < MARGIN_PX and not dinv:
                        node = w3._cell_of(T, x, feet)
                        st["hits"].append(round(f * w3.DT_SIM, 2))
                        fail = ("Grabadora %s: su Repeticion da a Isak a los %.1f s en (fila %d, columna %d) (holgura "
                                "%.0f px < %.0f); el camino no se aparta de lo grabado y el pulso no la aturde antes" % (
                                    d["id"], f * w3.DT_SIM, node[1], node[0], gap, MARGIN_PX), node, d["id"])
                        key = (d["id"], st["records"])
                        fix = self.pulse_fix(list(range(st["rec_f"], f)), d["body"], d["id"])
                        if fix is None:
                            fix = self.wait_fix(st["rec_f"], d, self.tries.get(key, 0))
                        if fix is not None:
                            self.tries[key] = self.tries.get(key, 0) + 1
                            fix.update({"key": key, "fail": fail})
                            self.fix = fix
                            return self.result(sts)
                        self.errors.append(fail)
                        st["state"], st["t"], st["moving"] = "cooldown", 0.0, False
                elif st["state"] == "cooldown":
                    if st["t"] >= d["cooldown"] - 0.0001:
                        st["state"], st["t"] = "idle", 0.0
        return self.result(sts)

    def result(self, sts):
        info = []
        for st in sts:
            info.append({"id": st["d"]["id"], "records": st["records"], "plays": st["plays"],
                         "hits": len(st["hits"]), "stuns": st["stuns"],
                         "min_gap_px": None if st["min_gap"] is None else round(st["min_gap"], 1)})
        return {"fix": self.fix, "errors": self.errors, "info": info}


def plan(planner, steps):
    """Grabadoras a lo largo del camino: inserta pulsos que las aturden o esperas; lo que no se resuelve es error."""
    if not has_recorders(planner.v.level):
        return steps
    recs = _recorders(planner)
    attempts = {}
    res = None
    tries = {}
    for _ in range(MAX_FIXES + 1):
        res = _Sim(planner, recs, steps, tries).run()
        fix = res["fix"]
        if fix is None:
            break
        attempts[fix["key"]] = attempts.get(fix["key"], 0) + 1
        if attempts[fix["key"]] > len(WAIT_EXTRA_S) + 2:
            res["errors"].append(fix["fail"])
            break
        steps = _apply_fix(steps, fix)
    else:
        res["errors"].append(("no se pudieron resolver las Grabadoras con %d pulsos" % MAX_FIXES, None, None))
    seen = set()
    for message, node, obj in res["errors"]:
        if message in seen:
            continue
        seen.add(message)
        planner.error(message, node, obj)
    planner.v.result["rec_recorders"] = res["info"]
    return steps


def format_lines(result):
    out = []
    for s in result.get("rec_recorders", []) or []:
        gap = "" if s["min_gap_px"] is None else "; holgura minima %.0f px" % s["min_gap_px"]
        out.append("  Grabadora %s: %d grabacion(es), %d reproduccion(es), %d golpe(s), %d aturdida(s) con el pulso%s"
                   % (s["id"], s["records"], s["plays"], s["hits"], s["stuns"], gap))
    return out
