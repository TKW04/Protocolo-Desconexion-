#!/usr/bin/env python3
"""Iconos provisionales (solo para las fichas del album de Notas) de los enemigos nuevos del M2 en Kernel
(2026-11-12): Grabadora REC (rec_recorder), Subida (upload_cloud) y Refresco (refresh_spinner). En el juego los
tres se dibujan por codigo (su _draw); aqui se repite el mismo dibujo a 64 x 64 con los colores de
assets/palettes/mundo2.gpl para que tools/gen_album_cards.py tenga un PNG de origen. Sin AutoSprite.

Salidas (assets/sprites/enemies/world2/): rec_recorder_icon_00.png, upload_cloud_icon_00.png,
refresh_spinner_icon_00.png.
Uso (desde la raiz del repo): python3 -I tools/gen_m2_kernel_enemy_icons.py [--check]
"""
import math
import os
import site
import sys

sys.path.append(site.getusersitepackages())
from PIL import Image, ImageDraw  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = "assets/sprites/enemies/world2"
SIZE = 64
P = {
    "noche": (13, 11, 36, 255), "base": (34, 30, 70, 255), "luz": (63, 58, 122, 255), "borde": (169, 166, 242, 255),
    "blanco": (242, 242, 250, 255), "gris": (174, 176, 210, 255), "alerta": (255, 74, 42, 255),
    "alerta_sombra": (163, 34, 28, 255), "magenta": (255, 92, 250, 255), "magenta_sombra": (122, 34, 144, 255),
    "ambar": (255, 160, 0, 255),
}


def rec_recorder():
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((4, 12, 59, 51), radius=6, fill=P["base"], outline=P["noche"], width=2)
    d.ellipse((14, 18, 42, 46), fill=P["noche"], outline=P["borde"], width=2)
    d.ellipse((22, 26, 34, 38), fill=P["luz"])
    d.ellipse((24, 28, 28, 32), fill=P["blanco"])
    d.ellipse((46, 18, 54, 26), fill=P["alerta"], outline=P["alerta_sombra"])
    for x in (44, 48, 52):
        d.rectangle((x, 32, x + 2, 44), fill=P["gris"])
    return im


def upload_cloud():
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for box in ((6, 22, 34, 46), (20, 12, 50, 42), (34, 24, 60, 46)):
        d.ellipse(box, fill=P["blanco"], outline=P["noche"], width=2)
    d.rectangle((8, 32, 58, 44), fill=P["blanco"])
    d.line((8, 45, 58, 45), fill=P["noche"], width=2)
    d.polygon([(33, 18), (24, 30), (30, 30), (30, 40), (36, 40), (36, 30), (42, 30)], fill=P["borde"],
              outline=P["luz"])
    d.rectangle((10, 52, 54, 58), fill=P["base"], outline=P["noche"])
    d.rectangle((12, 54, 36, 56), fill=P["alerta"])
    return im


def refresh_spinner():
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((6, 6, 58, 58), fill=P["base"], outline=P["noche"], width=2)
    d.arc((14, 14, 50, 50), start=300, end=210, fill=P["magenta_sombra"], width=8)
    d.arc((13, 13, 49, 49), start=300, end=210, fill=P["magenta"], width=6)
    ang = math.radians(210)
    tip = (32 + 18 * math.cos(ang), 32 + 18 * math.sin(ang))
    d.polygon([(tip[0] - 6, tip[1] - 7), (tip[0] + 6, tip[1] - 1), (tip[0] - 4, tip[1] + 6)], fill=P["magenta"])
    d.rectangle((24, 28, 40, 36), fill=P["noche"])
    d.polygon([(26, 32), (36, 32), (36, 29), (40, 32), (36, 35), (36, 32)], fill=P["blanco"])
    return im


ICONS = {"rec_recorder": rec_recorder, "upload_cloud": upload_cloud, "refresh_spinner": refresh_spinner}


def main(argv):
    out_dir = os.path.join(REPO, OUT)
    os.makedirs(out_dir, exist_ok=True)
    bad = []
    for name, fn in ICONS.items():
        path = os.path.join(out_dir, "%s_icon_00.png" % name)
        im = fn()
        if "--check" in argv:
            if not os.path.exists(path) or Image.open(path).convert("RGBA").tobytes() != im.tobytes():
                bad.append(path)
        else:
            im.save(path, optimize=True)
    if bad:
        print("desfasados: " + ", ".join(bad))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
