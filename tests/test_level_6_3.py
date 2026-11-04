"""Nivel 6-3 «Núcleo» (data/levels/6-3.json; paso 12 de docs/propuesta-mundo-6.md §11, 2026-11-03): esquema y
alcanzabilidad sin avisos, 320 x 14 en bandas como el 6-2 (A filas 9-12, B 5-7, C 1-3, con las capas de servidores
de las filas 8 y 4), tramos de §4.3 (Ofertas finales sube, Dominio baja, Todos vuelve a subir por las cinco zonas
remix 1 -> 5 y el Cierre es la sala del Protocolo), galeria (fotos como plataformas), Copias de Tienda con tentacion
fuerte, combos obligatorios (Filo por la ranura entre dos nodos, Embestida al nodo grande y Sismo a los tres
sectores), nodo de sesion entre dos Ofertas (contra el tiron), todas las copias en su zona remix, terminal del
Protocolo con la linea de Eco, secretos (A con el Debug y msg_6_3 de Mama, B tras una ranura de Filo), economia,
camino exportado y su duracion frente al objetivo (40-55 %), escena al dia y el 6-3 jugable desde la carpeta M6.
Uso: python3 tests/test_level_6_3.py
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

LEVEL_PATH = os.path.join(ROOT, "data", "levels", "6-3.json")
SECTIONS = [("Inicio «Galería»", 0, 19), ("Tramo 1 «Ofertas finales»", 20, 99), ("Tramo 2 «Dominio»", 100, 179),
            ("Tramo 3 «Todos»", 180, 299), ("Cierre «Protocolo»", 300, 319)]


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


def zone_world(level, x, y):
    for z in of_type(level, "remix_zone"):
        zx, zy, zw, zh = z["params"]["zone"]
        if zx <= x < zx + zw and zy <= y < zy + zh:
            return z["params"]["world"]
    return None


class Level63Test(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.level = load_level()
        cls.exported = []
        cls.result = vl.validate(copy.deepcopy(cls.level), export=cls.exported)

    def test_schema_and_reachability_without_warnings(self):
        self.assertEqual(vls.validate_level(self.level), [])
        self.assertTrue(self.result["ok"], self.result["errors"])
        self.assertEqual(self.result["warnings"], [], "El 6-3 valida sin avisos")

    def test_structure_and_bands(self):
        lvl = self.level
        self.assertEqual((lvl["id"], lvl["name"], lvl["world"], lvl["difficulty"], lvl["target_duration_s"]),
                         ("6-3", "Núcleo", 6, 5, 720))
        self.assertEqual((len(lvl["grid"][0]), len(lvl["grid"])), (320, 14), "320 x 14 en plantas (§4.3)")
        self.assertEqual([(s["name"], s["x_from"], s["x_to"]) for s in lvl["sections"]], SECTIONS)
        self.assertTrue(all(lvl["abilities_available"].values()), "Todo el kit, sin habilidad nueva")
        self.assertEqual(lvl["unlocks"], [{"type": "level", "id": "6-boss"}], "Desbloquea la fila del jefe")
        grid = lvl["grid"]
        for row, (c0, c1) in [(8, (20, 299)), (4, (20, 299))]:
            solid = sum(1 for c in range(c0, c1 + 1) if grid[row][c] == "#")
            self.assertGreater(solid / float(c1 - c0 + 1), 0.9, "Capa de la fila %d en %d-%d" % (row, c0, c1))
        self.assertEqual(len(self.exported), 1)
        rows = {}
        for s in self.exported[0]["steps"]:
            at = (s.get("from") or s.get("at") or {}).get("cell")
            if at:
                rows.setdefault(section_of(lvl, at[0]), set()).add(at[1])
        for name in ("Tramo 1 «Ofertas finales»", "Tramo 2 «Dominio»", "Tramo 3 «Todos»"):
            self.assertTrue({12, 7, 3} <= rows[name], "%s recorre las tres bandas: %s" % (name, sorted(rows[name])))

    def test_gallery_photos_are_platforms(self):
        lvl = self.level
        photos = of_type(lvl, "gallery_photo")
        self.assertEqual(len(photos), 10, "Cinco en la entrada y cinco sobre el foso del Tramo 1 (patron 33)")
        for prefix, section in (("foto_entrada_", "Inicio «Galería»"), ("foto_t1_", "Tramo 1 «Ofertas finales»")):
            group = sorted((p for p in photos if p["params"]["id"].startswith(prefix)), key=lambda p: p["x"])
            self.assertEqual([p["params"]["memory"] for p in group], ["boss_w%d_l1" % n for n in range(1, 6)],
                             "Una foto por mundo, en orden")
            self.assertTrue(all(section_of(lvl, p["x"]) == section for p in group))
            for p in group:
                for c in range(p["x"], p["x"] + 3):
                    self.assertEqual(lvl["grid"][p["y"]][c], ".", "La foto %s es el suelo del foso" % p["params"]["id"])
        lit = {ph["id"]: ph["lit"] for ph in self.result["world6"]["photos"]}
        self.assertTrue(all(lit.values()), "En Caché las diez estan encendidas")

    def test_store_copies_with_strong_pull(self):
        lvl = self.level
        copies = [e for e in lvl["enemies"] if e["type"] == "offer_sign" and e.get("params", {}).get("optimized")]
        self.assertGreaterEqual(len(copies), 5)
        for e in copies:
            self.assertEqual(e["params"]["pull_scale"], 1.5, "Tentacion fuerte (§3.3)")
            self.assertTrue(e["params"]["no_blink"])
            self.assertEqual(zone_world(lvl, e["x"], e["y"]), 5, "Copia de Tienda %s en una zona del Mundo 5" % e["id"])
        self.assertIn(section_of(lvl, copies[0]["x"]), ("Tramo 1 «Ofertas finales»",))
        self.assertTrue(of_type(lvl, "countdown_platform"), "Cuentas regresivas")
        self.assertEqual(self.result["world6"]["remix"]["outside"], [], "Cada pieza en la zona remix de su mundo")

    def test_mandatory_combos(self):
        lvl = self.level
        servers = {s["id"]: s for s in self.result["world6"]["servers"]}
        self.assertTrue(servers["nodo_grande"]["large"] and servers["nodo_grande"]["on_path"], "Nodo grande en el camino")
        rail = obj(lvl, "ranura_t2")
        left, right = obj(lvl, "nodo_ranura_1"), obj(lvl, "nodo_ranura_2")
        self.assertTrue(left["x"] < rail["x"] < right["x"], "Ranura entre dos nodos")
        self.assertTrue(servers["nodo_ranura_1"]["on_path"] and servers["nodo_ranura_2"]["on_path"])
        shelves = of_type(lvl, "clearance_shelf")
        self.assertEqual(len(shelves), 3)
        self.assertEqual({s["params"]["group"] for s in shelves}, {"saldos_t2"}, "Tres sectores del mismo grupo")
        steps = self.exported[0]["steps"]
        actions = [s["action"] for s in steps]
        self.assertIn("combo_edge", actions, "Filo")
        self.assertIn("combo_quake", actions, "Sismo")
        self.assertTrue(any(s["action"] == "disconnect_node" and s.get("cap") for s in steps), "Embestida a la tapa")
        for oid in ("ranura_t2", "nodo_grande", "saldos_t2_1"):
            self.assertEqual(section_of(lvl, obj(lvl, oid)["x"]), "Tramo 2 «Dominio»")

    def test_session_between_two_offers(self):
        lvl = self.level
        switch, node = obj(lvl, "modo_avion_tiron"), obj(lvl, "sesion_tiron")
        self.assertTrue(3.0 <= center_distance(switch, node) <= 4.0)
        offers = sorted((e for e in lvl["enemies"] if e["id"] in ("oferta_t2_este", "oferta_t2_oeste")),
                        key=lambda e: e["x"])
        self.assertEqual(len(offers), 2)
        self.assertFalse(any(e.get("params", {}).get("optimized") for e in offers), "No son copias: tiran en la zona")
        self.assertTrue(offers[0]["x"] <= node["x"] < switch["x"] <= offers[1]["x"], "El nodo, entre las dos Ofertas")
        times = {t["id"]: t for t in self.result["world6"]["session_times"]}
        self.assertGreaterEqual(times["sesion_tiron"]["left_s"], 1.5)

    def test_five_remix_zones_in_a_row(self):
        lvl = self.level
        zones = sorted((z for z in of_type(lvl, "remix_zone") if section_of(lvl, z["x"]) == "Tramo 3 «Todos»"),
                       key=lambda z: z["x"])
        self.assertEqual([z["params"]["world"] for z in zones], [1, 2, 3, 4, 5], "Cinco zonas seguidas, 1 -> 5")
        for a, b in zip(zones, zones[1:]):
            self.assertEqual(a["params"]["zone"][0] + a["params"]["zone"][2], b["params"]["zone"][0], "Sin huecos")
        kinds = {"alert_bubble": 1, "autoplay_video": 2, "influencer_bot": 3, "ghost": 4, "offer_sign": 5}
        seen = set()
        for e in lvl["enemies"]:
            if e.get("params", {}).get("optimized") and section_of(lvl, e["x"]) == "Tramo 3 «Todos»":
                self.assertEqual(zone_world(lvl, e["x"], e["y"]), kinds[e["type"]], e["id"])
                seen.add(e["type"])
        self.assertEqual(seen, set(kinds), "Todas las copias a la vez (Doc)")

    def test_protocol_terminal_and_eco_line(self):
        lvl = self.level
        terminal = obj(lvl, "terminal_protocolo")
        self.assertEqual(terminal["params"]["skin"], "protocol")
        self.assertEqual(section_of(lvl, terminal["x"]), "Cierre «Protocolo»")
        line = obj(lvl, "eco_optimizable")
        self.assertEqual(line["params"]["text"], "No puedes irte. Eres demasiado optimizable.")
        self.assertTrue(line["params"]["important"])
        self.assertTrue(line["x"] < terminal["x"], "Eco habla antes de llegar a la terminal")

    def test_secrets(self):
        lvl = self.level
        secrets = {s["id"]: s for s in lvl["secrets"]}
        a = secrets["secreto_antes_del_celular"]
        self.assertTrue(a["needs_debug"])
        self.assertEqual((a["memory_id"], a["points"]), ("msg_6_3", 4), "La mayor cantidad de puntos (Doc)")
        self.assertEqual(section_of(lvl, a["x"]), "Tramo 3 «Todos»")
        wall = obj(lvl, "pared_antes_del_celular")
        self.assertTrue(wall["params"]["visible_only_with_debug"])
        cx, cy, cw, ch = wall["params"]["cover"]
        points = [(x, y) for y, row in enumerate(lvl["grid"]) for x, c in enumerate(row) if c == "o"
                  and cx <= x < cx + cw and cy <= y < cy + ch]
        self.assertEqual(len(points), 4, "4 puntos en la sala del secreto A")
        b = secrets["secreto_copia_sin_optimizar"]
        self.assertEqual((b["object"], b["reward"]), ("power_bank_pickup", "power_bank"))
        self.assertIn("ranura_secreto_b", b["gates"], "El interruptor esta tras una ranura de Filo")
        self.assertIn("sesion_secreto_b", b["gates"])
        self.assertEqual(section_of(lvl, b["x"]), "Tramo 2 «Dominio»")
        self.assertEqual(len(secrets), 2, "Sin secreto C (§4.3)")
        with open(os.path.join(ROOT, "data", "memories.json"), encoding="utf-8") as handle:
            mem = next(m for m in json.load(handle)["memories"] if m["id"] == "msg_6_3")
        self.assertEqual((mem["sender"], mem["level"], mem["secret"]), ("Mamá", "6-3", "secreto_antes_del_celular"))

    def test_economy(self):
        lvl = self.level
        self.assertEqual("".join(lvl["grid"]).count("o"), 11, "7 de ruta + 4 del secreto A (§4.3)")
        self.assertEqual(sorted(c["params"]["id"] for c in of_type(lvl, "charger")), ["cargador_1", "cargador_2"])
        self.assertEqual(section_of(lvl, obj(lvl, "cargador_1")["x"]), "Tramo 1 «Ofertas finales»")
        self.assertEqual(section_of(lvl, obj(lvl, "cargador_2")["x"]), "Tramo 3 «Todos»")
        self.assertEqual(len(of_type(lvl, "power_bank_pickup")), 1)
        self.assertEqual(of_type(lvl, "extra_life_pickup"), [], "Sin vida extra")
        self.assertEqual([c["id"] for c in lvl["checkpoints"]], ["sync_1"])
        self.assertEqual(section_of(lvl, lvl["checkpoints"][0]["x"]), "Tramo 2 «Dominio»")

    def test_exported_path_duration(self):
        duration = self.exported[0]["duration_s"]
        share = duration / self.level["target_duration_s"]
        self.assertTrue(0.40 <= share <= 0.55, "Camino %.1f s = %.0f %% de 720 s" % (duration, share * 100))
        steps = self.exported[0]["steps"]
        actions = {s["action"] for s in steps}
        self.assertTrue({"airplane", "close_session", "disconnect_node"} <= actions, actions)
        # Cada nodo de sesion y de servidor del camino tiene su paso (ninguna busqueda por amenazas se lo come).
        targets = {s.get("target", {}).get("id") for s in steps if s["action"] in ("close_session", "disconnect_node")}
        on_path = {e["id"] for e in self.result["world6"]["sessions"] if e.get("on_path")}
        on_path |= {e["id"] for e in self.result["world6"]["servers"] if e.get("on_path")}
        self.assertEqual(on_path - targets, set())

    def test_scene_up_to_date(self):
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_level.py"), "--check", LEVEL_PATH],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_playable_from_the_world_6_folder(self):
        with open(os.path.join(ROOT, "data", "hub.json"), encoding="utf-8") as handle:
            hub = json.load(handle)
        m6 = next(w for w in hub["worlds"] if w["id"] == "m6")
        rows = {lv["id"]: lv for lv in m6["levels"]}
        self.assertTrue(rows["6-3"]["playable"])
        self.assertTrue(rows["6-boss"].get("playable"), "El jefe, jugable desde el paso 14 (2026-11-04)")


if __name__ == "__main__":
    unittest.main()
