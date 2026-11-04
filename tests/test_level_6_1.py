"""Nivel 6-1 «Almacenamiento» (data/levels/6-1.json; paso 8 de docs/propuesta-mundo-6.md §11, 2026-11-03): esquema y
alcanzabilidad sin avisos, torre de 24 x 150 con la camara por secciones (scroll forzado en la banda del Tramo 2),
tramos de §4.1, el interruptor Modo Avion en tres pasos (ensenar sin amenazas, practicar con el nodo en alto,
combinar con una copia), nodos de servidor y el grande con tapa, copias optimizadas dentro de su zona remix,
secretos (A con el Debug y sin dash en la zona remix del Mundo 1, B en la parada del scroll, C tras un nodo de
sesion), economia, camino exportado y su duracion frente al objetivo (40-55 %), escena y subidas al dia y el 6-1
jugable desde la carpeta del Mundo 6. Las pasadas con mejoras, con todo al maximo y con el tope del acceso las hace
tools/run_tests.sh sobre data/levels/*.json.
Uso: python3 tests/test_level_6_1.py
"""

import copy
import json
import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import validate_level as vl  # noqa: E402
import validate_level_schema as vls  # noqa: E402

LEVEL_PATH = os.path.join(ROOT, "data", "levels", "6-1.json")
SECTIONS = [("Inicio «Ingesta»", 140, 149), ("Tramo 1 «Torres»", 110, 139), ("Tramo 2 «Subida»", 70, 109),
            ("Descanso", 64, 69), ("Tramo 3 «Sala de mantenimiento»", 40, 63), ("Tramo 4 «Archivo»", 9, 39),
            ("Cierre", 0, 8)]


def load_level():
    with open(LEVEL_PATH, encoding="utf-8") as handle:
        return json.load(handle)


def obj(level, oid):
    return next(o for o in level["objects"] if o["params"].get("id") == oid)


def of_type(level, kind):
    return [o for o in level["objects"] if o["type"] == kind]


def section_of(level, row):
    return next(s["name"] for s in level["sections"] if s["y_from"] <= row <= s["y_to"])


def center_distance(switch, node):
    """Centro del pedestal (1 x 2 con la celda de abajo) a centro del nodo (1 x 3 desde su celda de arriba)."""
    sx, sy = switch["x"] + 0.5, switch["y"]
    nx, ny = node["x"] + 0.5, node["y"] + 1.5
    return ((sx - nx) ** 2 + (sy - ny) ** 2) ** 0.5


class Level61Test(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.level = load_level()
        cls.exported = []
        cls.result = vl.validate(copy.deepcopy(cls.level), export=cls.exported)

    def test_schema_and_reachability_without_warnings(self):
        self.assertEqual(vls.validate_level(self.level), [])
        self.assertTrue(self.result["ok"], self.result["errors"])
        self.assertEqual(self.result["warnings"], [], "El 6-1 valida sin avisos")

    def test_structure_and_sections(self):
        lvl = self.level
        self.assertEqual((lvl["id"], lvl["name"], lvl["world"], lvl["difficulty"], lvl["target_duration_s"]),
                         ("6-1", "Almacenamiento", 6, 5, 600))
        self.assertEqual((len(lvl["grid"][0]), len(lvl["grid"])), (24, 150), "Torre de 24 x 150 (§4.1)")
        self.assertEqual(lvl["camera"]["vertical"], "sections", "Torre + scroll forzado en una banda (paso 5)")
        self.assertEqual(lvl["scroll"]["section"], [70, 109], "La banda del scroll = el Tramo 2")
        self.assertEqual(lvl["debug_color"], "lavanda")
        self.assertTrue(all(lvl["abilities_available"].values()) and lvl["abilities_available"]["combo"],
                        "Todo el kit (el Mundo 6 no anade habilidad)")
        self.assertEqual([(s["name"], s["y_from"], s["y_to"]) for s in lvl["sections"]], SECTIONS)
        start = next((c, r) for r, row in enumerate(lvl["grid"]) for c, ch in enumerate(row) if ch == "P")
        goal = next((c, r) for r, row in enumerate(lvl["grid"]) for c, ch in enumerate(row) if ch == "G")
        self.assertEqual(section_of(lvl, start[1]), "Inicio «Ingesta»")
        self.assertEqual(section_of(lvl, goal[1]), "Cierre")
        terminal = obj(lvl, "terminal_almacenamiento")
        self.assertEqual((terminal["x"], terminal["y"], terminal["params"]["text"]),
                         (goal[0], goal[1] - 1, "Almacenamiento: 100 %"))
        self.assertEqual(lvl["unlocks"], [{"type": "level", "id": "6-2"}])
        self.assertEqual([(c["id"], section_of(lvl, c["y"])) for c in lvl["checkpoints"]], [("sync_1", "Descanso")])

    def test_airplane_switch_is_taught_in_three_steps(self):
        lvl = self.level
        pairs = [("sesion_ensenar", "modo_avion_ensenar"), ("sesion_alto", "modo_avion_alto"),
                 ("sesion_copia", "modo_avion_copia")]
        rows = []
        for node_id, switch_id in pairs:
            node, switch = obj(lvl, node_id), obj(lvl, switch_id)
            self.assertEqual(section_of(lvl, node["y"]), "Tramo 3 «Sala de mantenimiento»")
            self.assertGreaterEqual(center_distance(switch, node), 3.0, "Interruptor a >= 3 tiles del nodo (§13.2)")
            rows.append(node["y"])
        self.assertEqual(rows, sorted(rows, reverse=True), "Ensenar, practicar y combinar, de abajo arriba")
        teach = obj(lvl, "sesion_ensenar")
        self.assertFalse([e for e in lvl["enemies"] if teach["y"] - 2 <= e["y"] <= teach["y"] + 3],
                         "Ensenar: sin amenazas en la sala")
        high, high_switch = obj(lvl, "sesion_alto"), obj(lvl, "modo_avion_alto")
        self.assertLess(high["y"] + 2, high_switch["y"], "Practicar: el nodo en alto, el interruptor abajo")
        copy_room = obj(lvl, "sesion_copia")
        self.assertTrue([e for e in lvl["enemies"] if e["params"].get("optimized") and
                         copy_room["y"] <= e["y"] <= copy_room["y"] + 2], "Combinar: una copia en la sala")
        steps = self.exported[0]["steps"]
        self.assertEqual(sum(1 for s in steps if s["action"] == "airplane"), 4,
                         "Cuatro interruptores en el camino (el del secreto C, no)")
        self.assertEqual(sum(1 for s in steps if s["action"] == "close_session"), 4)

    def test_server_nodes_and_copies(self):
        lvl = self.level
        nodes = {o["params"]["id"]: o for o in of_type(lvl, "server_node")}
        self.assertEqual(len(nodes), 5)
        self.assertEqual(nodes["nodo_grande"]["params"].get("size"), "large")
        self.assertEqual(section_of(lvl, nodes["nodo_grande"]["y"]), "Tramo 4 «Archivo»", "El nodo grande al final")
        self.assertTrue(self.result["plan"]["energy"]["min"] >= 20.0)
        copies = [e for e in lvl["enemies"] if e["params"].get("optimized")]
        # 2026-11-04 (ajustes tras la prueba del usuario): tramos rellenos con copias.
        self.assertEqual(sorted(e["type"] for e in copies),
                         ["alert_bubble"] * 9 + ["autoplay_video"] * 3 + ["ghost"])
        zones = of_type(lvl, "remix_zone")
        worlds = {"alert_bubble": 1, "autoplay_video": 2, "ghost": 4}
        for enemy in copies:
            inside = [z for z in zones if z["params"]["world"] == worlds[enemy["type"]]
                      and z["params"]["zone"][0] <= enemy["x"] < z["params"]["zone"][0] + z["params"]["zone"][2]
                      and z["params"]["zone"][1] <= enemy["y"] < z["params"]["zone"][1] + z["params"]["zone"][3]]
            self.assertTrue(inside, "%s dentro de la zona remix de su mundo" % enemy["id"])
        tramo1 = next(z for z in zones if z["params"]["id"] == "remix_m1")
        self.assertEqual((tramo1["params"]["zone"][1], tramo1["params"]["zone"][3]), (110, 30), "Tramo 1 = Mundo 1")
        tramo2 = next(z for z in zones if z["params"]["id"] == "remix_m2")
        self.assertEqual(tramo2["params"]["world"], 2)

    def test_no_floating_spikes(self):
        """2026-11-04: ninguna puya flotando (en el hueco de una plataforma o sin nada debajo): todas sobre suelo."""
        grid = self.level["grid"]
        for r, row in enumerate(grid):
            for c, ch in enumerate(row):
                if ch == "^":
                    self.assertIn(grid[r + 1][c], "#-", "Puya de la fila %d, columna %d sin soporte" % (r, c))
                    self.assertNotIn("-", (row[c - 1], row[c + 1]), "Puya en el hueco de una plataforma (%d, %d)"
                                     % (r, c))

    def test_empty_stretches_have_a_challenge(self):
        """2026-11-04: cada pasillo largo de la torre (plataforma de 16 tiles) tiene algo: copia, nodo, puya o
        pop-up (o el cargador), salvo los del Inicio, el Descanso y la banda del scroll."""
        lvl = self.level
        busy = set()
        for e in lvl["enemies"]:
            busy.add(e["y"])
            if e["type"] == "autoplay_video":
                busy.update(range(e["y"] - 1, e["y"] + int(e["params"].get("ray_tiles", 5)) + 1))
        for o in lvl["objects"]:
            if o["type"] in ("server_node", "session_node", "overlay_popup", "airplane_switch", "charger"):
                busy.update(range(o["y"], o["y"] + 4))
        for r, row in enumerate(lvl["grid"]):
            if "^" in row:
                busy.add(r)
        empty = []
        for r, row in enumerate(lvl["grid"][1:], start=1):
            name = section_of(lvl, r - 1)
            if row.count("-") >= 16 and name not in ("Inicio «Ingesta»", "Descanso", "Tramo 2 «Subida»") \
                    and r - 1 not in busy:
                empty.append(r - 1)
        self.assertEqual(empty, [], "Pasillos sin nada (filas de pie)")

    def test_secrets(self):
        lvl = self.level
        secrets = {s["id"]: s for s in lvl["secrets"]}
        self.assertEqual(sorted(secrets), ["secreto_cache_antiguo", "secreto_foto", "secreto_vida_extra"])
        photo = secrets["secreto_foto"]
        self.assertTrue(photo["needs_debug"])
        self.assertEqual(photo["forbid_abilities"], ["dash"])
        self.assertEqual(photo["memory_id"], "msg_6_1")
        wall = obj(lvl, "pared_foto")
        self.assertTrue(wall["params"]["visible_only_with_debug"])
        self.assertEqual(section_of(lvl, wall["y"]), "Tramo 1 «Torres»", "La foto, en la zona del Mundo 1 (Debug cian)")
        # 2026-11-04: escondida en la pared derecha (abultamiento pegado a ella), no en una torre suelta.
        self.assertEqual(lvl["grid"][wall["y"]][wall["x"] - 1], ".", "Se entra desde el pasillo")
        self.assertTrue(all(lvl["grid"][r][23] == "#" and lvl["grid"][r][22] in ".oS"
                            for r in range(wall["y"], wall["y"] + 2)), "La sala, contra la pared del borde")
        self.assertEqual(lvl["grid"][wall["y"] - 1][wall["x"]:24], "####", "Techo pegado a la pared")
        cache = secrets["secreto_cache_antiguo"]
        stop = next(s for s in lvl["scroll"]["stops"] if s["id"] == "mitad")
        self.assertLessEqual(abs(cache["y"] - stop["at_row"]), 2, "B en la parada del scroll")
        life = secrets["secreto_vida_extra"]
        self.assertEqual(life["gates"], ["sesion_c", "modo_avion_c"], "C tras un nodo de sesion")
        self.assertEqual(section_of(lvl, life["y"]), "Tramo 4 «Archivo»")
        with open(os.path.join(ROOT, "data", "memories.json"), encoding="utf-8") as handle:
            memories = {m["id"]: m for m in json.load(handle)["memories"]}
        self.assertEqual((memories["msg_6_1"]["sender"], memories["msg_6_1"]["level"],
                          memories["msg_6_1"]["secret"]), ("Mamá", "6-1", "secreto_foto"))

    def test_economy(self):
        lvl = self.level
        points = "".join(lvl["grid"]).count("o")
        self.assertEqual(points, 9, "7 de ruta + 2 del secreto A (§4.1)")
        chargers = of_type(lvl, "charger")
        self.assertEqual(sorted(c["params"]["id"] for c in chargers), ["cargador_1", "cargador_2"])
        self.assertEqual(section_of(lvl, obj(lvl, "cargador_1")["y"]), "Tramo 1 «Torres»")
        self.assertEqual(section_of(lvl, obj(lvl, "cargador_2")["y"]), "Tramo 3 «Sala de mantenimiento»")
        self.assertEqual(len(of_type(lvl, "power_bank_pickup")), 1)
        self.assertEqual([(o["params"]["id"], o["params"]["secret_id"]) for o in of_type(lvl, "extra_life_pickup")],
                         [("vida_extra_6_1", "C")], "N = 3: la anterior fue la del 5-1")

    def test_exported_path_duration(self):
        self.assertEqual(len(self.exported), 1)
        duration = self.exported[0]["duration_s"]
        share = duration / self.level["target_duration_s"]
        self.assertTrue(0.40 <= share <= 0.55, "Camino %.1f s = %.0f %% de 600 s" % (duration, share * 100))
        self.assertTrue(any(s["action"] == "wait_scroll" for s in self.exported[0]["steps"]), "Scroll en la banda")

    def test_scene_and_climbs_up_to_date(self):
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_level.py"), "--check", LEVEL_PATH],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "level_climbs.py"), "--check", LEVEL_PATH],
                           capture_output=True, text=True, cwd=ROOT)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_hub_rows_of_world_6(self):
        with open(os.path.join(ROOT, "data", "hub.json"), encoding="utf-8") as handle:
            hub = json.load(handle)
        m6 = next(w for w in hub["worlds"] if w["id"] == "m6")
        self.assertEqual([lv["id"] for lv in m6["levels"]], ["6-1", "6-2", "6-3", "6-boss"])
        self.assertTrue(m6["levels"][0]["playable"], "6-1 jugable")
        self.assertTrue(m6["levels"][1]["playable"], "6-2 jugable desde el paso 11")
        self.assertTrue(m6["levels"][2]["playable"], "6-3 jugable desde el paso 12")
        self.assertTrue(all(lv.get("playable") for lv in m6["levels"][3:]), "El jefe, jugable desde el paso 14")
        for lv in m6["levels"]:
            self.assertTrue(os.path.exists(os.path.join(ROOT, lv["icon"][len("res://"):])), lv["icon"])
        self.assertTrue(os.path.exists(os.path.join(ROOT, m6["miniature"][len("res://"):])))
        self.assertTrue(any(r.get("after_level") == "6-1" for r in hub["calc"]["remarks"]), "Linea de Calc")


if __name__ == "__main__":
    unittest.main()
