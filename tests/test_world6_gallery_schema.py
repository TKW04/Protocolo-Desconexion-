"""Zonas remix, galeria y terminal del Protocolo en el esquema de niveles (2026-11-03, paso 4 de
docs/propuesta-mundo-6.md §11, §3.4-§3.6): la sala data/levels/galeria_test.json pasa el esquema y
su escena esta al dia; variantes rotas que el esquema rechaza: zona remix de un mundo fuera de 1-5,
fuera del grid, con (x, y) que no es su esquina, solapada con otra o en un nivel de otro mundo; foto
de la galeria con un recuerdo que no es de jefe de los Mundos 1-5 o sobre terreno; skin de terminal
desconocida.
Uso: python3 -I tests/test_world6_gallery_schema.py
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

GALERIA_TEST = os.path.join(ROOT, "data", "levels", "galeria_test.json")


def load(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


class GallerySchemaTest(unittest.TestCase):
    def setUp(self):
        self.level = load(GALERIA_TEST)

    def errors(self, level):
        return vls.validate_level(level, ROOT)

    def obj(self, level, oid):
        return next(o for o in level["objects"] if o.get("params", {}).get("id") == oid)

    def assert_error(self, level, text):
        errors = self.errors(level)
        self.assertTrue(any(text in e for e in errors), "esperaba '%s' en %s" % (text, errors))

    def test_room_passes_and_scene_is_up_to_date(self):
        self.assertEqual(self.errors(self.level), [])
        self.assertEqual(build_level.main(["build_level", "--check", GALERIA_TEST]), 0)

    def test_remix_zone_world_in_range(self):
        level = copy.deepcopy(self.level)
        self.obj(level, "remix_m1")["params"]["world"] = 6
        self.assert_error(level, "fuera de")

    def test_remix_zone_inside_the_grid_and_at_its_corner(self):
        level = copy.deepcopy(self.level)
        self.obj(level, "remix_m1")["params"]["zone"] = [5, 2, 60, 8]
        self.assert_error(level, "se sale del grid")
        level = copy.deepcopy(self.level)
        self.obj(level, "remix_m1")["x"] = 6
        self.assert_error(level, "esquina de arriba a la izquierda")

    def test_remix_zones_do_not_overlap(self):
        level = copy.deepcopy(self.level)
        self.obj(level, "remix_m5")["params"]["zone"] = [12, 2, 8, 8]
        self.obj(level, "remix_m5")["x"] = 12
        self.assert_error(level, "se solapa")

    def test_remix_zone_only_in_world_6(self):
        level = copy.deepcopy(self.level)
        level["world"] = 5
        # El catalogo del Mundo 5 no tiene los tipos del Mundo 6 (tools/level_catalog.py).
        self.assert_error(level, "tipo 'remix_zone' no esta en data/world5_objects.json")

    def test_gallery_photo_memory_and_cells(self):
        level = copy.deepcopy(self.level)
        self.obj(level, "foto_1")["params"]["memory"] = "msg_1_1"
        self.assert_error(level, "no admitido")
        level = copy.deepcopy(self.level)
        self.obj(level, "foto_1")["y"] = 11
        row = list(level["grid"][11])
        row[25] = "#"
        level["grid"][11] = "".join(row)
        self.assert_error(level, "celda solida bajo la foto")

    def test_terminal_skin_protocol_is_known(self):
        level = copy.deepcopy(self.level)
        self.obj(level, "terminal_protocolo")["params"]["skin"] = "protocolo"
        self.assert_error(level, "no admitido")


if __name__ == "__main__":
    unittest.main()
