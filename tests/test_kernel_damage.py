"""Dano de Kernel (2026-11-05; docs/propuesta-kernel.md §8.1): todo nivel de Kernel lleva enemy_damage_scale > 1
(perfil de data/lap_profiles.json), Caché no lo lleva, y ningun enemigo, jefe ni lo que lanzan resta Sync sin pasar
por GameState.apply_enemy_damage (que aplica la escala)."""
import glob
import json
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _load(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


class KernelDamageTest(unittest.TestCase):
    def test_profile_scale(self):
        scale = float(_load(os.path.join(ROOT, "data", "lap_profiles.json"))["2"]["enemy_damage_scale"])
        self.assertAlmostEqual(scale, 1.5)

    def test_levels(self):
        kernel = sorted(glob.glob(os.path.join(ROOT, "data", "levels", "*k.json")))
        self.assertEqual(len(kernel), 24)
        for path in kernel:
            level = _load(path)
            self.assertGreater(float(level.get("enemy_damage_scale", 1.0)), 1.0, path)
            base = os.path.join(ROOT, "data", "levels", level["base_level"] + ".json")
            self.assertNotIn("enemy_damage_scale", _load(base), base)
            scene = os.path.join(ROOT, "scenes", "levels", level["id"] + ".tscn")
            with open(scene, encoding="utf-8") as handle:
                self.assertIn("enemy_damage_scale = 1.5", handle.read(), scene)
        for path in glob.glob(os.path.join(ROOT, "data", "levels", "*.json")):
            if not path.endswith("k.json"):
                self.assertNotIn("enemy_damage_scale", _load(path), path)

    def test_enemies_use_scaled_damage(self):
        files = glob.glob(os.path.join(ROOT, "scripts", "enemies", "*.gd")) + \
            glob.glob(os.path.join(ROOT, "scripts", "bosses", "*.gd")) + \
            [os.path.join(ROOT, "scripts", "levels", n) for n in ("hunter_mirror.gd", "server_node.gd")]
        scaled = 0
        for path in files:
            with open(path, encoding="utf-8") as handle:
                code = [line for line in handle.read().splitlines() if not line.strip().startswith("#")]
            text = "\n".join(code)
            self.assertNotRegex(text, r"apply_sync_damage\(", path)
            self.assertNotRegex(text, r"sync_rate\s*-=", path)
            scaled += len(re.findall(r"apply_enemy_damage\(", text))
        self.assertGreaterEqual(scaled, 18)


if __name__ == "__main__":
    unittest.main()
