"""Mundo 6 en Kernel (tanda K7 de docs/propuesta-kernel.md §8, paso 32, 2026-11-05).

Como tests/test_kernel_world5.py: cada nivel de Kernel del Mundo 6 sale de su nivel de Caché, data/lap_profiles.json
y su parche (data/levels/kernel/<id>.patch.json; tools/build_lap_level.py). Se comprueba:
- el JSON generado esta al dia con su parche y la escena con el JSON (tambien la arena 6-bossk);
- valida sin errores ni avisos con el kit completo y su camino queda en el 40-55 % del objetivo;
- el negativo de cada componente (§2.4): sin la habilidad que exige (--without) o sin la Linterna (--allies calc), el
  nivel no se completa; los dos nodos de sesion del 6-1k y el de la estanteria del 6-3k, sin su interruptor Modo Avion
  (copias temporales del nivel), tampoco;
- las piezas de la remezcla, la regla del perfil del Mundo 6 (zona Modo Avion -15 %), la sombra del 6-2k con menos
  retraso, las seis zonas remix del Tramo 3 del 6-3k y las filas del hub jugables;
- la arena 6-bossk valida con las variantes de Kernel del Nodo Maestro (y la 6-boss de Caché sin ellas).
Uso: python3 -m unittest tests/test_kernel_world6.py (unos 5-6 min: las pasadas del validador van en paralelo)."""
import json
import os
import tempfile
import subprocess
import sys
import unittest
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import build_lap_level as blb  # noqa: E402

# id -> (negativos: argumentos -> texto que debe salir en algun error, tipos que el parche añade)
LEVELS = {
    "6-1k": {
        "without": {"--without compress": "marco_t3"},
        "types": {"session_node", "airplane_switch", "remix_zone", "small_frame", "like_thief"},
    },
    "6-2k": {
        "without": {"--without combo": "persiana persiana_t4", "--allies calc": "no hay camino"},
        "types": {"dark_zone", "ink_only", "shutter", "remix_zone", "like_thief", "troll_mimic"},
    },
    "6-3k": {
        "without": {"--without combo": "Combinacion"},
        "types": {"clearance_shelf", "session_node", "airplane_switch", "price_rail", "server_node", "remix_zone"},
    },
}
NO_SWITCH = {"6-1k": ("modo_avion_doble", "sesion_doble"), "6-3k": ("modo_avion_saldos", "sesion_saldos")}


def _load(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return json.load(handle)


def _validate(args):
    env = dict(os.environ)
    env["PATH"] = "/usr/bin:" + env.get("PATH", "")
    run = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tools", "validate_level.py"), "--json"] + args,
                         cwd=ROOT, capture_output=True, text=True, env=env)
    out = json.loads(run.stdout)
    return next(iter(out.values()))


def _obj(level, oid):
    return next(o for o in level["objects"] if (o.get("params") or {}).get("id") == oid)


class KernelWorld6Test(unittest.TestCase):
    results = {}

    @classmethod
    def setUpClass(cls):
        jobs = {}
        for lid, spec in LEVELS.items():
            path = "data/levels/%s.json" % lid
            jobs[(lid, None)] = [path]
            for args in spec["without"]:
                jobs[(lid, args)] = args.split() + [path]
        cls._tmp = tempfile.TemporaryDirectory()
        for lid, (switch, _) in NO_SWITCH.items():
            level = _load("data/levels/%s.json" % lid)
            level["objects"] = [o for o in level["objects"] if (o.get("params") or {}).get("id") != switch]
            path = os.path.join(cls._tmp.name, "%s_sin_interruptor.json" % lid)
            with open(path, "w", encoding="utf-8") as handle:
                json.dump(level, handle, ensure_ascii=False)
            jobs[(lid, "no_switch")] = [path]
        jobs[("6-bossk", None)] = ["data/levels/6-bossk.json"]
        jobs[("6-boss", None)] = ["data/levels/6-boss.json"]
        with ThreadPoolExecutor(max_workers=7) as pool:
            futures = {key: pool.submit(_validate, args) for key, args in jobs.items()}
            cls.results = {key: f.result() for key, f in futures.items()}

    @classmethod
    def tearDownClass(cls):
        cls._tmp.cleanup()

    def test_generated_and_scene_up_to_date(self):
        ids = list(LEVELS) + ["6-bossk"]
        for lid in ids:
            out, text = blb.build_from_patch(os.path.join(ROOT, blb.PATCH_DIR, "%s.patch.json" % lid))
            with open(out, encoding="utf-8") as handle:
                self.assertEqual(handle.read(), text, "%s generado al dia" % lid)
        run = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_level.py"), "--check"]
                             + [os.path.join(ROOT, "data", "levels", "%s.json" % lid) for lid in ids],
                             cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)

    def test_validates_without_warnings_in_the_band(self):
        for lid in LEVELS:
            res = self.results[(lid, None)]
            self.assertTrue(res["ok"], "%s: %s" % (lid, res["errors"]))
            self.assertEqual(res["warnings"], [], lid)
            budget = res.get("world6", {}).get("budget") or res.get("world5", {}).get("budget")
            self.assertTrue(40.0 <= budget["pct"] <= 55.0, "%s: %s" % (lid, budget))

    def test_component_negatives(self):
        for lid, spec in LEVELS.items():
            for args, text in spec["without"].items():
                res = self.results[(lid, args)]
                self.assertFalse(res["ok"], "%s con %s deberia fallar" % (lid, args))
                self.assertTrue(any(text in e["message"] for e in res["errors"]),
                                "%s con %s: %s" % (lid, args, [e["message"] for e in res["errors"]][:4]))

    def test_session_nodes_need_their_switch(self):
        for lid, (_, node) in NO_SWITCH.items():
            res = self.results[(lid, "no_switch")]
            self.assertFalse(res["ok"], lid)
            self.assertTrue(any(node in e["message"] for e in res["errors"]),
                            "%s: %s" % (lid, [e["message"] for e in res["errors"]][:4]))

    def test_remix_pieces_and_hub_rows(self):
        hub = _load("data/hub.json")
        rows = {lv["id"]: lv for w in hub["worlds"] for lv in w.get("levels", [])}
        for lid, spec in LEVELS.items():
            level = _load("data/levels/%s.json" % lid)
            self.assertEqual((level["lap"], level["lap_look"], level["base_level"]), (2, "kernel", lid[:-1]))
            kinds = {o["type"] for o in level["objects"]} | {e["type"] for e in level["enemies"]}
            self.assertTrue(spec["types"] <= kinds, "%s: faltan %s" % (lid, spec["types"] - kinds))
            self.assertTrue(rows[lid]["playable"], "%s jugable desde el hub" % lid)
        self.assertTrue(rows["6-bossk"]["playable"])
        self.assertEqual(_load("data/levels/6-3k.json")["unlocks"], [{"type": "level", "id": "6-bossk"}])

    def test_profile_rule_of_world_6(self):
        # Zona Modo Avion -15 % (tanda K7) en los interruptores del base; los del parche llevan su active_s.
        base = _load("data/levels/6-1.json")
        level = _load("data/levels/6-1k.json")
        self.assertNotIn("active_s", _obj(base, "modo_avion_ensenar")["params"])
        self.assertAlmostEqual(_obj(level, "modo_avion_ensenar")["params"]["active_s"], 6.0 * 0.85, places=2)
        self.assertAlmostEqual(_obj(level, "modo_avion_doble")["params"]["active_s"], 5.1, places=2)
        times = {t["id"]: t for t in self.results[("6-1k", None)]["world6"]["session_times"]}
        self.assertEqual(times["sesion_doble_a"]["left_s"], times["sesion_doble_b"]["left_s"],
                         "Los dos nodos de la misma zona se cierran a la vez")

    def test_6_2k_shadow_has_less_delay(self):
        enemy = next(e for e in _load("data/levels/6-2k.json")["enemies"] if e["id"] == "sombra_reflejo")
        self.assertLess(enemy["params"]["delay_s"], 1.0)

    def test_6_3k_has_six_remix_zones_in_tramo_3(self):
        level = _load("data/levels/6-3k.json")
        zones = sorted((o["params"]["zone"][0], o["params"]["world"]) for o in level["objects"]
                       if o["type"] == "remix_zone" and o["params"]["zone"][0] >= 180)
        self.assertEqual([w for _, w in zones], [1, 2, 3, 4, 5, 1], zones)

    def test_6_bossk_arena_validates_with_kernel_variants(self):
        res = self.results[("6-bossk", None)]
        self.assertTrue(res["ok"], res["errors"])
        mk = res["boss"].get("master_kernel", {})
        self.assertEqual(set(mk), {"ceiling", "mirror", "defrag"})
        self.assertEqual(mk["mirror"]["copy_delays_s"], [0.7, 1.4])
        self.assertNotIn("master_kernel", self.results[("6-boss", None)]["boss"], "Caché sin variantes")


if __name__ == "__main__":
    unittest.main()
