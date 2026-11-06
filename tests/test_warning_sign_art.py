"""Arte del Aviso (warning_sign; tools/gen_warning_sign.py y tools/validate_warning_sign.py).

- El arte en disco es valido y esta al dia (el validador sale con 0).
- Cuadros por animacion, lienzo de 96x96, tarjeta centrada en el lienzo y ojo dentro del triangulo.
- lock alterna el cuerpo alerta / banner_blanco; stunned no usa el ambar del cuerpo ni rojo.
- El validador detecta un cuadro que toca el borde y un color fuera de la paleta.

Uso: python3 -I tests/test_warning_sign_art.py   (en este Mac: /usr/bin/python3 tests/test_warning_sign_art.py)
"""
import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gen_warning_sign as gen  # noqa: E402
import validate_warning_sign as vws  # noqa: E402
from PIL import Image  # noqa: E402


def rgb(name):
    return gen.P[name][:3]


def colors(img):
    return {c[:3] for c in img.getdata() if c[3] == 255}


class WarningSignArtTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sheets = gen.outputs()

    def test_validator_exits_zero(self):
        result = subprocess.run([sys.executable, os.path.join(ROOT, "tools/validate_warning_sign.py")],
                                capture_output=True, text=True, cwd=ROOT)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_frame_counts_and_size(self):
        self.assertEqual({a: len(f) for a, f in self.sheets.items()},
                         {"idle": 6, "aim": 4, "lock": 4, "fire": 2, "stunned": 4, "defeat": 5})
        for frames in self.sheets.values():
            for im in frames:
                self.assertEqual(im.size, (96, 96))

    def test_card_centered_and_eye_inside_triangle(self):
        box = self.sheets["lock"][0].getbbox()
        # tarjeta de 72 px de ancho centrada en x; arriba a 16 px (64 px de alto hasta y = 80) + cola
        self.assertEqual((box[0], box[2]), (12, 84))
        self.assertEqual(box[1], 16)
        ex, ey = 48 + gen.EYE_OFFSET[0], 48 + gen.EYE_OFFSET[1]
        im = self.sheets["idle"][0]
        self.assertNotEqual(im.getpixel((ex, ey))[:3], rgb("ambar"))
        self.assertTrue(gen.in_tri(int(gen.EYE[0]), int(gen.EYE[1])))

    def test_lock_blinks_and_stunned_is_grey(self):
        lock = self.sheets["lock"]
        self.assertIn(rgb("alerta"), colors(lock[0]))
        self.assertNotIn(rgb("ambar_sombra"), colors(lock[1]))
        self.assertIn(rgb("banner_blanco"), colors(lock[1]))
        for im in self.sheets["stunned"]:
            cs = colors(im)
            self.assertIn(rgb("banner_gris"), cs)
            self.assertNotIn(rgb("alerta"), cs)
            self.assertNotIn(rgb("ambar_sombra"), cs)

    def test_validator_rejects_edge_and_bad_color(self):
        im = self.sheets["idle"][0].copy()
        im.putpixel((0, 40), gen.P["ambar"])
        errors = []
        vws.check_image("x", im, errors)
        self.assertTrue(any("borde" in e for e in errors), errors)
        im = self.sheets["idle"][0].copy()
        im.putpixel((48, 48), gen.P["debug_cian"])
        errors = []
        vws.check_image("x", im, errors)
        self.assertTrue(any("paleta" in e for e in errors), errors)


if __name__ == "__main__":
    unittest.main()
