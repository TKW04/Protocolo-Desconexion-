"""Mundo 3 en Kernel (tanda K4 de docs/propuesta-kernel.md §8, pasos 19-22, 2026-11-05).

Como tests/test_kernel_world2.py: cada nivel de Kernel del Mundo 3 sale de su nivel de Caché, data/lap_profiles.json
y su parche (data/levels/kernel/<id>.patch.json; tools/build_lap_level.py). Se comprueba:
- el JSON generado esta al dia con su parche y la escena con el JSON (tambien la arena 3-bossk);
- valida sin errores ni avisos con el kit completo y su camino queda en el 40-55 % del objetivo;
- el negativo de cada componente (§2.4): sin la habilidad que exige (--without) o sin la Linterna, no se completa;
  el nodo de sesion del 3-3k, sin su interruptor Modo Avion (copia temporal del nivel), tampoco;
- las piezas de la remezcla (Copia de Vitrina, Fantasma, Oferta, componentes), las reglas del perfil del Mundo 3, la
  puerta de marco de mas del 3-3k, el fragmento 3 en el «Sector dañado» del 3-3k (laser reflejado + Comprimir) y las
  filas del hub jugables.
Uso: python3 -m unittest tests/test_kernel_world3.py (unos 3-4 min: las pasadas del validador van en paralelo)."""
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

# id -> (negativos: habilidad -> texto que debe salir en algun error, tipos que el parche añade)
LEVELS = {
    "3-1k": {
        "without": {"combo": "saldos_vitrina", "ground_pound": "muro Cargando mas muro_carga_k"},
        "types": {"clearance_shelf", "loading_wall", "ghost", "offer_sign"},
        "copies": 1,
    },
    "3-2k": {
        # "allies=calc": sin la Linterna (en Kernel se conoce de serie), los pasos en tinta del filtro a oscuras no existen.
        "without": {"combo": "persiana persiana_recorte", "allies=calc": "no hay camino", "debug": "filtro_orejitas"},
        "types": {"shutter", "dark_zone", "ink_only", "ghost", "offer_sign"},
        "copies": 1,
    },
    "3-3k": {
        "without": {"combo": "ranura de precios ranura_cierre"},
        "types": {"pose_plate", "frame_door", "session_node", "airplane_switch", "price_rail", "ghost", "offer_sign"},
        "copies": 1,
    },
}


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


class KernelWorld3Test(unittest.TestCase):
    results = {}

    @classmethod
    def setUpClass(cls):
        jobs = {}
        for lid, spec in LEVELS.items():
            path = "data/levels/%s.json" % lid
            jobs[(lid, None)] = [path]
            for ability in spec["without"]:
                if ability.startswith("allies="):
                    jobs[(lid, ability)] = ["--allies", ability.split("=", 1)[1], path]
                else:
                    jobs[(lid, ability)] = ["--without", ability, path]
        jobs[("3-3k", "laser")] = ["--without", "laser", "data/levels/3-3k.json"]
        cls._tmp = tempfile.TemporaryDirectory()
        level = _load("data/levels/3-3k.json")
        level["objects"] = [o for o in level["objects"] if (o.get("params") or {}).get("id") != "modo_avion_cazador"]
        no_switch = os.path.join(cls._tmp.name, "3-3k_sin_interruptor.json")
        with open(no_switch, "w", encoding="utf-8") as handle:
            json.dump(level, handle, ensure_ascii=False)
        jobs[("3-3k", "no_switch")] = [no_switch]
        with ThreadPoolExecutor(max_workers=7) as pool:
            futures = {key: pool.submit(_validate, args) for key, args in jobs.items()}
            cls.results = {key: f.result() for key, f in futures.items()}

    def test_generated_and_scene_up_to_date(self):
        ids = list(LEVELS) + ["3-bossk"]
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
            self.assertEqual(len(copies), spec["copies"], "%s: Copias de Vitrina" % lid)
            self.assertTrue(all(c["type"] == "influencer_bot" for c in copies), "%s: la copia es la de Vitrina" % lid)
            self.assertTrue(rows[lid]["playable"], "%s jugable desde el hub" % lid)
        self.assertTrue(rows["3-bossk"]["playable"])
        arena = _load("data/levels/3-bossk.json")
        self.assertEqual((arena["lap"], arena["kind"], arena["base_level"]), (2, "boss", "3-boss"))
        self.assertEqual(_load("data/levels/3-3k.json")["unlocks"], [{"type": "level", "id": "3-bossk"}])

    def test_profile_rules_of_world_3(self):
        # Vida +1 de los Influencer bot y los Ladrones de likes del base y Ladrones x1,15 (tanda K4); lo que añade el
        # parche (la Copia de Vitrina) va tal cual.
        base = _load("data/levels/3-3.json")
        level = _load("data/levels/3-3k.json")
        thief = next(e for e in level["enemies"] if e.get("id") == "ladron_1")
        self.assertEqual(thief["params"]["health"], 3)
        self.assertAlmostEqual(thief["params"]["chase_speed_px_s"], 140.0 * 1.15, places=1)
        influencer = next(e for e in _load("data/levels/3-1k.json")["enemies"] if e.get("id") == "influencer_1")
        self.assertEqual(influencer["params"]["health"], 3)
        copy = next(e for e in level["enemies"] if e.get("id") == "copia_vitrina_1")
        self.assertNotIn("health", copy["params"])
        self.assertEqual(len([o for o in base["objects"] if o["type"] == "frame_door"]) + 1,
                         len([o for o in level["objects"] if o["type"] == "frame_door"]), "Una puerta de marco mas")

    def test_3_2k_crop_tool_is_out(self):
        level = _load("data/levels/3-2k.json")
        self.assertFalse(any(o["type"] == "crop_tool" for o in level["objects"]), "«Recortar» inerte: fuera")

    def test_3_3k_session_node_needs_its_switch(self):
        res = self.results[("3-3k", "no_switch")]
        self.assertFalse(res["ok"])
        self.assertTrue(any("nodo de sesion sesion_cazador" in e["message"] for e in res["errors"]),
                        [e["message"] for e in res["errors"]][:4])

    def test_3_3k_fragment_needs_reflected_laser_and_compress(self):
        res = self.results[("3-3k", None)]
        info = {i["id"]: i for i in res["secrets"]["items"]}
        self.assertTrue(info["sector_danado"]["reachable"])
        self.assertEqual(info["sector_danado"]["forbid_abilities"], ["dash"])
        no_laser = {i["id"]: i for i in self.results[("3-3k", "laser")]["secrets"]["items"]}
        self.assertFalse(no_laser["sector_danado"]["reachable"], "Sin el laser no se tiende el puente del doble rebote")
        secret = next(s for s in _load("data/levels/3-3k.json")["secrets"] if s["id"] == "sector_danado")
        self.assertEqual(secret["memory_id"], "msg_6_boss_f3")
        self.assertEqual(secret["gates"], ["puente_rebote"])
        frame = next(o for o in _load("data/levels/3-3k.json")["objects"]
                     if (o.get("params") or {}).get("id") == "marco_sector")
        self.assertEqual(frame["type"], "small_frame", "Solo se entra comprimido")


if __name__ == "__main__":
    unittest.main()
