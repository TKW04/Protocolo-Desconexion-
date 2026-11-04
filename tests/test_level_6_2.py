"""Nivel 6-2 «Red» (data/levels/6-2.json; paso 11 de docs/propuesta-mundo-6.md §11, 2026-11-03): esquema y
alcanzabilidad sin avisos, 300 x 14 en bandas (A filas 9-12, B 5-7, C 1-3, con las capas de servidores de las filas 8
y 4), tramos de §4.2 (Cables y Sombra suben, Filtros baja, Visto recto), sombra del Reflejo falso con placas y
puertas de marco, filtro que esconde un nodo de servidor, ola de «Visto» con un nodo de sesion que se cierra antes de
que llegue (interruptor delante del nodo), copias optimizadas dentro de su zona remix, secretos (A con el Debug fuera
de las zonas remix y msg_6_2 de Tomi, B y C tras marcos pequenos), economia, camino exportado y su duracion frente al
objetivo (40-55 %), escena al dia y el 6-2 jugable desde la carpeta del Mundo 6.
Uso: python3 tests/test_level_6_2.py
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

LEVEL_PATH = os.path.join(ROOT, "data", "levels", "6-2.json")
SECTIONS = [("Inicio «Enrutador»", 0, 14), ("Tramo 1 «Cables»", 15, 84), ("Tramo 2 «Filtros»", 85, 144),
            ("Tramo 3 «Visto»", 145, 219), ("Tramo 4 «Sombra»", 220, 289), ("Cierre", 290, 299)]


def load_level():
    with open(LEVEL_PATH, encoding="utf-8") as handle:
        return json.load(handle)


def obj(level, oid):
    return next(o for o in level["objects"] if o["params"].get("id") == oid)


def of_type(level, kind):
    return [o for o in level["objects"] if o["type"] == kind]


def section_of(level, col):
    return next(s["name"] for s in level["sections"] if s["x_from"] <= col <= s["x_to"])


def center_distance(switch, node, height=3):
    sx, sy = switch["x"] + 0.5, switch["y"]
    nx, ny = node["x"] + 0.5, node["y"] + height * 0.5
    return ((sx - nx) ** 2 + (sy - ny) ** 2) ** 0.5


def in_zone(level, x, y, world):
    for z in of_type(level, "remix_zone"):
        zx, zy, zw, zh = z["params"]["zone"]
        if z["params"]["world"] == world and zx <= x < zx + zw and zy <= y < zy + zh:
            return True
    return False


class Level62Test(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.level = load_level()
        cls.exported = []
        cls.result = vl.validate(copy.deepcopy(cls.level), export=cls.exported)

    def test_schema_and_reachability_without_warnings(self):
        self.assertEqual(vls.validate_level(self.level), [])
        self.assertTrue(self.result["ok"], self.result["errors"])
        self.assertEqual(self.result["warnings"], [], "El 6-2 valida sin avisos")

    def test_structure_and_bands(self):
        lvl = self.level
        self.assertEqual((lvl["id"], lvl["name"], lvl["world"], lvl["difficulty"], lvl["target_duration_s"]),
                         ("6-2", "Red", 6, 5, 660))
        self.assertEqual((len(lvl["grid"][0]), len(lvl["grid"])), (300, 14), "300 x 14 en bandas (§4.2)")
        self.assertEqual([(s["name"], s["x_from"], s["x_to"]) for s in lvl["sections"]], SECTIONS)
        self.assertTrue(all(lvl["abilities_available"].values()), "Todo el kit, sin habilidad nueva")
        self.assertEqual(lvl["unlocks"], [{"type": "level", "id": "6-3"}])
        grid = lvl["grid"]
        # Capas de servidores entre bandas en los Tramos 1, 2 y 4 (con sus huecos de subida o bajada).
        for row, (c0, c1) in [(8, (15, 289)), (4, (15, 144)), (4, (222, 289))]:
            solid = sum(1 for c in range(c0, c1 + 1) if grid[row][c] == "#")
            self.assertGreater(solid / float(c1 - c0 + 1), 0.85, "Capa de la fila %d en %d-%d" % (row, c0, c1))
        self.assertEqual(len(self.exported), 1)
        rows = {}
        for s in self.exported[0]["steps"]:
            at = (s.get("from") or s.get("at") or {}).get("cell")
            if at:
                rows.setdefault(section_of(lvl, at[0]), set()).add(at[1])
        for name in ("Tramo 1 «Cables»", "Tramo 2 «Filtros»", "Tramo 4 «Sombra»"):
            self.assertTrue({12, 7, 3} <= rows[name], "%s recorre las tres bandas: %s" % (name, sorted(rows[name])))
        self.assertEqual(rows["Tramo 3 «Visto»"], {12}, "Tramo 3 recto (una pasada)")

    def test_seen_wave_and_session_before_it(self):
        lvl = self.level
        wave = of_type(lvl, "seen_wave")
        self.assertEqual(len(wave), 1)
        p = wave[0]["params"]
        self.assertEqual(section_of(lvl, p["start_col"]), "Tramo 3 «Visto»")
        switch, node = obj(lvl, "modo_avion_visto"), obj(lvl, "sesion_visto")
        self.assertLess(switch["x"], node["x"], "Interruptor delante del nodo en el sentido de la marcha")
        self.assertTrue(3.0 <= center_distance(switch, node) <= 4.0)
        stop = p["stops"][0]
        self.assertTrue(stop["at_col"] < switch["x"] and stop["resume_col"] <= switch["x"])
        speed = p["sections"][0]["speed_tiles_s"]
        self.assertGreaterEqual((switch["x"] - stop["at_col"]) / speed, 6.0, "La ola da unos 6 s al nodo")
        times = {t["id"]: t for t in self.result["world6"]["session_times"]}
        self.assertIn("sesion_visto", times)
        self.assertGreaterEqual(times["sesion_visto"]["left_s"], 1.5)
        ghosts = [e for e in lvl["enemies"] if e["type"] == "ghost"]
        self.assertTrue(ghosts and all(e["params"]["optimized"] and in_zone(lvl, e["x"], e["y"], 4) for e in ghosts),
                        "Copias de Chat en la zona remix del Mundo 4")

    def test_filters_hide_nodes_and_vitrina_copy(self):
        lvl = self.level
        f = obj(lvl, "filtro_red")
        node = obj(lvl, "nodo_filtro")
        fx, fy, fw, fh = f["x"], f["y"], f["params"]["width_tiles"], f["params"]["height_tiles"]
        self.assertTrue(fx <= node["x"] < fx + fw and fy <= node["y"] < fy + fh, "El filtro esconde el nodo")
        servers = {s["id"]: s for s in self.result["world6"]["servers"]}
        self.assertTrue(servers["nodo_filtro"]["on_path"], "El camino desconecta el nodo del filtro")
        copy_v = next(e for e in lvl["enemies"] if e["type"] == "influencer_bot")
        self.assertTrue(copy_v["params"]["optimized"])
        self.assertEqual(section_of(lvl, copy_v["x"]), "Tramo 2 «Filtros»")
        self.assertEqual(sorted(o["params"]["threshold"] for o in of_type(lvl, "like_platform")), [15, 25])
        self.assertEqual(self.result["world6"]["remix"]["outside"], [], "Cada pieza en la zona remix de su mundo")

    def test_shadow_of_the_false_reflection(self):
        lvl = self.level
        refl = [e for e in lvl["enemies"] if e["type"] == "false_reflection"]
        self.assertEqual(len(refl), 1)
        zone = refl[0]["params"]["zone"]
        self.assertEqual(section_of(lvl, zone[0]), "Tramo 4 «Sombra»")
        plates = of_type(lvl, "pose_plate")
        doors = {o["params"]["id"] for o in of_type(lvl, "frame_door")}
        self.assertEqual(len(plates), 3)
        self.assertEqual({p["params"]["target"] for p in plates}, doors)
        for p in plates:
            self.assertTrue(zone[0] <= p["x"] < zone[0] + zone[2], "Placa %s en la sala de la sombra" % p["params"]["id"])

    def test_secrets(self):
        lvl = self.level
        secrets = {s["id"]: s for s in lvl["secrets"]}
        a = secrets["secreto_conversacion_guardada"]
        self.assertTrue(a["needs_debug"])
        self.assertEqual(a["memory_id"], "msg_6_2")
        self.assertFalse(any(in_zone(lvl, a["x"], a["y"], w) for w in range(1, 6)), "Fuera de las zonas remix")
        wall = obj(lvl, "pared_conversacion")
        self.assertTrue(wall["params"]["visible_only_with_debug"])
        self.assertIn("nodo_conversacion", a["gates"])
        self.assertEqual(section_of(lvl, a["x"]), "Tramo 4 «Sombra»")
        b = secrets["secreto_ruta_alternativa"]
        self.assertEqual((b["object"], b["reward"]), ("power_bank_pickup", "power_bank"))
        self.assertEqual(obj(lvl, "marco_ruta_alternativa")["type"], "small_frame")
        c = secrets["secreto_paquete_perdido"]
        frame = obj(lvl, "marco_paquete")
        hide = obj(lvl, "filtro_paquete")
        self.assertTrue(hide["x"] <= frame["x"] <= hide["x"] + hide["params"]["width_tiles"], "Marco tras un filtro")
        self.assertEqual(c["points"], 1)
        with open(os.path.join(ROOT, "data", "memories.json"), encoding="utf-8") as handle:
            mem = next(m for m in json.load(handle)["memories"] if m["id"] == "msg_6_2")
        self.assertEqual((mem["sender"], mem["level"], mem["secret"]), ("Tomi", "6-2", "secreto_conversacion_guardada"))

    def test_economy(self):
        lvl = self.level
        self.assertEqual("".join(lvl["grid"]).count("o"), 9, "6 de ruta + 2 del secreto A + 1 del C (§4.2)")
        self.assertEqual(sorted(c["params"]["id"] for c in of_type(lvl, "charger")), ["cargador_1", "cargador_2"])
        self.assertEqual(section_of(lvl, obj(lvl, "cargador_1")["x"]), "Tramo 2 «Filtros»")
        self.assertEqual(section_of(lvl, obj(lvl, "cargador_2")["x"]), "Tramo 4 «Sombra»")
        self.assertEqual(len(of_type(lvl, "power_bank_pickup")), 1)
        self.assertEqual(of_type(lvl, "extra_life_pickup"), [], "Sin vida extra")
        self.assertEqual([c["id"] for c in lvl["checkpoints"]], ["sync_1"])

    def test_exported_path_duration(self):
        duration = self.exported[0]["duration_s"]
        share = duration / self.level["target_duration_s"]
        self.assertTrue(0.40 <= share <= 0.55, "Camino %.1f s = %.0f %% de 660 s" % (duration, share * 100))
        actions = {s["action"] for s in self.exported[0]["steps"]}
        self.assertTrue({"airplane", "close_session", "disconnect_node"} <= actions, actions)

    def test_scene_up_to_date(self):
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_level.py"), "--check", LEVEL_PATH],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_playable_from_the_world_6_folder(self):
        with open(os.path.join(ROOT, "data", "hub.json"), encoding="utf-8") as handle:
            hub = json.load(handle)
        m6 = next(w for w in hub["worlds"] if w["id"] == "m6")
        row = next(lv for lv in m6["levels"] if lv["id"] == "6-2")
        self.assertTrue(row["playable"])
        self.assertTrue(next(lv for lv in m6["levels"] if lv["id"] == "6-3")["playable"], "6-3 jugable desde el paso 12")
        self.assertTrue(next(lv for lv in m6["levels"] if lv["id"] == "6-boss")["playable"], "Nodo Maestro desde el paso 14")


if __name__ == "__main__":
    unittest.main()
