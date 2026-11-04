#!/usr/bin/env python3
"""Arte por script de los objetos y las copias optimizadas del Mundo 6 «La Nube» (paso 7 de
docs/propuesta-mundo-6.md §11; aspecto de §3 y §9.1).

En el juego estas piezas se dibujan por codigo (cada script lee sus colores por nombre de la paleta del mundo); este
script dibuja lo mismo con la paleta B (tools/palette_mundo6_provisional.py) en PNG, que usan las fichas del album
(tools/gen_album_cards.py) y sirven de referencia del aspecto. 1 px = 1 px de pantalla. Nada rojo ni naranja; las
copias, en la rampa plateada del mundo con el filo de 2 px del Debug de su mundo (optimized.edge_colors de
data/world6_objects.json).

Objetos (assets/sprites/props/world6/):
  airplane_switch_00.png   interruptor Modo Avion (48 x 120): pedestal con su pantalla y el icono del avion del hub
  server_node_00.png       nodo de servidor (64 x 192): torre con rejillas y dos LED de vida
  session_node_00.png      nodo de sesion (64 x 192): torre con el reloj de arena
  gallery_photo_00.png     foto de la galeria (192 x 32): marco con la ilustracion Cache del recuerdo del Mundo 1
Copias (assets/sprites/enemies/world6/):
  copy_<tipo>_00.png       el primer cuadro del enemigo de su mundo en plata con el filo de su Debug
Jefes (assets/sprites/enemies/world6/; paso 25: solo fichas del album, el juego los dibuja por codigo):
  master_node_placeholder_00.png        rack del Nodo Maestro (96 x 192) con su LED y el nucleo
  master_node_mirror_placeholder_00.png los dos racks del Espejo (la copia, mas palida y sin LED)
  master_node_sector_placeholder_00.png un sector de la fase 3 «Desfragmentar» (64 x 48) con su columna de luz
  final_connector_placeholder_00.png    conector de un cable del jefe final (32 x 32)
  isak_optimized_placeholder_00.png     Isak Optimizado: el idle de Isak con el halo plateado fino de 1 px

Uso (desde la raiz del repo): python3 -I tools/gen_world6_objects.py [--check]
--check: sale con 1 si algun PNG no esta al dia o si el contraste de lo jugable con el fondo es < 3:1.
"""
import json
import os
import site
import sys

sys.path.append(site.getusersitepackages())
from PIL import Image  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROPS = "assets/sprites/props/world6"
ENEMIES = "assets/sprites/enemies/world6"
# Primer cuadro de cada enemigo (los mismos origenes que tools/gen_album_cards.py).
COPY_SOURCES = {
    "alert_bubble": "assets/sprites/enemies/bubble_idle_00.png",
    "autoplay_video": "assets/sprites/props/world2/autoplay_video_00.png",
    "influencer_bot": "assets/sprites/enemies/world3/influencer_bot_placeholder_00.png",
    "ghost": "assets/sprites/enemies/world4/ghost_00.png",
    "offer_sign": "assets/sprites/enemies/world5/offer_sign_00.png",
}
SILVER_RAMP = ("nube_noche", "gris_torre", "plata", "plata_clara", "texto_claro")
MIN_CONTRAST = 3.0


def palette():
    out = {}
    with open(os.path.join(REPO, "assets", "palettes", "mundo6_provisional.gpl"), encoding="utf-8") as fh:
        for line in fh:
            parts = line.split()
            if len(parts) >= 4 and all(p.isdigit() for p in parts[:3]):
                out[parts[3]] = tuple(int(p) for p in parts[:3]) + (255,)
    return out


P = palette()


def hexc(text):
    text = text.lstrip("#")
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def rect(img, x0, y0, x1, y1, color):
    px = img.load()
    for y in range(max(y0, 0), min(y1, img.height)):
        for x in range(max(x0, 0), min(x1, img.width)):
            px[x, y] = color


def frame(img, x0, y0, x1, y1, color, w=2):
    rect(img, x0, y0, x1, y0 + w, color)
    rect(img, x0, y1 - w, x1, y1, color)
    rect(img, x0, y0, x0 + w, y1, color)
    rect(img, x1 - w, y0, x1, y1, color)


def paste_opaque(img, src, x, y, color=None):
    sp = src.load()
    dp = img.load()
    for j in range(src.height):
        for i in range(src.width):
            if sp[i, j][3] >= 128 and 0 <= x + i < img.width and 0 <= y + j < img.height:
                dp[x + i, y + j] = color or sp[i, j][:3] + (255,)


def airplane_switch():
    img = Image.new("RGBA", (48, 120), (0, 0, 0, 0))
    rect(img, 0, 0, 48, 120, P["gris_torre"])
    frame(img, 0, 0, 48, 120, P["plata"])
    rect(img, 6, 10, 42, 46, P["cielo_fondo"])
    frame(img, 6, 10, 42, 46, P["nube_noche"], 1)
    icon = Image.open(os.path.join(REPO, "assets/sprites/hub/icons/icon_airplane_mode_00.png")).convert("RGBA")
    icon = icon.resize((icon.width * 2, icon.height * 2), Image.NEAREST)
    paste_opaque(img, icon, 24 - icon.width // 2, 28 - icon.height // 2, P["texto_claro"])
    rect(img, 8, 104, 40, 108, P["azul_cable"])
    rect(img, 4, 114, 44, 120, P["nube_noche"])
    return img


def tower(w=64, h=192):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rect(img, 0, 0, w, h, P["gris_torre"])
    frame(img, 0, 0, w, h, P["plata"])
    return img


def server_node():
    img = tower()
    for y in range(24, 168, 16):
        rect(img, 10, y, 54, y + 4, P["cielo_medio"])
    for i, cx in enumerate((22, 42)):
        rect(img, cx - 5, 176, cx + 5, 186, P["azul_cable"])
    return img


def session_node():
    img = Image.new("RGBA", (64, 192), (0, 0, 0, 0))
    rect(img, 0, 0, 64, 192, P["gris_jugable"])
    frame(img, 0, 0, 64, 192, P["plata"])
    glass, sand = P["texto_claro"], P["azul_cable"]
    # Reloj de arena: dos triangulos con el cuello en el centro.
    for j in range(40):
        half = 20 - j // 2
        rect(img, 32 - half - 2, 56 + j, 32 - half, 57 + j, glass)
        rect(img, 32 + half, 56 + j, 32 + half + 2, 57 + j, glass)
        rect(img, 32 - half - 2, 135 - j, 32 - half, 136 - j, glass)
        rect(img, 32 + half, 135 - j, 32 + half + 2, 136 - j, glass)
        if j >= 20:
            rect(img, 32 - half, 56 + j, 32 + half, 57 + j, sand)
        if j < 14:
            rect(img, 32 - half, 135 - j, 32 + half, 136 - j, sand)
    rect(img, 10, 52, 54, 56, glass)
    rect(img, 10, 136, 54, 140, glass)
    return img


def gallery_photo():
    img = Image.new("RGBA", (192, 32), (0, 0, 0, 0))
    rect(img, 0, 0, 192, 32, P["cielo_medio"])
    art = Image.open(os.path.join(REPO, "assets/sprites/ui/memories/memory_art_w1_cache.png")).convert("RGBA")
    scale = max(1, art.width // 186)
    art = art.crop((0, art.height // 2 - 13 * scale, 186 * scale, art.height // 2 + 13 * scale))
    art = art.resize((186, 26), Image.NEAREST)
    paste_opaque(img, art, 3, 3)
    with open(os.path.join(REPO, "data", "hud.json"), encoding="utf-8") as fh:
        edge = hexc(json.load(fh)["debug_colors"]["1"])
    frame(img, 0, 0, 192, 32, edge, 3)
    return img


def master_rack(w=96, h=192, real=True):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rect(img, 0, 0, w, h, P["gris_torre"] if real else P["cielo_medio"])
    frame(img, 0, 0, w, h, P["plata"] if real else P["gris_torre"], 4)
    for y in range(24, h - 16, 32):
        rect(img, 12, y, w - 12, y + 20, P["gris_jugable"])
    if real:
        rect(img, w // 2 - 8, 8, w // 2 + 8, 16, P["azul_cable"])
        rect(img, w // 2 - 10, h - 46, w // 2 + 10, h - 26, P["azul_palido"])
        frame(img, w // 2 - 10, h - 46, w // 2 + 10, h - 26, P["nube_noche"], 2)
    return img


def master_node():
    return master_rack()


def master_node_mirror():
    img = Image.new("RGBA", (152, 144), (0, 0, 0, 0))
    paste_opaque(img, master_rack(64, 144, True), 0, 0)
    paste_opaque(img, master_rack(64, 144, False), 88, 0)
    return img


def master_node_sector():
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    rect(img, 22, 0, 42, 20, P["plata_clara"])
    rect(img, 0, 20, 64, 64, P["azul_palido"])
    frame(img, 0, 20, 64, 64, P["nube_noche"], 2)
    for x in range(8, 56, 12):
        rect(img, x, 30, x + 6, 54, P["azul_cable"])
    return img


def final_connector():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    rect(img, 4, 8, 28, 28, P["plata_clara"])
    frame(img, 4, 8, 28, 28, P["nube_noche"], 2)
    rect(img, 10, 0, 14, 8, P["azul_palido"])
    rect(img, 18, 0, 22, 8, P["azul_palido"])
    rect(img, 12, 14, 20, 22, P["azul_sombra"])
    return img


def isak_optimized():
    src = Image.open(os.path.join(REPO, "assets/sprites/isak/isak_idle_00.png")).convert("RGBA")
    src = src.crop(src.getbbox())
    pad = 1
    img = Image.new("RGBA", (src.width + pad * 2, src.height + pad * 2), (0, 0, 0, 0))
    paste_opaque(img, src, pad, pad)
    dp = img.load()
    body = {(x, y) for y in range(img.height) for x in range(img.width) if dp[x, y][3] == 255}
    for x, y in body:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in body and 0 <= q[0] < img.width and 0 <= q[1] < img.height:
                dp[q] = P["plata_clara"]
    return img


def luminance(c):
    def ch(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(c[0]) + 0.7152 * ch(c[1]) + 0.0722 * ch(c[2])


def contrast(a, b):
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def copy_sprite(kind):
    with open(os.path.join(REPO, "data", "world6_objects.json"), encoding="utf-8") as fh:
        opt = json.load(fh)["optimized"]
    world = str(opt["types"][kind]["world"])
    edge = hexc(opt["edge_colors"][world])
    src = Image.open(os.path.join(REPO, COPY_SOURCES[kind])).convert("RGBA")
    src = src.crop(src.getbbox())
    pad = 2
    img = Image.new("RGBA", (src.width + pad * 2, src.height + pad * 2), (0, 0, 0, 0))
    sp, dp = src.load(), img.load()
    ramp = [P[n] for n in SILVER_RAMP]
    for y in range(src.height):
        for x in range(src.width):
            c = sp[x, y]
            if c[3] < 128:
                continue
            lum = luminance(c) ** 0.5
            dp[x + pad, y + pad] = ramp[min(int(lum * len(ramp)), len(ramp) - 1)]
    body = {(x, y) for y in range(img.height) for x in range(img.width) if dp[x, y][3] == 255}
    for x, y in body:
        for dx in range(-pad, pad + 1):
            for dy in range(-pad, pad + 1):
                q = (x + dx, y + dy)
                if q not in body and 0 <= q[0] < img.width and 0 <= q[1] < img.height:
                    dp[q] = edge
    return img


def outputs():
    out = {
        PROPS + "/airplane_switch_00.png": airplane_switch(),
        PROPS + "/server_node_00.png": server_node(),
        PROPS + "/session_node_00.png": session_node(),
        PROPS + "/gallery_photo_00.png": gallery_photo(),
    }
    for kind in COPY_SOURCES:
        out[ENEMIES + "/copy_%s_00.png" % kind] = copy_sprite(kind)
    out[ENEMIES + "/master_node_placeholder_00.png"] = master_node()
    out[ENEMIES + "/master_node_mirror_placeholder_00.png"] = master_node_mirror()
    out[ENEMIES + "/master_node_sector_placeholder_00.png"] = master_node_sector()
    out[ENEMIES + "/final_connector_placeholder_00.png"] = final_connector()
    out[ENEMIES + "/isak_optimized_placeholder_00.png"] = isak_optimized()
    return out


def contrast_report():
    """Contraste del contorno de lo jugable (plata) y de las copias (rampa) con los fondos jugables."""
    backs = [P[n] for n in ("cielo_fondo", "cielo_medio", "nube_noche") if n in P]
    rows = []
    for name in ("plata", "plata_clara", "texto_claro"):
        rows.append((name, min(contrast(P[name], b) for b in backs)))
    return rows


def main(argv):
    imgs = outputs()
    errs = []
    for path, im in imgs.items():
        full = os.path.join(REPO, path)
        if "--check" in argv:
            if not os.path.exists(full):
                errs.append("falta %s" % path)
            elif Image.open(full).convert("RGBA").tobytes() != im.tobytes():
                errs.append("%s no esta al dia (regenera)" % path)
        else:
            os.makedirs(os.path.dirname(full), exist_ok=True)
            im.save(full, optimize=True)
    for name, ratio in contrast_report():
        print("contraste %s sobre el fondo mas claro: %.1f:1" % (name, ratio))
        if ratio < MIN_CONTRAST:
            errs.append("%s: contraste %.1f:1 (< %.0f:1)" % (name, ratio, MIN_CONTRAST))
    for e in errs:
        print("ERROR: " + e)
    print("%d PNG%s" % (len(imgs), "" if "--check" in argv else " escritos"))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
