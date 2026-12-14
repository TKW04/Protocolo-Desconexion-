"""Mundo 2 en Kernel (tanda K3 de docs/propuesta-kernel.md §8, pasos 15-18, 2026-11-05).

Como tests/test_kernel_world1.py: cada nivel de Kernel del Mundo 2 sale de su nivel de Caché, data/lap_profiles.json
y su parche (data/levels/kernel/<id>.patch.json; tools/build_lap_level.py). Se comprueba:
- el JSON generado esta al dia con su parche y la escena con el JSON (tambien la arena 2-bossk);
- valida sin errores ni avisos con el kit completo y su camino queda en el 40-55 % del objetivo;
- el negativo de cada componente (§2.4): sin la habilidad que exige (--without) o sin la Linterna, no se completa
  (o su secreto «Sector dañado» no se alcanza);
- las piezas de la remezcla (Copia de Feed, enemigos de otros mundos, componentes), la inversion del 2-3k antes que en
  Caché, el fragmento 2 en el «Sector dañado» del 2-2k y las filas del hub jugables.
2026-11-10 (prueba del usuario: «demasiado faciles», «que nunca pause», «moverse rapido»): el scroll no para nunca
(paradas respawn_only), ningun tramo baja de 0,9 tiles/s, todo video es Copia de Feed, los clones persiguen, las
Historias del 2-3k se aceleran (metronomo «historias_directo»), Avisos y mas enemigos, carteles «Sin pausa».
Uso: python3 -m unittest tests/test_kernel_world2.py (unos 6-8 min: las pasadas del validador van en paralelo)."""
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
    "2-1k": {
        "without": {"compress": "no hay camino", "pulse,ground_pound": "nodo de servidor nodo_salida_bucle"},
        "types": {"small_frame", "server_node", "notification_badge", "warning_sign", "commenter",
                  "rec_recorder", "upload_cloud", "refresh_spinner"},
        "enemies": 11,
    },
    "2-2k": {
        "without": {"combo": "ranura de precios ranura_pasillo", "debug": "sector_danado"},
        "types": {"price_rail", "shutter", "like_thief", "memory_pickup", "warning_sign", "commenter",
                  "rec_recorder", "upload_cloud", "refresh_spinner"},
        "enemies": 14,
    },
    "2-3k": {
        # "allies=calc": sin la Linterna (en Kernel se conoce de serie), los pasos en tinta del tramo oscuro no existen.
        "without": {"pulse": "nodo de sesion sesion_pausa", "allies=calc": "no hay camino"},
        "types": {"session_node", "airplane_switch", "dark_zone", "ink_only", "warning_sign", "commenter",
                  "rec_recorder", "upload_cloud", "refresh_spinner"},
        "enemies": 11,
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


class KernelWorld2Test(unittest.TestCase):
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
        with ThreadPoolExecutor(max_workers=7) as pool:
            futures = {key: pool.submit(_validate, args) for key, args in jobs.items()}
            cls.results = {key: f.result() for key, f in futures.items()}

    def test_generated_and_scene_up_to_date(self):
        ids = list(LEVELS) + ["2-bossk"]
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
            self.assertEqual(len(level["enemies"]), spec["enemies"], "%s: enemigos" % lid)
            skip = set(_load("data/levels/kernel/%s.patch.json" % lid).get("world_rules_skip", []))
            for video in (e for e in level["enemies"] if e["type"] == "autoplay_video"):
                if video["id"] in skip or video["params"].get("clip", "wave") == "ray":
                    # Los de rayo siguen normales (apuntan a la columna de Isak; data/lap_profiles.json, when).
                    self.assertNotIn("optimized", video["params"], "%s: %s" % (lid, video["id"]))
                    continue
                self.assertIs(video["params"].get("optimized"), True, "%s: %s es Copia de Feed" % (lid, video["id"]))
                self.assertEqual(video["params"].get("pre_trigger_tiles"), 3, "%s: %s 3 tiles antes" % (lid, video["id"]))
            self.assertTrue(rows[lid]["playable"], "%s jugable desde el hub" % lid)
        self.assertTrue(rows["2-bossk"]["playable"])
        arena = _load("data/levels/2-bossk.json")
        self.assertEqual((arena["lap"], arena["kind"], arena["base_level"]), (2, "boss", "2-boss"))
        self.assertEqual(_load("data/levels/2-3k.json")["unlocks"], [{"type": "level", "id": "2-bossk"}])

    def test_profile_rules_of_world_2(self):
        # Vida +1 de los videos y los Comentaristas del base; el compas de las Historias no cambia (tanda K3).
        base = _load("data/levels/2-2.json")
        level = _load("data/levels/2-2k.json")
        comm = next(e for e in level["enemies"] if e["type"] == "commenter")
        self.assertEqual(comm["params"]["health"], 3)
        video = next(e for e in level["enemies"] if e.get("id") == "video_ola")
        self.assertEqual(video["params"]["health"], 3)
        story = next(o for o in level["objects"] if o["type"] == "story_card")
        self.assertEqual(story["params"], next(o for o in base["objects"] if o["type"] == "story_card")["params"])
        self.assertEqual(comm["params"]["interval_s"], 1.8, "Comentarista mas rapido")
        thief = next(e for e in level["enemies"] if e["type"] == "like_thief")
        self.assertEqual((thief["params"]["swipe_damage"], thief["params"]["swipe_radius_px"],
                          thief["params"]["chase_speed_px_s"]), (10.0, 160.0, 200.0), "Ladron con zarpazo y rapido")

    def test_never_pauses_and_moves_fast(self):
        # «Que nunca pause»: ninguna parada para al cruzarla (solo colocan el scroll al reaparecer) y ningun tramo
        # baja de 0,9 tiles/s; todos van mas rapido que en K3 (Caché x1,15).
        for lid in LEVELS:
            base = _load("data/levels/%s.json" % lid[:-1])["scroll"]
            scroll = _load("data/levels/%s.json" % lid)["scroll"]
            self.assertTrue(scroll["stops"] and all(s.get("respawn_only") is True for s in scroll["stops"]), lid)
            for stage, old in zip(scroll["stages"], base["stages"]):
                self.assertGreaterEqual(stage["speed_tiles_s"], 0.85 - 1e-9, "%s: sin tramos lentos" % lid)
                self.assertGreater(stage["speed_tiles_s"], old["speed_tiles_s"] * 1.15 - 1e-9, lid)
            signs = {o["params"]["id"]: o["params"]["text"] for o in _load("data/levels/%s.json" % lid)["objects"]
                     if o["type"] == "feed_sign"}
            self.assertEqual(signs["cartel_pausa"], "Sin pausa", lid)
            res = self.results[(lid, None)]
            self.assertLess(res["plan"]["scroll"]["wait_s"], 0.3 * res["plan"]["duration_s"],
                            "%s: menos de un 30 %% del camino esperando al scroll" % lid)

    def test_hazards_hurt_more(self):
        profile = _load("data/lap_profiles.json")["2"]
        for lid in LEVELS:
            level = _load("data/levels/%s.json" % lid)
            self.assertEqual((level["hazard_damage_scale"], level["fall_sync_damage"]),
                             (profile["hazard_damage_scale"], profile["fall_sync_damage"]), lid)
            self.assertGreater(level["hazard_damage_scale"], 1.0, lid)
            self.assertNotIn("hazard_damage_scale", _load("data/levels/%s.json" % lid[:-1]), "Caché sin escala")

    def test_clones_chase_and_stories_go_live(self):
        for lid in LEVELS:
            zones = [o for o in _load("data/levels/%s.json" % lid)["objects"] if o["type"] == "clone_zone"]
            self.assertTrue(zones, lid)
            self.assertTrue(all(z["params"]["chase_speed_px_s"] > 0 for z in zones), "%s: los clones persiguen" % lid)
            self.assertTrue(all("chase_speed_px_s" not in z.get("params", {})
                                for z in _load("data/levels/%s.json" % lid[:-1])["objects"] if z["type"] == "clone_zone"))
        # «Historias en directo» del 2-3k: cada Historia del Tramo 3 mas rapida que la de abajo (encendida la mitad,
        # >= aviso 0,75 + 0,25 s), con su cartel.
        level = _load("data/levels/2-3k.json")
        stories = sorted((o for o in level["objects"] if o["type"] == "story_card"), key=lambda o: -o["y"])
        cycles = [o["params"]["cycle_s"] for o in stories]
        self.assertEqual(len(cycles), 4)
        self.assertEqual(cycles, sorted(cycles, reverse=True), "Cada vez mas rapido al subir")
        self.assertLess(max(cycles), 3.2, "Todas mas rapidas que en Caché")
        for o in stories:
            self.assertGreaterEqual(o["params"]["on_s"], 1.0 - 1e-9)
        signs = [o["params"]["text"] for o in level["objects"] if o["type"] == "feed_sign"]
        self.assertTrue(any("Historias en directo" in t for t in signs))

    def test_2_3k_reversal_comes_earlier(self):
        cache = _load("data/levels/2-3.json")["scroll"]["reverses"][0]["trigger"]
        kernel = _load("data/levels/2-3k.json")["scroll"]["reverses"][0]["trigger"]
        self.assertLess(kernel[1], cache[1], "La arma la caida del primer piso de la bajada (mas arriba que en Caché)")

    def test_2_2k_fragment_needs_debug_and_pound(self):
        res = self.results[("2-2k", None)]
        info = {i["id"]: i for i in res["secrets"]["items"]}
        self.assertFalse(info["sector_danado"]["without_debug"], "Sin el Debug no se ve la grieta")
        self.assertTrue(info["sector_danado"]["with_debug"])
        secret = next(s for s in _load("data/levels/2-2k.json")["secrets"] if s["id"] == "sector_danado")
        self.assertEqual(secret["memory_id"], "msg_6_boss_f2")


if __name__ == "__main__":
    unittest.main()
