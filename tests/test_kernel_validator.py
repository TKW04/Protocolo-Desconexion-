"""Validador por vuelta (paso 4 de docs/propuesta-kernel.md §8, 2026-11-04).

- Catalogos unidos en Kernel (level_catalog.catalog_world: un nivel con lap >= 2 usa los tipos de
  todos los mundos; Caché, el suyo de siempre).
- Asistentes de serie en Kernel (lap_allies: Calc y la Linterna, allies_known del perfil).
- --without <habilidad>: negativo de un componente (sin la habilidad ni quien la da, no se completa).
- receiver.fails: el receptor que falla no abre su puente.
- --access-cap usa la lap del nivel (Kernel: tope 4).
La salida de Caché idéntica byte a byte se comprueba aparte (todas las salidas --json de
data/levels/*.json antes y despues del cambio; docs/propuesta-kernel.md §8.1)."""
import copy
import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import build_lap_level as blb  # noqa: E402
import level_catalog  # noqa: E402
import validate_level as vl  # noqa: E402


def _load(rel):
    return vl.load_json(os.path.join(ROOT, rel))


def _bridge_room(fails):
    """Sala sintetica de Kernel: un foso de 8 tiles que solo cruza el puente de su receptor."""
    grid = ["################",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#.P..........G.#",
            "#####........###",
            "################"]
    grid[11] = "#####........###"
    params = {"target": "puente_k"}
    if fails:
        params["fails"] = True
    return {"id": "9-1k", "name": "Puente (prueba)", "world": 1, "tile_size": 64, "debug_color": "cyan",
            "lap": 2, "base_level": "9-1",
            "abilities_available": {"pulse": True, "laser": True, "debug": True, "dash": True},
            "sections": [{"name": "Puente", "x_from": 0, "x_to": 15, "patterns": []}],
            "grid": grid, "checkpoints": [], "secrets": [], "enemies": [], "unlocks": [],
            "objects": [{"type": "receiver", "x": 4, "y": 9, "params": params},
                        {"type": "bridge_inactive", "x": 5, "y": 10,
                         "params": {"id": "puente_k", "length_tiles": 8, "direction": "right"}}]}


class CatalogTest(unittest.TestCase):
    def test_kernel_levels_use_every_world(self):
        cache = _load("data/levels/1-1.json")
        kernel = blb.generate(cache, {"base": "1-1"})
        self.assertEqual(level_catalog.catalog_world(cache), 1)
        self.assertEqual(level_catalog.catalog_world(kernel), level_catalog.MAX_WORLD)
        types = level_catalog.load_level_catalog(ROOT, kernel)["types"]
        for kind in ("shutter", "server_node", "loading_wall", "small_frame"):
            if any(kind in level_catalog.load_catalog(ROOT, w).get("types", {}) for w in range(2, 7)):
                self.assertIn(kind, types, "%s del catalogo unido" % kind)
        self.assertNotIn("shutter", level_catalog.load_level_catalog(ROOT, cache)["types"], "Caché: solo M1")

    def test_kernel_allies_and_access_cap(self):
        kernel = blb.generate(_load("data/levels/1-1.json"), {"base": "1-1"})
        self.assertEqual(vl.lap_allies(kernel), ["calc", "linterna"])
        self.assertIsNone(vl.lap_allies(_load("data/levels/1-2.json")), "Caché: los dos casos de siempre")
        caps = dict(u.split(":") for u in vl.access_cap_upgrades(kernel))
        self.assertTrue(caps and all(v == "4" for v in caps.values()), caps)


class WithoutTest(unittest.TestCase):
    def test_without_drops_ability_and_givers(self):
        level = _load("data/levels/1-3.json")
        out = vl.without_abilities(level, ["dash"])
        self.assertIs(out["abilities_available"]["dash"], False)
        self.assertNotIn("dnd_switch", [o["type"] for o in out["objects"]], "Sin el interruptor que da el dash")
        self.assertIn("dnd_switch", [o["type"] for o in level["objects"]], "El original no cambia")
        self.assertIs(vl.without_abilities(level, []), level)

    def test_negative_fails_without_the_component_ability(self):
        # Sala del banner obligatorio con el dash (silenciados_test) remezclada para Kernel: con el kit
        # completo se completa; sin el dash, no (el negativo de un componente).
        room = blb.generate(_load("data/levels/silenciados_test.json"), {"base": "silenciados_test"})
        ok = vl.validate(copy.deepcopy(room), check_schema=False)
        self.assertTrue(ok["ok"], ok["errors"])
        bad = vl.validate(copy.deepcopy(room), check_schema=False, without=["dash"])
        self.assertFalse(bad["ok"], "Sin el dash el banner obligatorio cierra el paso")


class FailingReceiverTest(unittest.TestCase):
    def test_failing_receiver_does_not_open_its_bridge(self):
        ok = vl.validate(_bridge_room(False), check_schema=False)
        self.assertTrue(ok["ok"], ok["errors"])
        bad = vl.validate(_bridge_room(True), check_schema=False)
        self.assertFalse(bad["ok"])
        self.assertTrue(any("puente_k" in e["message"] for e in bad["errors"]), bad["errors"])


if __name__ == "__main__":
    unittest.main()
