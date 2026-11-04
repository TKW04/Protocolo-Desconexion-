"""Arte final del Nodo Maestro (tools/import_boss_master_node.py; Mundo 6,
2026-11-04; docs/plan-arte-mundo-6.md).

- `--check` sale con 0 con los PNG en disco y con 1 si uno no esta al dia.
- Cuadros por animacion = MasterNode.ART_ANIMS; offset = el del importador.
- Lienzo con esquinas transparentes, solo mundo6_provisional.gpl sin rojos,
  ambares ni el Lavanda del Debug.
- Contraste: el borde (plata) llega a 3:1 con el fondo jugable de la arena.

Uso: /usr/bin/python3 tests/test_import_boss_master_node.py
"""
import contextlib
import io
import os
import re
import shutil
import site
import sys
import tempfile
import unittest

sys.path.append(site.getusersitepackages())
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import import_boss_master_node as imn  # noqa: E402
import reduce_palette  # noqa: E402
from PIL import Image  # noqa: E402

GD = os.path.join(ROOT, "scripts", "bosses", "master_node.gd")


def _gd_text():
    with open(GD, encoding="utf-8") as fh:
        return fh.read()


def _luminance(rgb):
    def ch(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _ratio(a, b):
    la, lb = sorted((_luminance(a), _luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


class ImportBossMasterNodeTest(unittest.TestCase):
    def test_check_passes_on_disk(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(imn.main(["--check"]), 0, out.getvalue())
        self.assertIn("OK", out.getvalue())

    def test_check_fails_when_a_frame_is_stale(self):
        name = "master_node_idle_00.png"
        with tempfile.TemporaryDirectory() as tmp:
            for f in os.listdir(imn.OUT):
                if f.endswith(".png"):
                    shutil.copy(os.path.join(imn.OUT, f), tmp)
            im = Image.open(os.path.join(tmp, name)).convert("RGBA")
            im.putpixel((im.width // 2, im.height // 2), (255, 74, 42, 255))
            im.save(os.path.join(tmp, name))
            old = imn.OUT
            imn.OUT = tmp
            try:
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(imn.main(["--check"]), 1)
            finally:
                imn.OUT = old

    def test_frames_and_offset_match_the_boss(self):
        text = _gd_text()
        block = re.search(r"const ART_ANIMS: Dictionary = \{(.*?)\n\}", text, re.S).group(1)
        anims = {k: int(n) for k, n in re.findall(r'"(\w+)": \[(\d+),', block)}
        self.assertEqual(set(anims), set(imn.ANIMS))
        for anim, count in anims.items():
            files = [f for f in os.listdir(imn.OUT) if re.fullmatch(r"master_node_%s_\d\d\.png" % anim, f)]
            self.assertEqual(len(files), count, anim)
        m = re.search(r"const ART_BODY_OFFSET: Vector2 = Vector2\(([-\d.]+), ([-\d.]+)\)", text)
        self.assertEqual((float(m.group(1)), float(m.group(2))), tuple(float(v) for v in imn.BODY_OFFSET_PX))

    def test_canvas_and_edge_contrast(self):
        rgb = dict(reduce_palette.load_gpl(imn.GPL))
        im = Image.open(os.path.join(imn.OUT, "master_node_idle_00.png")).convert("RGBA")
        self.assertEqual(im.size, imn.CANVAS)
        w, h = im.size
        for c in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
            self.assertEqual(im.getpixel(c)[3], 0)
        self.assertGreaterEqual(_ratio(rgb[imn.EDGE], rgb["cielo_fondo"]), 3.0)
        self.assertGreaterEqual(_ratio(rgb[imn.EDGE], rgb["gris_jugable"]), 3.0)


if __name__ == "__main__":
    unittest.main()
