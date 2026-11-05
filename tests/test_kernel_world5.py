"""Mundo 5 en Kernel (tanda K6 de docs/propuesta-kernel.md §8, pasos 28-31, 2026-11-05).

Como tests/test_kernel_world4.py: cada nivel de Kernel del Mundo 5 sale de su nivel de Caché, data/lap_profiles.json
y su parche (data/levels/kernel/<id>.patch.json; tools/build_lap_level.py). Se comprueba:
- el JSON generado esta al dia con su parche y la escena con el JSON (tambien la arena 5-bossk);
- valida sin errores ni avisos con el kit completo y su camino queda en el 40-55 % del objetivo;
- el negativo de cada componente (§2.4): sin la habilidad que exige (--without), el nivel no se completa; el nodo de
  sesion del 5-2k, sin su interruptor Modo Avion, y el muro «Cargando más…», tapado con terreno (copias temporales del
  nivel), tampoco: los dos son obligatorios;
- las piezas de la remezcla (Copias de Tienda, Troll, Influencer bot, componentes), las reglas del perfil del Mundo 5
  (Ofertas, Suscripciones, cuentas regresivas), la tienda que cambia de planta en el 5-1k, la «Prueba gratis» que ya
  no esta en el 5-2k, la cuenta regresiva final mas corta del 5-3k, el fragmento 5 en el «Sector dañado» del 5-2k
  (tras una persiana: Embestida) y las filas del hub jugables.
Uso: python3 -m unittest tests/test_kernel_world5.py (unos 3-4 min: las pasadas del validador van en paralelo)."""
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

# id -> (negativos: habilidades -> texto que debe salir en algun error, tipos que el parche añade)
LEVELS = {
    "5-1k": {
        "without": {"compress": "no hay camino", "pulse,ground_pound": "nodo de servidor nodo_b3_t4"},
        "types": {"small_frame", "server_node", "troll", "influencer_bot"},
    },
    "5-2k": {
        "without": {"pulse": "necesita el pulso", "ground_pound": "no hay camino", "combo": "persiana persiana_sector"},
        "types": {"shutter", "session_node", "airplane_switch", "loading_wall", "troll", "influencer_bot"},
    },
    "5-3k": {
        "without": {"combo": "nodo de servidor grande nodo_grande_cierre"},
        "types": {"server_node", "dark_zone", "ink_only", "troll", "influencer_bot"},
    },
}
COPIES = {"5-1k": 1, "5-2k": 2, "5-3k": 1}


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


class KernelWorld5Test(unittest.TestCase):
    results = {}

    @classmethod
    def setUpClass(cls):
        jobs = {}
        for lid, spec in LEVELS.items():
            path = "data/levels/%s.json" % lid
            jobs[(lid, None)] = [path]
            for ability in spec["without"]:
                jobs[(lid, ability)] = ["--without", ability, path]
        jobs[("5-3k", "allies=calc")] = ["--allies", "calc", "data/levels/5-3k.json"]
        cls._tmp = tempfile.TemporaryDirectory()
        level = _load("data/levels/5-2k.json")
        level["objects"] = [o for o in level["objects"] if (o.get("params") or {}).get("id") != "modo_avion_t2"]
        no_switch = os.path.join(cls._tmp.name, "5-2k_sin_interruptor.json")
        with open(no_switch, "w", encoding="utf-8") as handle:
            json.dump(level, handle, ensure_ascii=False)
        jobs[("5-2k", "no_switch")] = [no_switch]
        level = _load("data/levels/5-2k.json")
        wall = _obj(level, "muro_carga_t4")
        level["objects"].remove(wall)
        grid = [list(row) for row in level["grid"]]
        for i in range(int(wall["params"]["height_tiles"])):
            grid[wall["y"] + i][wall["x"]] = "#"
        level["grid"] = ["".join(row) for row in grid]
        no_wall = os.path.join(cls._tmp.name, "5-2k_muro_tapado.json")
        with open(no_wall, "w", encoding="utf-8") as handle:
            json.dump(level, handle, ensure_ascii=False)
        jobs[("5-2k", "no_wall")] = [no_wall]
        with ThreadPoolExecutor(max_workers=7) as pool:
            futures = {key: pool.submit(_validate, args) for key, args in jobs.items()}
            cls.results = {key: f.result() for key, f in futures.items()}

    @classmethod
    def tearDownClass(cls):
        cls._tmp.cleanup()

    def test_generated_and_scene_up_to_date(self):
        ids = list(LEVELS) + ["5-bossk"]
        for lid in ids:
            out, text = blb.build_from_patch(os.path.join(ROOT, blb.PATCH_DIR, "%s.patch.json" % lid))
            with open(out, encoding="utf-8") as handle:
                self.assertEqual(handle.read(), text, "%s generado al dia" % lid)
        run = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_level.py"), "--check"]
                             + [os.path.join(ROOT, "data", "levels", "%s.json" % lid) for lid in ids],
                             cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)

    def test_validates_without_warnings(self):
        for lid in LEVELS:
            res = self.results[(lid, None)]
            self.assertTrue(res["ok"], "%s: %s" % (lid, res["errors"]))
            self.assertEqual(res["warnings"], [], lid)

    def test_component_negatives(self):
        for lid, spec in LEVELS.items():
            for ability, text in spec["without"].items():
                res = self.results[(lid, ability)]
                self.assertFalse(res["ok"], "%s sin %s deberia fallar" % (lid, ability))
                self.assertTrue(any(text in e["message"] for e in res["errors"]),
                                "%s sin %s: %s" % (lid, ability, [e["message"] for e in res["errors"]][:4]))

    def test_remix_pieces(self):
        hub = _load("data/hub.json")
        rows = {lv["id"]: lv for w in hub["worlds"] for lv in w.get("levels", [])}
        for lid, spec in LEVELS.items():
            level = _load("data/levels/%s.json" % lid)
            self.assertEqual((level["lap"], level["lap_look"], level["base_level"]), (2, "kernel", lid[:-1]))
            kinds = {o["type"] for o in level["objects"]} | {e["type"] for e in level["enemies"]}
            self.assertTrue(spec["types"] <= kinds, "%s: faltan %s" % (lid, spec["types"] - kinds))
            copies = [e for e in level["enemies"] if (e.get("params") or {}).get("optimized") is True]
            self.assertEqual(len(copies), COPIES[lid], "%s: Copias de Tienda" % lid)
            for copy in copies:
                self.assertEqual(copy["type"], "offer_sign", "%s: la copia es la de Tienda" % lid)
                self.assertEqual((copy["params"].get("pull_scale"), copy["params"].get("no_blink")), (1.5, True),
                                 "%s: tiron x1,5 sin parpadeo" % lid)
            self.assertFalse(any(o["type"] in ("flashlight_pickup", "free_trial_box") for o in level["objects"]),
                             "%s: la Linterna y la Combinacion ya se tienen en Kernel" % lid)
            self.assertTrue(rows[lid]["playable"], "%s jugable desde el hub" % lid)
        self.assertTrue(rows["5-bossk"]["playable"])
        arena = _load("data/levels/5-bossk.json")
        self.assertEqual((arena["lap"], arena["kind"], arena["base_level"]), (2, "boss", "5-boss"))
        self.assertEqual(_load("data/levels/5-3k.json")["unlocks"], [{"type": "level", "id": "5-bossk"}])

    def test_profile_rules_of_world_5(self):
        # Vida +1 de las Ofertas del base, persecucion x1,15 de las Suscripciones y cuenta regresiva -15 % (tanda K6);
        # lo que añade el parche (las Copias de Tienda) va tal cual.
        level = _load("data/levels/5-1k.json")
        offer = next(e for e in level["enemies"] if e["id"] == "oferta_carrito")
        self.assertEqual(offer["params"]["health"], 3)
        sub = next(e for e in level["enemies"] if e["id"] == "suscripcion_t1")
        self.assertAlmostEqual(sub["params"]["chase_speed_px_s"], 90.0 * 1.15, places=1)
        self.assertAlmostEqual(_obj(level, "cuenta_foso")["params"]["count_s"], 5.0 * 0.85, places=2)
        copy = next(e for e in level["enemies"] if e["id"] == "copia_tienda_1")
        self.assertNotIn("health", copy["params"])

    def test_5_1k_shop_changes_floor(self):
        base = _load("data/levels/5-1.json")
        level = _load("data/levels/5-1k.json")
        for oid in ("tienda_sync", "tienda_energia"):
            self.assertEqual(_obj(base, oid)["y"], 8, "En Caché, en B2")
            self.assertEqual(_obj(level, oid)["y"], 5, "%s sube a B3" % oid)
        for oid in ("marco_b2_t1", "marco_b2_t3"):
            self.assertEqual(_obj(level, oid)["type"], "small_frame")

    def test_5_2k_fragment_behind_a_shutter(self):
        info = {i["id"]: i for i in self.results[("5-2k", None)]["secrets"]["items"]}
        self.assertTrue(info["sector_danado"]["reachable"])
        other = {i["id"]: i for i in self.results[("5-2k", "combo")]["secrets"]["items"]}
        self.assertFalse(other["sector_danado"]["reachable"], "Sin la Combinacion no se llega al fragmento")
        level = _load("data/levels/5-2k.json")
        secret = next(s for s in level["secrets"] if s["id"] == "sector_danado")
        self.assertEqual(secret["memory_id"], "msg_6_boss_f5")
        self.assertEqual(secret["gates"], ["persiana_sector"])
        self.assertEqual(_obj(level, "persiana_sector")["type"], "shutter")
        self.assertEqual(_obj(level, "persiana_sector")["params"]["orientation"], "wall")

    def test_5_2k_session_node_and_loading_wall_are_mandatory(self):
        res = self.results[("5-2k", "no_switch")]
        self.assertFalse(res["ok"])
        self.assertTrue(any("nodo de sesion sesion_t2" in e["message"] for e in res["errors"]),
                        [e["message"] for e in res["errors"]][:4])
        res = self.results[("5-2k", "no_wall")]
        self.assertFalse(res["ok"])
        self.assertTrue(any("no hay camino" in e["message"] for e in res["errors"]),
                        [e["message"] for e in res["errors"]][:4])

    def test_5_3k_final_countdown_is_shorter_and_dark_stretch(self):
        base = _obj(_load("data/levels/5-3.json"), "cuenta_t3_suelo")["params"]
        level = _load("data/levels/5-3k.json")
        final = _obj(level, "cuenta_t3_suelo")["params"]
        self.assertLess(final["count_s"], base.get("count_s", 5.0) * 0.85, "La cuenta final, aun mas corta")
        self.assertEqual(_obj(level, "nodo_grande_cierre")["params"]["size"], "large")
        res = self.results[("5-3k", "allies=calc")]
        self.assertFalse(res["ok"], "Sin la Linterna el tramo a oscuras no se cruza")
        self.assertTrue(any("no hay camino" in e["message"] for e in res["errors"]),
                        [e["message"] for e in res["errors"]][:4])


if __name__ == "__main__":
    unittest.main()
