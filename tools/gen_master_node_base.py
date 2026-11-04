#!/usr/bin/env python3
"""Base del Nodo Maestro para AutoSprite (Mundo 6; docs/plan-arte-mundo-6.md §2).

El base de pixelArt salio como un chibi humano (2026-11-04); por decision del
orquestador (opcion b) se dibuja aqui por script, con la paleta B del Mundo 6
(mundo6_provisional.gpl) y la forma del provisional de MasterNodeFx, y se sube
gratis con upload_character. Las poses y las hojas salen de esta imagen.

Rack de 48 x 96 pixeles de arte (rejilla 4 = la caja de 3 x 6 tiles, 192 x 384):
contorno nube_noche, cuerpo gris_torre, filo plata / plata_clara arriba y a los
lados, franja de LED arriba (gris_jugable con una luz azul_cable), bahias de
discos gris_jugable con su LED azul, y una escotilla redonda cerrada a la altura
del nucleo (core_dy_px 58 sobre el suelo). Sin rojo, ambar ni Lavanda.

Salida: hojas/master_node/base_upload.png (1024 x 1024, fondo blanco, el rack
ampliado x10 sin filtro y centrado) y hojas/master_node/base_art.png (48 x 96).
Uso: /usr/bin/python3 tools/gen_master_node_base.py
"""

import os
import site
import sys

sys.path.append(site.getusersitepackages())
from PIL import Image, ImageDraw  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "hojas", "master_node")
W, H = 48, 96
UP = 10

C = {
    "nube_noche": (11, 14, 21),
    "cielo_medio": (30, 36, 48),
    "gris_jugable": (42, 49, 64),
    "gris_torre": (74, 83, 102),
    "plata": (142, 152, 171),
    "plata_clara": (196, 203, 216),
    "azul_cable": (111, 159, 216),
    "azul_sombra": (59, 90, 133),
    "azul_palido": (169, 198, 236),
    "texto_tenue": (125, 134, 152),
}


def draw():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Cuerpo con contorno de 2 px.
    d.rectangle((0, 0, W - 1, H - 1), fill=C["nube_noche"])
    d.rectangle((2, 2, W - 3, H - 3), fill=C["gris_torre"])
    # Filo de plata: arriba y a los lados (luz por la izquierda).
    d.rectangle((2, 2, W - 3, 3), fill=C["plata_clara"])
    d.rectangle((2, 4, 3, H - 3), fill=C["plata"])
    d.rectangle((W - 4, 4, W - 3, H - 3), fill=C["gris_jugable"])
    # Zocalo.
    d.rectangle((2, H - 6, W - 3, H - 3), fill=C["gris_jugable"])
    d.rectangle((6, H - 5, W - 7, H - 4), fill=C["cielo_medio"])
    # Franja de LED (arriba).
    d.rectangle((5, 6, W - 6, 10), fill=C["nube_noche"])
    d.rectangle((6, 7, W - 7, 9), fill=C["gris_jugable"])
    d.rectangle((21, 7, 26, 9), fill=C["azul_cable"])
    d.point((22, 7), fill=C["azul_palido"])
    # Bahias de discos: 6 filas entre la franja y la escotilla.
    y = 14
    for _ in range(6):
        d.rectangle((5, y, W - 6, y + 6), fill=C["nube_noche"])
        d.rectangle((6, y + 1, W - 7, y + 5), fill=C["gris_jugable"])
        d.line((7, y + 2, W - 14, y + 2), fill=C["cielo_medio"])
        d.line((7, y + 4, W - 14, y + 4), fill=C["cielo_medio"])
        d.rectangle((W - 11, y + 2, W - 10, y + 3), fill=C["azul_cable"])
        d.point((W - 9, y + 4), fill=C["azul_sombra"])
        y += 9
    # Escotilla redonda cerrada (el nucleo): centro a 58 / 4 = ~15 px del suelo.
    cx, cy, r = W // 2, H - 16, 8
    d.ellipse((cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1), fill=C["nube_noche"])
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=C["plata"])
    d.ellipse((cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2), fill=C["gris_jugable"])
    d.line((cx - r + 3, cy, cx + r - 3, cy), fill=C["nube_noche"])
    d.line((cx, cy - r + 3, cx, cy + r - 3), fill=C["nube_noche"])
    d.point((cx - 3, cy - 4), fill=C["plata_clara"])
    # Rejilla de ventilacion a los lados de la escotilla.
    for yy in range(cy - 6, cy + 7, 3):
        d.line((6, yy, 12, yy), fill=C["gris_jugable"])
        d.line((W - 13, yy, W - 7, yy), fill=C["gris_jugable"])
    return im


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    art = draw()
    art.save(os.path.join(OUT_DIR, "base_art.png"))
    big = art.resize((W * UP, H * UP), Image.NEAREST)
    canvas = Image.new("RGBA", (1024, 1024), (255, 255, 255, 255))
    canvas.alpha_composite(big, ((1024 - big.width) // 2, (1024 - big.height) // 2))
    canvas.convert("RGB").save(os.path.join(OUT_DIR, "base_upload.png"))
    print("hojas/master_node/base_upload.png (1024 x 1024) y base_art.png (48 x 96)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
