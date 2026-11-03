"""Paleta del Mundo 6 (paso 0 de docs/propuesta-mundo-6.md §11; tools/palette_mundo6_provisional.py).

- La paleta real (variante B «Cielo de servidor») cumple las reglas de §9.1 y el .gpl y la seccion palette de
  data/world6_objects.json estan al dia (--check sale con 0).
- El Debug base es el Lavanda decidido por el usuario (#b7a2ff) y coincide con debug_colors["6"] de data/hud.json.
- Casos negativos sinteticos: Debug rojizo, contorno claro, un blanco en la paleta, fondo claro que apaga a Isak y a
  Eco, filo de copia que no es el de su mundo, naranja en la paleta, Debug igual a otro mundo y reservados cambiados.
- El catalogo del Mundo 6 une los tipos de los Mundos 1-5 y trae su paleta.

Uso: PATH=/usr/bin:$PATH python3 -I tests/test_palette_mundo6.py
"""
import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import level_catalog  # noqa: E402
import palette_mundo6_provisional as pal  # noqa: E402


def _with(**hexes):
    return [(n, hexes.get(n, v), r) for n, v, r in pal.COLORS]


class PaletteMundo6Test(unittest.TestCase):
    def test_real_palette_passes_check(self):
        result = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tools", "palette_mundo6_provisional.py"),
                                 "--check"], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(pal.check_rules(), [])
        self.assertTrue(os.path.exists(os.path.join(ROOT, "assets", "palettes", "mundo6_provisional.gpl")))

    def test_sixteen_colors_plus_decided_lavender(self):
        self.assertEqual(len(pal.COLORS), 16)
        self.assertEqual(pal.DEBUG[:2], ("debug_lavanda", "b7a2ff"))
        names = [n for n, _v, _r in pal.COLORS]
        for name in ("nube_noche", "cielo_fondo", "gris_jugable", "plata", "texto_claro", "texto_tenue", "alerta",
                     "ambar"):
            self.assertIn(name, names)
        # Variante B: el fondo jugable es el gris azulado oscuro de §9.1.
        hexes = {n: v for n, v, _r in pal.COLORS}
        self.assertEqual(hexes["cielo_fondo"], "141822")
        self.assertEqual(hexes["gris_jugable"], "2a3140")

    def _fails(self, rule, **kwargs):
        errors = pal.check_rules(**kwargs)
        self.assertTrue(any(e.startswith(rule) for e in errors), errors)

    def test_lavender_matches_hud(self):
        self.assertEqual(pal._hud_debug(), "b7a2ff")
        errors = pal.check_rules(debug_hex="9fc8ff")  # el Azul hielo ya no cuadra con data/hud.json
        self.assertTrue(any("data/hud.json" in e for e in errors), errors)

    def test_debug_against_damage_red(self):
        self._fails("regla 1", debug_hex="ff5a40")
        self._fails("regla 1", zones={"1": "3dfff5", "4": "ff5a3a"})  # un Debug de zona rojizo
        m = pal.metrics()
        self.assertGreaterEqual(m["de_debug_red"], 30.0)
        self.assertGreaterEqual(m["de_debug_red_tint"], 30.0)

    def test_black_outline_on_debug(self):
        self._fails("regla 2", colors=_with(nube_noche="a090e0"))

    def test_white_is_reserved_to_debug(self):
        self._fails("regla 3", colors=_with(texto_claro="f8fafc"))
        self.assertLessEqual(pal.metrics()["max_l"], pal.MAX_L)

    def test_isak_and_eco_on_playable_background(self):
        self._fails("regla 4", colors=_with(cielo_fondo="c9d0dc"))  # variante A sin contorno: ilegible
        m = pal.metrics()
        self.assertGreaterEqual(m["cr_isak"], 3.0)
        self.assertGreaterEqual(m["cr_eco"], 3.0)

    def test_copy_edges_are_their_world_debug(self):
        self.assertEqual(pal.check_rules(edges={"1": "3dfff5", "5": "ffffff"}), [])
        self._fails("regla 5", edges={"1": "29defa"})
        self._fails("regla 5", edges={"6": "b7a2ff"})

    def test_no_red_or_orange(self):
        self._fails("regla 6", colors=_with(azul_palido="ff7a30"))

    def test_lavender_distinct_from_zone_debugs(self):
        self._fails("regla 7", debug_hex="3dfff5", zones={"1": "3dfff5"})
        self.assertGreaterEqual(pal.metrics()["de_debug_zones"], 30.0)

    def test_reserved_colors(self):
        errors = pal.check_rules(colors=_with(alerta="ff3a2a"))
        self.assertTrue(any("reservado" in e for e in errors), errors)

    def test_world6_catalog_has_types_of_worlds_1_to_5(self):
        catalog = level_catalog.load_catalog(ROOT, 6)
        types = catalog["types"]
        for name in ("charger", "fragile_card", "like_platform", "seen_zone", "shop_item"):
            self.assertIn(name, types)
        self.assertEqual(catalog["palette"]["debug_lavanda"], "#b7a2ff")
        self.assertNotIn("debug_lavanda", level_catalog.load_catalog(ROOT, 5)["palette"])


if __name__ == "__main__":
    unittest.main()
