"""Mundo 4 en Kernel (tanda K5 de docs/propuesta-kernel.md §8, pasos 24-27, 2026-11-05).

Como tests/test_kernel_world3.py: cada nivel de Kernel del Mundo 4 sale de su nivel de Caché, data/lap_profiles.json
y su parche (data/levels/kernel/<id>.patch.json; tools/build_lap_level.py). Se comprueba:
- el JSON generado esta al dia con su parche y la escena con el JSON (tambien la arena 4-bossk);
- valida sin errores ni avisos con el kit completo y su camino queda en el 40-55 % del objetivo;
- el negativo de cada componente (§2.4): sin la habilidad que exige (--without), el nivel no se completa; el nodo de
  sesion del 4-3k, sin su interruptor Modo Avion (copia temporal del nivel), tampoco;
- las piezas de la remezcla (Copia de Chat, Burbuja, video en autoplay, componentes), las reglas del perfil del
  Mundo 4 (Trolls, Fantasmas, Stickers, zonas «Visto» con ciclo, ola), el cambio de lado del 4-1k, el «¿Deshacer
  escritura?» tras la pared con glitch del 4-2k, la ola que sale antes en el 4-3k, el fragmento 4 en el «Sector
  dañado» del 4-1k (Linterna + Filo) y las filas del hub jugables.
Uso: python3 -m unittest tests/test_kernel_world4.py (unos 3-4 min: las pasadas del validador van en paralelo)."""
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

# id -> (negativos: habilidades -> texto que debe salir en algun error, tipos que el parche añade, enemigos foraneos)
LEVELS = {
    "4-1k": {
        "without": {"combo": "ranura de precios ranura_piso3", "pulse,ground_pound": "nodo de servidor nodo_azotea"},
        "types": {"price_rail", "server_node", "dark_zone", "ink_only", "alert_bubble"},
    },
    "4-2k": {
        "without": {"debug": "deshacer_4_2", "combo": "persiana persiana_grupo", "dash": "no hay camino"},
        "types": {"glitch_wall", "shutter", "autoplay_video"},
    },
    "4-3k": {
        "without": {"combo": "saldos_ola", "pulse": "nodo de sesion sesion_ola"},
        "types": {"clearance_shelf", "session_node", "airplane_switch", "alert_bubble"},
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


def _obj(level, oid):
    return next(o for o in level["objects"] if (o.get("params") or {}).get("id") == oid)


class KernelWorld4Test(unittest.TestCase):
    results = {}

    @classmethod
    def setUpClass(cls):
        jobs = {}
        for lid, spec in LEVELS.items():
            path = "data/levels/%s.json" % lid
            jobs[(lid, None)] = [path]
            for ability in spec["without"]:
                jobs[(lid, ability)] = ["--without", ability, path]
        jobs[("4-1k", "allies=calc")] = ["--allies", "calc", "data/levels/4-1k.json"]
        cls._tmp = tempfile.TemporaryDirectory()
        level = _load("data/levels/4-3k.json")
        level["objects"] = [o for o in level["objects"] if (o.get("params") or {}).get("id") != "modo_avion_ola"]
        no_switch = os.path.join(cls._tmp.name, "4-3k_sin_interruptor.json")
        with open(no_switch, "w", encoding="utf-8") as handle:
            json.dump(level, handle, ensure_ascii=False)
        jobs[("4-3k", "no_switch")] = [no_switch]
        with ThreadPoolExecutor(max_workers=7) as pool:
            futures = {key: pool.submit(_validate, args) for key, args in jobs.items()}
            cls.results = {key: f.result() for key, f in futures.items()}

    def test_generated_and_scene_up_to_date(self):
        ids = list(LEVELS) + ["4-bossk"]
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
            self.assertEqual(len(copies), 1, "%s: una Copia de Chat" % lid)
            self.assertEqual((copies[0]["type"], copies[0]["params"].get("appear")), ("ghost", "front"),
                             "%s: la copia es la de Chat (aparece delante)" % lid)
            self.assertFalse(any(o["type"] == "flashlight_pickup" for o in level["objects"]),
                             "%s: la Linterna ya se conoce en Kernel" % lid)
            self.assertTrue(rows[lid]["playable"], "%s jugable desde el hub" % lid)
        self.assertTrue(rows["4-bossk"]["playable"])
        arena = _load("data/levels/4-bossk.json")
        self.assertEqual((arena["lap"], arena["kind"], arena["base_level"]), (2, "boss", "4-boss"))
        self.assertEqual(_load("data/levels/4-3k.json")["unlocks"], [{"type": "level", "id": "4-bossk"}])

    def test_profile_rules_of_world_4(self):
        # Vida +1 de Trolls y Fantasmas del base, x1,15 de la patrulla de los Fantasmas y de la persecucion de los
        # Stickers, la espera de las zonas «Visto» con ciclo -15 % y la ola +15 % (tanda K5); lo que añade el parche
        # (la Copia de Chat) va tal cual.
        level_1 = _load("data/levels/4-1k.json")
        troll = next(e for e in level_1["enemies"] if e["id"] == "troll_1")
        self.assertEqual(troll["params"]["health"], 3)
        sticker = next(e for e in level_1["enemies"] if e["id"] == "acechador_piso2")
        self.assertAlmostEqual(sticker["params"]["chase_speed_px_s"], 120.0 * 1.15, places=1)
        self.assertAlmostEqual(_obj(level_1, "visto_ciclo")["params"]["off_s"], 5.0 * 0.85, places=2)
        level_3 = _load("data/levels/4-3k.json")
        ghost = next(e for e in level_3["enemies"] if e["id"] == "fantasma_voces_1")
        self.assertEqual(ghost["params"]["health"], 3)
        self.assertAlmostEqual(ghost["params"]["patrol_speed_px_s"], 60.0 * 1.15, places=1)
        copy = next(e for e in level_3["enemies"] if e["id"] == "copia_chat_1")
        self.assertNotIn("health", copy["params"])

    def test_4_1k_first_floor_changes_side(self):
        base = _load("data/levels/4-1.json")
        level = _load("data/levels/4-1k.json")
        for oid, before, after in (("b1_otra", (19, 73), (1, 73)), ("b1_vemos", (1, 70), (19, 70))):
            self.assertEqual((_obj(base, oid)["x"], _obj(base, oid)["y"]), before)
            self.assertEqual((_obj(level, oid)["x"], _obj(level, oid)["y"]), after, "%s cambia de lado" % oid)

    def test_4_1k_fragment_needs_flashlight_and_edge(self):
        info = {i["id"]: i for i in self.results[("4-1k", None)]["secrets"]["items"]}
        self.assertTrue(info["sector_danado"]["reachable"])
        for key in ("combo", "allies=calc"):
            other = {i["id"]: i for i in self.results[("4-1k", key)]["secrets"]["items"]}
            self.assertFalse(other["sector_danado"]["reachable"], "Sin %s no se llega al fragmento" % key)
        level = _load("data/levels/4-1k.json")
        secret = next(s for s in level["secrets"] if s["id"] == "sector_danado")
        self.assertEqual(secret["memory_id"], "msg_6_boss_f4")
        self.assertEqual(secret["gates"], ["ranura_sector"])
        self.assertEqual(_obj(level, "ranura_sector")["type"], "price_rail")
        self.assertEqual(_obj(level, "tinta_sector")["type"], "ink_only")

    def test_4_2k_undo_prompt_behind_glitch_wall(self):
        level = _load("data/levels/4-2k.json")
        wall = _obj(level, "pared_deshacer")
        self.assertEqual(wall["type"], "glitch_wall")
        self.assertTrue(wall["params"]["visible_only_with_debug"])
        self.assertLess(wall["x"], _obj(level, "deshacer_4_2")["x"], "La pared tapa la salita del panel")
        secret = next(s for s in level["secrets"] if s["id"] == "secreto_silenciado")
        self.assertTrue(secret["needs_debug"], "El Debug es obligatorio para salir del Inicio")

    def test_4_3k_wave_starts_earlier_and_faster(self):
        base = _obj(_load("data/levels/4-3.json"), "ola_leido")["params"]
        wave = _obj(_load("data/levels/4-3k.json"), "ola_leido")["params"]
        self.assertLess(wave["start_col"], base["start_col"], "La ola sale antes")
        for b, k in zip(base["sections"], wave["sections"]):
            self.assertAlmostEqual(k["speed_tiles_s"], min(2.0, b["speed_tiles_s"] * 1.15), places=2)
        self.assertEqual(wave["sections"][-1]["speed_to_tiles_s"], 2.0, "Acotada a speed_max")

    def test_4_3k_session_node_needs_its_switch(self):
        res = self.results[("4-3k", "no_switch")]
        self.assertFalse(res["ok"])
        self.assertTrue(any("nodo de sesion sesion_ola" in e["message"] for e in res["errors"]),
                        [e["message"] for e in res["errors"]][:4])


if __name__ == "__main__":
    unittest.main()
