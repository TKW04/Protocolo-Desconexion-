"""Copias optimizadas del Mundo 6 en el esquema de niveles (2026-11-03, paso 3 de
docs/propuesta-mundo-6.md §11, §3.3): la sala data/levels/copias_test.json pasa el esquema y su
escena esta al dia; params.optimized solo es true / false, solo en los cinco tipos de la seccion
optimized.types de data/world6_objects.json y solo en niveles del Mundo 6; los params propios
(autoplay_video.pre_trigger_tiles, ghost.appear, offer_sign.pull_scale y no_blink) con su rango;
los filos de las copias son el debug_colors de su mundo (regla 5 de la paleta).
Uso: python3 -I tests/test_world6_copies_schema.py
"""

import copy
import json
import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import validate_level_schema as vls  # noqa: E402
import build_level  # noqa: E402
import palette_mundo6_provisional as pal  # noqa: E402

COPIAS_TEST = os.path.join(ROOT, "data", "levels", "copias_test.json")


def load(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


class CopiesSchemaTest(unittest.TestCase):
    def setUp(self):
        self.level = load(COPIAS_TEST)

    def errors(self, level):
        return vls.validate_level(level, ROOT)

    def enemy(self, level, eid):
        return next(e for e in level["enemies"] if e["id"] == eid)

    def assert_error(self, level, text):
        errors = self.errors(level)
        self.assertTrue(any(text in e for e in errors), "esperaba '%s' en %s" % (text, errors))

    def test_room_passes_and_scene_is_up_to_date(self):
        self.assertEqual(self.errors(self.level), [])
        self.assertEqual(build_level.main(["build_level", "--check", COPIAS_TEST]), 0)
        types = {e["type"] for e in self.level["enemies"] if e.get("params", {}).get("optimized")}
        self.assertEqual(types, {"alert_bubble", "autoplay_video", "influencer_bot", "ghost", "offer_sign"})

    def test_optimized_must_be_bool(self):
        level = copy.deepcopy(self.level)
        self.enemy(level, "copia_notificacion")["params"]["optimized"] = 1
        self.assert_error(level, "params.optimized debe ser true o false")

    def test_optimized_only_in_world_6(self):
        level = copy.deepcopy(self.level)
        level["world"] = 5
        self.assert_error(level, "solo van en niveles del Mundo 6")
        level = copy.deepcopy(self.level)
        level["world"] = 5
        for e in level["enemies"]:
            e["params"]["optimized"] = False
        self.assertFalse(any("Mundo 6" in e for e in self.errors(level)), "false vale en cualquier mundo")

    def test_optimized_only_in_the_five_types(self):
        level = copy.deepcopy(self.level)
        enemy = self.enemy(level, "copia_notificacion")
        enemy["type"] = "notification_badge"
        enemy["params"] = {"optimized": True}
        self.assert_error(level, "no tiene copia optimizada")

    def test_own_params_in_range(self):
        cases = [
            ("copia_feed", "pre_trigger_tiles", 9, "fuera de"),
            ("copia_feed", "pre_trigger_tiles", 1.5, "debe ser un entero"),
            ("copia_chat", "appear", "arriba", "debe ser uno de"),
            ("copia_tienda", "pull_scale", 3, "fuera de"),
            ("copia_tienda", "no_blink", 1, "debe ser true o false"),
        ]
        for eid, key, value, text in cases:
            level = copy.deepcopy(self.level)
            self.enemy(level, eid)["params"][key] = value
            self.assert_error(level, text)

    def test_edges_are_the_world_debug_colors(self):
        self.assertEqual(pal.check_rules(), [])
        edges = load(os.path.join(ROOT, "data", "world6_objects.json"))["optimized"]["edge_colors"]
        hud = load(os.path.join(ROOT, "data", "hud.json"))["debug_colors"]
        self.assertEqual(sorted(edges), ["1", "2", "3", "4", "5"])
        for world, value in edges.items():
            self.assertEqual(value, hud[world])


if __name__ == "__main__":
    unittest.main()
