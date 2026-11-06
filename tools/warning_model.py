"""Aviso (warning_sign) en el validador (Kernel M1, 2026-11-05; comportamiento en data/enemies/warning_sign.json y
scripts/enemies/warning_sign.gd).

Solo con enemigos `warning_sign` en el nivel (sin ellos nada cambia: la salida de Caché es la misma). El plan del
camino (tools/level_plan.py) lo simula cuadro a cuadro a lo largo del camino, como la mira de la Copia de Vitrina
(tools/world3_model.py): patrulla flotando; si el centro de Isak esta a <= sight_tiles del ojo y el rayo del ojo no
cruza terreno, apunta (la mira sigue a Isak track_s), se bloquea lock_s y dispara en la direccion bloqueada (del ojo
hasta beam_range_tiles o el terreno). El disparo DA si el rayo, con beam_half_width_px + MARGIN_PX de holgura (el bot
y un jugador no van justo al cuadro del camino), corta el cuerpo de Isak (su caja sin hurt_inset_px) y no esta en la invulnerabilidad del dash.
Un disparo que da se resuelve con un PULSO insertado que lo aturde antes (desde una celda de pie con el pulso a su
cuerpo, entre el inicio de la mira y el disparo) o, si no llega, con una ESPERA corta (WAIT_EXTRA_S, por orden) en el paso donde
empieza esa mira, que cambia la fase del Aviso para que el disparo caiga con Isak en marcha; si nada lo esquiva, es
un ERROR. Despues, enfriamiento cooldown_s;
si Isak sale de la vista mientras lo sigue, la mira se pierde (lost_cooldown_s). Aturdido stun_s.

Salida: «Aviso <id>: N disparo(s), M esquivado(s), K aturdido(s) con el pulso» y result["warning_signs"].
"""
import json
import math
import os

import world3_model as w3

TYPE = "warning_sign"
MARGIN_PX = 8.0
MAX_FIXES = 24
# Esperas que prueba el plan, por orden (se suman: 0,3 / 0,6 / 1,0 / 1,5 s), en el paso donde empieza la mira que
# daria (cambian la fase del Aviso: su disparo cae cuando Isak ya se mueve).
WAIT_EXTRA_S = (0.3, 0.3, 0.4, 0.5)


def has_warnings(level):
    return any(e.get("type") == TYPE for e in level.get("enemies", []))


def _data(root):
    with open(os.path.join(root, "data", "enemies", "%s.json" % TYPE), encoding="utf-8") as fh:
        return json.load(fh)


def _signs(planner):
    v = planner.v
    level = v.level
    T = planner.T
    base = _data(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = []
    for e in level.get("enemies", []):
        if e.get("type") != TYPE:
            continue
        p = dict(base)
        p.update(e.get("params", {}))
        feet = ((e["x"] + 0.5) * T, (e["y"] + 1) * T)
        out.append({"id": e["id"], "p": p, "spawn": feet,
                    "cy": float(p["center_y_px"]), "eye": tuple(float(v_) for v_ in p.get("eye_offset", [0, 0])),
                    "body": tuple(float(v_) for v_ in p["body_size"]),
                    "range": float(p.get("patrol_range_px", 0.0)), "speed": float(p.get("patrol_speed_px_s", 0.0)),
                    "dir": 1.0 if int(p.get("start_direction", 1)) >= 0 else -1.0,
                    "sight": float(p["sight_tiles"]) * T, "track": float(p["track_s"]), "lock": float(p["lock_s"]),
                    "cooldown": float(p["cooldown_s"]), "lost": float(p.get("lost_cooldown_s", 0.5)),
                    "delay": float(p.get("start_delay_s", 0.0)), "stun": float(p["stun_s"]),
                    "beam_range": float(p.get("beam_range_tiles", 14.0)) * T,
                    "half": float(p.get("beam_half_width_px", 6.0)),
                    "inset": tuple(float(v_) for v_ in p.get("hurt_inset_px", [0.0, 0.0]))})
    return out


def _blocked(world, a, b, T):
    """El segmento a-b cruza terreno (como el rayo del juego: solidos y plataformas finas)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = max(1, int(math.hypot(dx, dy) / 4.0))
    for j in range(1, n + 1):
        px, py = a[0] + dx * j / n, a[1] + dy * j / n
        c, r = int(math.floor(px / T)), int(math.floor(py / T))
        if world.is_solid(c, r):
            return (px, py)
        if (c, r) in world.thin and r * T <= py <= r * T + world.thin[(c, r)]:
            return (px, py)
    return None


def _seg_rect_gap(a, b, rect):
    """Distancia minima entre el segmento a-b y el rectangulo (x0, y0, x1, y1); 0 si se cortan."""
    x0, y0, x1, y1 = rect
    best = float("inf")
    n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 2.0))
    for j in range(n + 1):
        px, py = a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n
        qx, qy = min(max(px, x0), x1), min(max(py, y0), y1)
        d = math.hypot(px - qx, py - qy)
        if d < best:
            best = d
            if d <= 0.0:
                return 0.0
    return best


class _Sim:
    def __init__(self, planner, signs, steps, tries=None):
        self.p = planner
        self.m = planner.m
        self.T = planner.T
        self.signs = signs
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
        elif s["action"] in w3.WAIT_KINDS:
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

    def wait_fix(self, aim_f, d, attempt):
        """Cambiar la fase (como un jugador que se para un momento antes de cruzar): una espera de
        WAIT_EXTRA_S[attempt] en el paso donde empieza la mira; el disparo cae despues, con Isak en marcha.
        None si no hay donde parar o ya se probaron todas."""
        if attempt >= len(WAIT_EXTRA_S):
            return None
        cand = self.insertion(aim_f)
        if cand is None:
            return None
        pos, off, node, _frame = cand
        state = self.steps[self.frames[aim_f][0]]["state"]
        step = {"action": "wait", "at": node, "seconds": WAIT_EXTRA_S[attempt], "state": state,
                "reason": "esperar para que el disparo del Aviso %s caiga con Isak en marcha" % d["id"]}
        return {"pos": pos, "offset": off, "step": step}

    def pulse_fix(self, frames, body_at, sid):
        seen = set()
        for g in sorted(frames):
            cand = self.insertion(g)
            if cand is None or cand in seen:
                continue
            seen.add(cand)
            pos, off, node, frame = cand
            if frame > max(frames):
                continue
            state = self.steps[self.frames[g][0]]["state"]
            if not self.m.has_pulse(state):
                continue
            rect = body_at(min(frame, len(self.frames) - 1))
            shot = self.m.pulse_shot([rect], node, state)
            if shot is None:
                continue
            step = {"action": "pulse", "at": node, "shot": shot, "state": state,
                    "target": {"type": TYPE, "id": sid}}
            return {"pos": pos, "offset": off, "step": step}
        return None

    def run(self):
        T, rules, m = self.T, self.p.rules, self.m
        sts = []
        for d in self.signs:
            st = {"d": d, "state": "cooldown" if d["delay"] > 0 else "patrol", "t": 0.0, "off": 0.0, "dir": d["dir"],
                  "left": 0.0, "point": None, "aim_f": None, "shots": [], "stuns": 0, "hist": []}
            if d["delay"] > 0:
                st["t"] = d["cooldown"] - d["delay"]
            sts.append(st)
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
                sx, sf = d["spawn"]
                cx, cy = sx + st["off"], sf - d["cy"]
                bw, bh = d["body"]
                body = (cx - bw / 2, cy - bh / 2, cx + bw / 2, cy + bh / 2)
                st["hist"].append(body)
                eye = (cx + d["eye"][0], cy + d["eye"][1])
                if st["state"] == "stunned":
                    st["left"] -= dt
                    if st["left"] <= 0.0:
                        st["state"], st["t"] = "cooldown", max(d["cooldown"] - d["lost"], 0.0)
                    continue
                if pulse and w3._pulse_reach(rules, x, feet, facings, body):
                    if st["state"] in ("aim", "lock") and st["shots"]:
                        pass
                    st["state"], st["left"] = "stunned", d["stun"]
                    st["stuns"] += 1
                    continue
                st["t"] += dt
                sees = math.hypot(c[0] - eye[0], c[1] - eye[1]) <= d["sight"] + w3.EPS \
                    and _blocked(world, eye, c, T) is None
                if st["state"] == "patrol":
                    half = d["range"] * 0.5
                    if half > 0 and d["speed"] > 0:
                        st["off"] += st["dir"] * d["speed"] * dt
                        if st["off"] >= half:
                            st["off"], st["dir"] = half, -1.0
                        elif st["off"] <= -half:
                            st["off"], st["dir"] = -half, 1.0
                    if sees:
                        st["state"], st["t"], st["aim_f"], st["point"] = "aim", 0.0, f, c
                elif st["state"] == "aim":
                    if not sees:
                        st["state"], st["t"] = "cooldown", max(d["cooldown"] - d["lost"], 0.0)
                    else:
                        st["point"] = c
                        if st["t"] >= d["track"] - 0.0001:
                            st["state"], st["t"] = "lock", 0.0
                elif st["state"] == "lock":
                    if st["t"] >= d["lock"] - 0.0001:
                        dx, dy = st["point"][0] - eye[0], st["point"][1] - eye[1]
                        ln = math.hypot(dx, dy) or 1.0
                        end = (eye[0] + dx / ln * d["beam_range"], eye[1] + dy / ln * d["beam_range"])
                        cut = _blocked(world, eye, end, T)
                        if cut is not None:
                            end = cut
                        ix, iy = d["inset"]
                        hurt = (irect[0] + ix, irect[1] + iy, irect[2] - ix, irect[3])
                        gap = _seg_rect_gap(eye, end, hurt) - d["half"]
                        hit = not dinv and gap < MARGIN_PX
                        st["shots"].append({"t": round(f * w3.DT_SIM, 2), "gap_px": round(gap, 1),
                                            "result": "hit" if hit else ("dash" if dinv and gap < MARGIN_PX
                                                                         else "dodged")})
                        st["state"], st["t"] = "cooldown", 0.0
                        if hit:
                            node = w3._cell_of(T, x, feet)
                            fail = ("Aviso %s: su rayo da a Isak a los %.1f s en (fila %d, columna %d) (holgura %.0f px "
                                    "< %.0f); el camino no lo esquiva tras el bloqueo y el pulso no lo aturde antes" % (
                                        d["id"], f * w3.DT_SIM, node[1], node[0], gap, MARGIN_PX), node, d["id"])
                            key = (d["id"], len(st["shots"]))
                            fix = self.pulse_fix(list(range(st["aim_f"], f)),
                                                 lambda F, st=st: st["hist"][min(F, len(st["hist"]) - 1)], d["id"])
                            if fix is None:
                                fix = self.wait_fix(st["aim_f"], d, self.tries.get(key, 0))
                            if fix is not None:
                                self.tries[key] = self.tries.get(key, 0) + 1
                                fix.update({"key": key, "fail": fail})
                                self.fix = fix
                                return self.result(sts)
                            self.errors.append(fail)
                elif st["state"] == "cooldown":
                    if st["t"] >= d["cooldown"] - 0.0001:
                        st["state"], st["t"] = "patrol", 0.0
        return self.result(sts)

    def result(self, sts):
        info = []
        for st in sts:
            shots = st["shots"]
            info.append({"id": st["d"]["id"], "shots": len(shots),
                         "dodged": sum(1 for s in shots if s["result"] == "dodged"),
                         "dash": sum(1 for s in shots if s["result"] == "dash"),
                         "hits": sum(1 for s in shots if s["result"] == "hit"),
                         "stuns": st["stuns"],
                         "min_gap_px": min((s["gap_px"] for s in shots), default=None)})
        return {"fix": self.fix, "errors": self.errors, "info": info}


def plan(planner, steps):
    """Avisos a lo largo del camino: inserta pulsos que los aturden; lo que no se resuelve es un error."""
    if not has_warnings(planner.v.level):
        return steps
    signs = _signs(planner)
    attempts = {}
    res = None
    tries = {}
    for _ in range(MAX_FIXES + 1):
        res = _Sim(planner, signs, steps, tries).run()
        fix = res["fix"]
        if fix is None:
            break
        attempts[fix["key"]] = attempts.get(fix["key"], 0) + 1
        if attempts[fix["key"]] > len(WAIT_EXTRA_S) + 2:
            res["errors"].append(fix["fail"])
            break
        steps = w3._apply_fix(steps, fix)
    else:
        res["errors"].append(("no se pudieron resolver los Avisos con %d pulsos" % MAX_FIXES, None, None))
    seen = set()
    for message, node, obj in res["errors"]:
        if message in seen:
            continue
        seen.add(message)
        planner.error(message, node, obj)
    planner.v.result["warning_signs"] = res["info"]
    return steps


def format_lines(result):
    out = []
    for s in result.get("warning_signs", []) or []:
        gap = "" if s["min_gap_px"] is None else "; holgura minima %.0f px" % s["min_gap_px"]
        out.append("  Aviso %s: %d disparo(s), %d esquivado(s)%s, %d aturdido(s) con el pulso%s" % (
            s["id"], s["shots"], s["dodged"], (", %d con el dash" % s["dash"]) if s["dash"] else "", s["stuns"], gap))
    return out
