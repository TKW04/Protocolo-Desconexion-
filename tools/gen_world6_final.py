#!/usr/bin/env python3
"""Arte PROVISIONAL por script del jefe final «Isak Optimizado» (pasos 19-21 de docs/propuesta-mundo-6.md §11;
aspecto de §7.1 y §9.1). Sin AutoSprite: Isak Optimizado REUTILIZA las hojas de Isak (en el juego, tintadas por
codigo: IsakOptimized y HubFinalReveal); aqui solo sale lo que necesita un PNG:

  assets/sprites/bosses/isak_optimized/isak_optimized_icon.png  icono del cuadro de texto (interlocutor
      isak_optimized de data/eco_text_box.json): el icono de Isak (assets/sprites/ui/eco_isak_icon.png) con la
      saturacion +15 % y un contorno de 1 px en plata (paleta B del Mundo 6) en lugar del suyo.

Uso (desde la raiz del repo): python3 -I tools/gen_world6_final.py [--check]
--check: sale con 1 si algun PNG no esta al dia.
"""
import colorsys
import os
import site
import sys

sys.path.append(site.getusersitepackages())
from PIL import Image  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_ICON = "assets/sprites/ui/eco_isak_icon.png"
OUT_ICON = "assets/sprites/bosses/isak_optimized/isak_optimized_icon.png"
PLATA = (0x8e, 0x98, 0xab, 255)
SATURATION = 1.15


def optimized_icon():
    src = Image.open(os.path.join(REPO, SOURCE_ICON)).convert("RGBA")
    w, h = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = src.load()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            rr, gg, bb = colorsys.hsv_to_rgb(hh, min(1.0, ss * SATURATION), vv)
            dst[x, y] = (round(rr * 255), round(gg * 255), round(bb * 255), a)
    # Contorno: los pixeles opacos con un vecino transparente (o en el borde) pasan a plata.
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                continue
            edge = x in (0, w - 1) or y in (0, h - 1)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                    edge = True
            if edge:
                dst[x, y] = PLATA
    return out


def outputs():
    return {OUT_ICON: optimized_icon()}


def main(argv):
    check = "--check" in argv
    bad = []
    for rel, image in outputs().items():
        path = os.path.join(REPO, rel)
        if check:
            if not os.path.isfile(path) or list(Image.open(path).convert("RGBA").getdata()) != list(image.getdata()):
                bad.append(rel)
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        image.save(path)
        print("escrito %s" % rel)
    if bad:
        print("gen_world6_final: no estan al dia: %s" % ", ".join(bad))
        return 1
    if check:
        print("gen_world6_final: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
