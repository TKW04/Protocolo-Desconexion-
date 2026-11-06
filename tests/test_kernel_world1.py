"""Mundo 1 en Kernel (tanda K1 de docs/propuesta-kernel.md §8, pasos 7-10, 2026-11-04).

Cada nivel de Kernel se genera desde su nivel de Caché, data/lap_profiles.json y su parche
(data/levels/kernel/<id>.patch.json; tools/build_lap_level.py). Se comprueba:
- el JSON generado esta al dia con su parche y la escena con el JSON;
- valida sin errores ni avisos con el kit completo y su camino queda en el 40-55 % del objetivo;
- el negativo de cada componente (§2.4): sin la habilidad que exige (--without), no se completa (o su secreto
  «Sector dañado» no se alcanza);
- las piezas de la remezcla estan (copias, enemigos de otros mundos, componentes) y la fila del hub es jugable.
Uso: python3 -m unittest tests/test_kernel_world1.py (unos 2-3 min: las pasadas del validador van en paralelo)."""
import json
import os
import subprocess
import sys
import unittest
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import build_lap_level as blb  # noqa: E402

# id -> (negativos: habilidad -> texto que debe salir en algun error, tipos que el parche añade)
LEVELS = {
    "1-1k": {
        "without": {"dash": "no hay camino", "ground_pound": "muro Cargando mas", "compress": "sector_danado"},
        "types": {"loading_wall", "small_frame", "commenter", "sticker", "warning_sign", "notification_badge"},
        "copies": 11,
        "enemies": (13, 18),
    },
    "1-2k": {
        "without": {"compress": "no hay camino", "combo": "persiana persiana_actualizaciones", "debug": "no hay camino"},
        "types": {"small_frame", "glitch_wall", "shutter", "warning_sign"},
        "copies": 2,
        "enemies": (8, 11),
    },
    "1-3k": {
        # "allies=calc": sin la Linterna (en Kernel se conoce de serie), los pasos en tinta del tunel no existen.
        "without": {"combo": "saldos_k", "allies=calc": "no hay camino"},
        "types": {"clearance_shelf", "dark_zone", "ink_only", "sticker", "warning_sign"},
        "copies": 5,
        "enemies": (19, 23),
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


class KernelWorld1Test(unittest.TestCase):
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
        with ThreadPoolExecutor(max_workers=6) as pool:
            futures = {key: pool.submit(_validate, args) for key, args in jobs.items()}
            cls.results = {key: f.result() for key, f in futures.items()}

    def test_generated_and_scene_up_to_date(self):
        for lid in LEVELS:
            out, text = blb.build_from_patch(os.path.join(ROOT, blb.PATCH_DIR, "%s.patch.json" % lid))
            with open(out, encoding="utf-8") as handle:
                self.assertEqual(handle.read(), text, "%s generado al dia" % lid)
        run = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_level.py"), "--check"]
                             + [os.path.join(ROOT, "data", "levels", "%s.json" % lid) for lid in LEVELS],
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
            self.assertEqual(len(copies), spec["copies"], "%s: Copias de Notificación" % lid)
            # 2026-11-05 (prueba del usuario): toda Burbuja del M1 en Kernel es Copia de Notificación que caza.
            bubbles = [e for e in level["enemies"] if e["type"] == "alert_bubble"]
            self.assertEqual(len(bubbles), len(copies), "%s: ninguna Burbuja sin copiar" % lid)
            self.assertTrue(all(e["params"].get("hunt_tiles", 0) > 0 for e in bubbles), "%s: las copias cazan" % lid)
            signs = [e for e in level["enemies"] if e["type"] == "warning_sign"]
            self.assertTrue(2 <= len(signs) <= 4, "%s: 2-4 Avisos (%d)" % (lid, len(signs)))
            self.assertEqual(len(level["enemies"]), spec["enemies"][1], "%s: enemigos (antes %d)" % (lid, spec["enemies"][0]))
            self.assertTrue(rows[lid]["playable"], "%s jugable desde el hub" % lid)

    def test_avisos_are_dodged_by_the_path(self):
        for lid in LEVELS:
            info = self.results[(lid, None)].get("warning_signs") or []
            self.assertTrue(info, lid)
            self.assertEqual([i["id"] for i in info if i["hits"]], [], "%s: ningun rayo da en el camino" % lid)
            self.assertTrue(any(i["shots"] for i in info), "%s: los Avisos disparan" % lid)

    def test_world1_rules_only_touch_world1(self):
        profile = _load("data/lap_profiles.json")["2"]
        self.assertEqual(set(profile["world_enemy_rules"]) - {"*", "1"}, set(), "Solo reglas del M1 y comunes")
        level = _load("data/levels/2-1k.json")
        for e in level["enemies"]:
            self.assertNotIn("hunt_tiles", e.get("params", {}), "2-1k sin la caza del M1")

    def test_1_1k_failing_receiver(self):
        level = _load("data/levels/1-1k.json")
        receiver = next(o for o in level["objects"] if o["type"] == "receiver" and o["x"] == 56)
        self.assertIs(receiver["params"].get("fails"), True, "El receptor del 2a falla")
        self.assertEqual(receiver.get("help_id"), "receiver_broken", "Con su Q de «Receptor dañado»")
        bridge = next(o for o in level["objects"] if (o.get("params") or {}).get("id") == "puente_1")
        self.assertEqual(bridge.get("help_id"), "receiver_broken")
        self.assertNotIn("ability_pickup", [o["type"] for o in level["objects"]], "Chip del laser inerte: fuera")

    def test_1_2k_spam_secret_needs_debug(self):
        res = self.results[("1-2k", None)]
        info = {i["id"]: i for i in res["secrets"]["items"]}
        self.assertFalse(info["secreto_spam"]["without_debug"], "El Spam ya no se alcanza sin el Debug (K0)")
        self.assertTrue(info["secreto_spam"]["with_debug"])
        self.assertEqual(_load("data/levels/1-2k.json")["validation"]["snooze_required"], [])


if __name__ == "__main__":
    unittest.main()
