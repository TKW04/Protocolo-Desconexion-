"""Generador de niveles por vuelta (paso 3 de docs/propuesta-kernel.md §8, 2026-11-04):
tools/build_lap_level.py une el nivel de Caché, el perfil de data/lap_profiles.json y el parche de
data/levels/kernel/<id>k.patch.json en un JSON completo. Un parche vacio da el nivel de Caché con el
perfil aplicado; --check detecta un JSON generado desfasado; receiver.fails es un param booleano."""
import copy
import json
import os
import shutil
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import build_lap_level as blb  # noqa: E402
import validate_level_schema  # noqa: E402


def _load(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return json.load(handle)


class EmptyPatchTest(unittest.TestCase):
    def setUp(self):
        self.base = _load("data/levels/1-1.json")
        self.level = blb.generate(self.base, {"base": "1-1", "lap": 2})

    def test_identity_fields(self):
        self.assertEqual(self.level["id"], "1-1k")
        self.assertEqual(self.level["base_level"], "1-1")
        self.assertEqual(self.level["lap"], 2)
        self.assertEqual(self.level["lap_look"], "kernel")
        self.assertIn("GENERADO", self.level["_notes"])
        self.assertEqual(list(self.level)[:2], ["_notes", "id"])

    def test_profile_is_applied(self):
        self.assertEqual(self.level["difficulty"], self.base["difficulty"] + 1, "Dificultad +1")
        self.assertEqual(self.level["target_duration_s"], round(self.base["target_duration_s"] * 1.1))
        self.assertEqual(self.level["unlocks"], [{"type": "level", "id": "1-2k"}], "Desbloquea la fila de Kernel")
        kit = self.level["abilities_available"]
        for ability in ("pulse", "laser", "debug", "dash", "ground_pound", "compress", "combo"):
            self.assertIs(kit[ability], True, "Kit completo de Caché: %s" % ability)
        self.assertNotIn("eco_encounter", [o["type"] for o in self.level["objects"]], "Eco ya es conocido")
        base_bubbles = {e["id"]: e for e in self.base["enemies"]}
        for enemy in self.level["enemies"]:
            before = base_bubbles[enemy["id"]]["params"]
            self.assertAlmostEqual(enemy["params"]["patrol_speed_px_s"],
                                   round(before["patrol_speed_px_s"] * 1.15, 3), msg=enemy["id"])
            self.assertEqual(enemy["params"]["health"], before.get("health", 2.0) + 1, "Vida +1: %s" % enemy["id"])

    def test_everything_else_is_the_cache_level(self):
        changed = {"_notes", "id", "base_level", "lap", "lap_look", "difficulty", "target_duration_s",
                   "abilities_available", "objects", "enemies", "unlocks"}
        for key, value in self.base.items():
            if key not in changed:
                self.assertEqual(self.level[key], value, key)
        self.assertEqual(self.level["grid"], self.base["grid"])
        kept = [o for o in self.base["objects"] if o["type"] != "eco_encounter"]
        self.assertEqual(self.level["objects"], kept, "Los objetos del 1-1 no tienen reglas del perfil")

    def test_the_base_is_not_modified(self):
        self.assertEqual(self.base, _load("data/levels/1-1.json"))

    def test_generated_cache_levels_pass_the_schema(self):
        for base_id in ("1-1", "1-2", "1-3"):
            level = blb.generate(_load("data/levels/%s.json" % base_id), {"base": base_id})
            self.assertEqual(validate_level_schema.validate_level(level, ROOT), [], base_id)

    def test_timers_and_rhythm_respect_their_floors(self):
        level = blb.generate(_load("data/levels/1-3.json"), {"base": "1-3"})
        tunnel = next(o for o in level["objects"] if o["type"] == "alarm_tunnel")
        self.assertEqual([s["cycle_s"] for s in tunnel["params"]["stages"]], [1.8, 1.44, 1.4],
                         "Compas -10 %% sin bajar de 1,4 s")
        level = blb.generate(_load("data/levels/1-2.json"), {"base": "1-2"})
        lector = next(o for o in level["objects"] if o["type"] == "laser_receiver")
        self.assertEqual(lector["params"]["window_s"], 5.1, "Lector 6 -> 5,1 s (-15 %)")
        timers = [o["params"]["timer_s"] for o in level["objects"] if o["type"] == "reminder_platform"]
        self.assertGreaterEqual(min(timers), 1.0, "Acotado al rango del catalogo")


    def test_rule_defaults_when_the_catalog_has_none(self):
        # Tanda K6: count_s de la cuenta regresiva vive en la seccion countdown_platform (no en defaults del
        # catalogo): la regla del perfil trae su valor de partida (defaults) y la cuenta baja un 15 %.
        level = blb.generate(_load("data/levels/5-1.json"), {"base": "5-1"})
        counts = {o["params"]["id"]: o["params"]["count_s"] for o in level["objects"] if o["type"] == "countdown_platform"}
        self.assertTrue(counts)
        self.assertEqual(set(counts.values()), {4.25}, "5 -> 4,25 s")
        params = {"count_s": 6.0}
        blb._scale_params(params, {"scale": {"count_s": 0.5}, "defaults": {"count_s": 5.0}}, {}, {"count_s": {"min": 3}})
        self.assertEqual(params["count_s"], 3, "La instancia manda sobre defaults y se acota al rango")


class PatchTest(unittest.TestCase):
    def setUp(self):
        self.base = _load("data/levels/1-1.json")

    def test_patch_wins_and_edits(self):
        patch = {"base": "1-1", "set": {"name": "Bandeja de entrada (Kernel)"},
                 "remove": ["burbuja_t1a"],
                 "set_params": {"burbuja_t1b": {"patrol_speed_px_s": 50.0, "health": None}},
                 "add_enemies": [{"id": "nueva", "type": "alert_bubble", "x": 40, "y": 9,
                                  "params": {"patrol_speed_px_s": 60.0}}],
                 "grid": [{"x": 0, "y": 0, "rows": ["##"]}]}
        level = blb.generate(self.base, patch)
        ids = [e["id"] for e in level["enemies"]]
        self.assertNotIn("burbuja_t1a", ids)
        # world_enemy_rules del Mundo 1 (2026-11-05): despues del parche, toda Burbuja es Copia que caza.
        world1 = {"optimized": True, "hunt_tiles": 6.0}
        t1b = next(e for e in level["enemies"] if e["id"] == "burbuja_t1b")
        self.assertEqual(t1b["params"], dict({"patrol_range_px": 192.0, "patrol_speed_px_s": 50.0}, **world1))
        added = next(e for e in level["enemies"] if e["id"] == "nueva")
        self.assertEqual(added["params"], dict({"patrol_speed_px_s": 60.0}, **world1),
                         "Lo que añade el parche no se escala (solo las reglas del mundo)")
        self.assertEqual(level["name"], "Bandeja de entrada (Kernel)")
        self.assertEqual(level["grid"][0][:2], "##")

    def test_objects_without_id_by_position(self):
        patch = {"base": "1-1", "set_params": {"receiver@56,9": {"fails": True}},
                 "remove": ["receiver@153,9"]}
        level = blb.generate(self.base, patch)
        receiver = next(o for o in level["objects"] if o["type"] == "receiver" and o["x"] == 56)
        self.assertIs(receiver["params"]["fails"], True)
        self.assertFalse(any(o["type"] == "receiver" and o["x"] == 153 for o in level["objects"]))
        with self.assertRaises(blb.PatchError):
            blb.generate(self.base, {"base": "1-1", "remove": ["receiver@1,1"]})

    def test_world_rules_apply_after_the_patch_only_in_their_world(self):
        # 2026-11-05: world_enemy_rules["1"] (M1) y ["*"] (todo Kernel: el zarpazo del Ladron de likes).
        profile = blb.load_profile(2)
        level = blb.generate(self.base, {"base": "1-1", "add_enemies": [
            {"id": "pr", "type": "notification_badge", "x": 40, "y": 7}]})
        badge = next(e for e in level["enemies"] if e["id"] == "pr")
        for key, value in profile["world_enemy_rules"]["1"]["notification_badge"]["set"].items():
            self.assertEqual(badge["params"][key], value, key)
        base2 = _load("data/levels/2-1.json")
        level2 = blb.generate(base2, {"base": "2-1", "add_enemies": [
            {"id": "lt", "type": "like_thief", "x": 5, "y": 5}]})
        thief = next(e for e in level2["enemies"] if e["id"] == "lt")
        self.assertGreater(thief["params"]["swipe_damage"], 0.0, "Zarpazo en todo Kernel")
        self.assertFalse(any("hunt_tiles" in (e.get("params") or {}) for e in level2["enemies"]), "Sin reglas del M1")
        arena = blb.generate(_load("data/levels/3-boss.json"), {"base": "3-boss"})
        self.assertFalse(any("swipe_damage" in (e.get("params") or {}) for e in arena["enemies"]), "Arenas: sin cambios")

    def test_world_2_scroll_objects_and_skip(self):
        # 2026-11-10 (Kernel M2): world_scroll_rules (sin paradas, mas rapido, sin tramos lentos), world_object_rules
        # (clones que persiguen), la regla del mundo se suma a la de "*" (el Ladron conserva el zarpazo) y
        # world_rules_skip deja un enemigo sin las reglas del mundo.
        profile = blb.load_profile(2)
        rule = profile["world_scroll_rules"]["2"]
        base = _load("data/levels/2-3.json")
        level = blb.generate(base, {"base": "2-3", "world_rules_skip": ["video_rafagas"], "add_enemies": [
            {"id": "lt", "type": "like_thief", "x": 5, "y": 5}]})
        self.assertTrue(all(s["respawn_only"] for s in level["scroll"]["stops"]))
        for stage, old in zip(level["scroll"]["stages"], base["scroll"]["stages"]):
            self.assertGreaterEqual(stage["speed_tiles_s"], rule["min_speed_tiles_s"] - 1e-9)
            self.assertGreater(stage["speed_tiles_s"], old["speed_tiles_s"] * 1.15)
        zones = [o for o in level["objects"] if o["type"] == "clone_zone"]
        self.assertTrue(zones and all(z["params"]["chase_speed_px_s"] > 0 for z in zones))
        thief = next(e for e in level["enemies"] if e["id"] == "lt")
        self.assertGreater(thief["params"]["swipe_damage"], 0.0, "Zarpazo de '*'")
        self.assertEqual(thief["params"]["chase_speed_px_s"], 200.0, "Y la regla del M2")
        videos = {e["id"]: e.get("params", {}) for e in level["enemies"] if e["type"] == "autoplay_video"}
        self.assertNotIn("optimized", videos["video_rafagas"], "world_rules_skip")
        self.assertTrue(videos["video_historias"]["optimized"], "Los demas videos son Copias de Feed")
        self.assertNotIn("_world_rules_skip", level)
        own = blb.generate(base, {"base": "2-3", "scroll_rule": {"speed_scale": 1.0}})
        self.assertNotIn("respawn_only", own["scroll"]["stops"][0], "scroll_rule del parche sustituye la del mundo")
        m1 = blb.generate(self.base, {"base": "1-1"})
        self.assertNotIn("scroll", m1)

    def test_set_path_keeps_the_profile_elsewhere(self):
        # Tanda K3: set_path cambia un valor anidado (la zona que arma la inversion del 2-3k) y el resto de la
        # seccion conserva lo que escalo el perfil (velocidades del scroll +15 %).
        base = _load("data/levels/2-3.json")
        plain = blb.generate(base, {"base": "2-3"})
        level = blb.generate(base, {"base": "2-3", "set_path": {"scroll/reverses/0/trigger": [6, 101, 6, 2]}})
        self.assertEqual(level["scroll"]["reverses"][0]["trigger"], [6, 101, 6, 2])
        self.assertEqual(level["scroll"]["stages"], plain["scroll"]["stages"])
        self.assertEqual(level["scroll"]["reverses"][0]["duration_s"], plain["scroll"]["reverses"][0]["duration_s"])
        for bad in ("scroll/no_existe", "scroll/reverses/9/trigger", "grid/x"):
            with self.assertRaises(blb.PatchError):
                blb.generate(base, {"base": "2-3", "set_path": {bad: 1}})

    def test_errors(self):
        with self.assertRaises(blb.PatchError):
            blb.generate(self.base, {"base": "1-1", "remove": ["no_existe"]})
        with self.assertRaises(blb.PatchError):
            blb.generate(self.base, {"base": "1-1", "grid": [{"x": 299, "y": 0, "rows": ["###"]}]})


class BossArenaTest(unittest.TestCase):
    def test_boss_arena_keeps_its_numbers(self):
        # Paso 10 (1-bossk): la arena de siempre con lap 2; los numeros de Kernel son la tabla laps.2 del jefe.
        base = _load("data/levels/1-boss.json")
        level = blb.generate(base, {"base": "1-boss"})
        self.assertEqual((level["id"], level["base_level"], level["lap"], level["lap_look"]), ("1-bossk", "1-boss", 2, "kernel"))
        for key, value in base.items():
            if key not in ("_notes", "id"):
                self.assertEqual(level[key], value, key)


class CheckTest(unittest.TestCase):
    """--check en una copia minima del repo (no toca data/levels/)."""

    def setUp(self):
        self.root = tempfile.mkdtemp()
        for rel in ("data/levels/1-1.json", "data/lap_profiles.json", "data/hub.json"):
            os.makedirs(os.path.dirname(os.path.join(self.root, rel)), exist_ok=True)
            shutil.copy(os.path.join(ROOT, rel), os.path.join(self.root, rel))
        shutil.copytree(os.path.join(ROOT, "data", "enemies"), os.path.join(self.root, "data", "enemies"))
        for name in os.listdir(os.path.join(ROOT, "data")):
            if name.startswith("world") and name.endswith("_objects.json"):
                shutil.copy(os.path.join(ROOT, "data", name), os.path.join(self.root, "data", name))
        os.makedirs(os.path.join(self.root, blb.PATCH_DIR))
        self.patch = os.path.join(self.root, blb.PATCH_DIR, "1-1k.patch.json")
        with open(self.patch, "w", encoding="utf-8") as handle:
            json.dump({"base": "1-1"}, handle)

    def tearDown(self):
        shutil.rmtree(self.root)

    def run_tool(self, *args):
        return blb.main(["build_lap_level.py", "--root", self.root] + list(args))

    def test_check_detects_drift(self):
        out = os.path.join(self.root, "data", "levels", "1-1k.json")
        self.assertEqual(self.run_tool("--check"), 1, "Sin generar: desfasado")
        self.assertEqual(self.run_tool(), 0)
        self.assertTrue(os.path.exists(out))
        self.assertEqual(self.run_tool("--check"), 0, "Al dia")
        with open(self.patch, "w", encoding="utf-8") as handle:
            json.dump({"base": "1-1", "set": {"name": "Otro"}}, handle)
        self.assertEqual(self.run_tool("--check"), 1, "El parche cambio")
        self.assertEqual(self.run_tool(), 0)
        level = json.load(open(out, encoding="utf-8"))
        level["difficulty"] = 1
        with open(out, "w", encoding="utf-8") as handle:
            handle.write(blb.dumps(level))
        self.assertEqual(self.run_tool("--check"), 1, "Editado a mano")

    def test_patch_name_must_match(self):
        wrong = os.path.join(self.root, blb.PATCH_DIR, "otro.patch.json")
        shutil.move(self.patch, wrong)
        self.assertEqual(self.run_tool(wrong), 1)

    def test_no_patches_is_fine_in_the_repo(self):
        # Los parches del repo (tanda K1 en adelante) tienen su JSON generado al dia.
        self.assertEqual(blb.main(["build_lap_level.py", "--check"]), 0)


class KernelLookTest(unittest.TestCase):
    """Aspecto Kernel (paso 5): carteles con una letra «▒» y la capa KernelGlitch en la escena."""

    def test_glitch_text(self):
        self.assertEqual(blb.glitch_text("Notificaciones"), "Notific▒ciones")
        self.assertEqual(blb.glitch_text("a b"), "▒ b")
        self.assertEqual(blb.glitch_text("..."), "...")
        self.assertEqual(blb.glitch_text(""), "")

    def test_feed_signs_get_a_broken_letter(self):
        base = _load("data/levels/2-1.json")
        level = blb.generate(base, {"base": "2-1"})
        before = [o["params"]["text"] for o in base["objects"] if o["type"] == "feed_sign"]
        after = [o["params"]["text"] for o in level["objects"] if o["type"] == "feed_sign"]
        self.assertTrue(before, "El 2-1 tiene carteles")
        for old, new in zip(before, after):
            self.assertEqual(new.count("▒"), 1, new)
            self.assertEqual(len(new), len(old))

    def test_scene_has_the_glitch_layer_only_in_kernel(self):
        import build_level
        base = _load("data/levels/1-1.json")
        cache = build_level.build_scene(copy.deepcopy(base))
        kernel = build_level.build_scene(blb.generate(base, {"base": "1-1"}))
        self.assertNotIn("KernelGlitch", cache, "Caché sin la capa")
        self.assertIn('[node name="KernelGlitch" type="Node2D" parent="."]', kernel)
        self.assertIn("res://scripts/levels/kernel_glitch.gd", kernel)
        self.assertLess(kernel.index('name="Background"'), kernel.index('name="KernelGlitch"'))
        self.assertLess(kernel.index('name="KernelGlitch"'), kernel.index('name="Tiles"'), "Detras de los tiles")

    def test_glitch_color_is_not_red(self):
        look = blb.load_profile(2)["kernel_look"]
        h = look["color"].lstrip("#")
        r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
        self.assertTrue(b >= r and g >= r, "Rojo = dano: el glitch es gris azulado")
        self.assertLessEqual(look["alpha"], 0.4)


class FailingReceiverSchemaTest(unittest.TestCase):
    def test_fails_must_be_bool(self):
        level = blb.generate(_load("data/levels/1-1.json"), {"base": "1-1"})
        receiver = next(o for o in level["objects"] if o["type"] == "receiver")
        receiver["params"]["fails"] = True
        self.assertEqual(validate_level_schema.validate_level(copy.deepcopy(level), ROOT), [])
        receiver["params"]["fails"] = "si"
        errors = validate_level_schema.validate_level(level, ROOT)
        self.assertTrue(any("fails debe ser true o false" in e for e in errors), errors)


if __name__ == "__main__":
    unittest.main()
