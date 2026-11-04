#!/usr/bin/env python3
"""Prepara la hoja de AutoSprite de Isak Optimizado de rodillas, pixelandose
(Mundo 6, jefe final; docs/plan-arte-mundo-6.md, 2026-11-04).

1. Reduce la hoja de 512 px por cuadro (hojas/kneel_right/spritesheet_512.png) a
   256 (LANCZOS en RGBA, como las demas hojas de Isak).
2. Quita el magenta que el fondo de la pose dejo en los ultimos cuadros (las
   franjas de glitch se colorearon con el fondo de croma): un pixel con mucho rojo
   y azul y poco verde pasa a transparente.

Despues, tools/import_sheet.py corta los cuadros (comando en docs/guia-sprites-ia.md).

Uso: /usr/bin/python3 tools/prep_kneel_sheet.py
"""

import os
import site
import sys

sys.path.append(site.getusersitepackages())
from PIL import Image  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "hojas", "kneel_right", "spritesheet_512.png")
OUT = os.path.join(ROOT, "hojas", "kneel_right", "spritesheet.png")


def is_magenta(p):
    r, g, b, a = p
    return a > 0 and r >= 150 and b >= 150 and g <= 110 and abs(r - b) <= 90


def main():
    im = Image.open(SRC).convert("RGBA")
    sm = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    px = sm.load()
    removed = 0
    for y in range(sm.height):
        for x in range(sm.width):
            if is_magenta(px[x, y]):
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    sm.save(OUT)
    print(f"{os.path.relpath(OUT, ROOT)}: {sm.size[0]}x{sm.size[1]}, {removed} pixeles magenta quitados")
    return 0


if __name__ == "__main__":
    sys.exit(main())
