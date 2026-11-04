#!/usr/bin/env python3
"""Fondo del Mundo 6 «La Nube» por script (segunda parte del paso 7 de docs/propuesta-mundo-6.md §11 y §9.1).

Paleta B «Cielo de servidor» (decidida por el usuario el 2026-11-03): cielo gris azulado oscuro detras de todo lo
jugable y la plata solo en filos finos de las torres, lejos de Isak y de Eco. Tres capas horizontales de 1280 x 720
que se repiten sin costura (como las del Mundo 5) y una capa de torre (como la fachada del 1-2) para el 6-1:
  mundo6_bg_cielo.png    opaca: cielo cielo_fondo con torres de servidores lejanas en cielo_medio cada 128 px
                         (periodo de 128 px) y sus LED apagados en azul_sombra
  mundo6_bg_torres.png   en paralaje: racks mas cerca en cielo_medio con un filo de plata de 1 px y filas de LED
                         azul_cable (pocos: el «orden» de La Nube, no el brillo)
  mundo6_bg_cables.png   cables colgados del techo en azul_sombra con pulsos azul_cable (tramados)
  mundo6_bg_racks.png    solo en modo torre (6-1): 1792 x 768, dos periodos identicos de 384 px que se repiten en
                         vertical sin costura y se mueven con el nivel; columnas de racks con huecos transparentes
                         por los que se ve el cielo fijo
Nunca usa gris_jugable (el color de lo que se pisa) ni rojos, ambar o el Lavanda del Debug. Escribe
assets/sprites/backgrounds/, data/world6_background.json (formato de data/world1_background.json, que lee
scripts/levels/world1_background.gd, con bloque tower y tower_dim) y scenes/levels/world6_background.tscn
(World6Background, que hereda de World1Background; tools/level_catalog.py lo usa para los niveles con "world": 6).
El contraste de Isak y Eco con el fondo lo mide tools/validate_world6_tiles.py.

Uso: python3 -I tools/gen_world6_background.py [--check]
"""
import json
import os
import site
import sys

sys.path.append(site.getusersitepackages())
TOOLS = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
from PIL import Image, ImageDraw  # noqa: E402
import gen_world6_objects as obj  # noqa: E402

W, H = 1280, 720
FW, FH, FPERIOD = 1792, 768, 384
BG_DIR = os.path.join("assets", "sprites", "backgrounds")
LAYERS = (("Cielo", "mundo6_bg_cielo.png", 0.1), ("Torres", "mundo6_bg_torres.png", 0.25),
          ("Cables", "mundo6_bg_cables.png", 0.45))
FACADE = ("Racks", "mundo6_bg_racks.png")
## En la torre los racks del paralaje se apagan mas (la capa Racks es la que se mueve con el nivel).
TOWER_DIM = {"Torres": {"dim": 0.6}}
DATA_REL = os.path.join("data", "world6_background.json")
SCENE_REL = os.path.join("scenes", "levels", "world6_background.tscn")
## Colores que puede usar el fondo (lo comprueba el validador).
ALLOWED = ("nube_noche", "cielo_fondo", "cielo_medio", "gris_torre", "plata", "azul_sombra", "azul_cable")


def C(name):
    return obj.P[name]


def canvas(w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def cielo():
    """Capa opaca: periodo de 128 px."""
    img, d = canvas(W, H)
    d.rectangle((0, 0, W - 1, H - 1), fill=C("cielo_fondo"))
    for x in range(0, W, 128):
        top = 170                                                        # misma altura: periodo exacto
        d.rectangle((x + 36, top, x + 91, H - 1), fill=C("cielo_medio"))
        d.rectangle((x + 36, top, x + 91, top + 3), fill=C("nube_noche"))
        for y in range(top + 24, H - 20, 32):
            d.rectangle((x + 44, y, x + 83, y + 1), fill=C("nube_noche"))
            d.rectangle((x + 46, y + 8, x + 47, y + 9), fill=C("azul_sombra"))
    d.rectangle((0, H - 48, W - 1, H - 1), fill=C("nube_noche"))       # zocalo del centro de datos
    return img


RACKS = (40, 360, 700, 1010)


def torres():
    img, d = canvas(W, H)
    for k, rx in enumerate(RACKS):
        top = 230 + (k % 2) * 60
        x0, x1 = rx, rx + 159
        d.rectangle((x0, top, x1, H - 1), fill=C("cielo_medio"))
        d.rectangle((x0, top, x0, H - 1), fill=C("plata"))               # filo de plata (1 px)
        d.rectangle((x0 + 1, top, x1, top), fill=C("gris_torre"))
        for y in range(top + 20, H - 40, 28):                            # bandejas
            d.rectangle((x0 + 10, y, x1 - 10, y + 15), fill=C("nube_noche"))
            for j in range(3):
                if (y // 28 + j + k) % 4:
                    d.rectangle((x0 + 18 + j * 8, y + 6, x0 + 19 + j * 8, y + 7), fill=C("azul_cable"))
    return img


def cables():
    img, _d = canvas(W, H)
    px = img.load()
    spans = ((24, 300, 70), (330, 660, 96), (690, 960, 60), (990, 1256, 84))
    for a, b, sag in spans:
        for x in range(a, b + 1):
            t = (x - a) / float(b - a)
            y = int(24 + sag * 4 * t * (1 - t))
            for dy in (0, 1):
                px[x, y + dy] = C("azul_sombra")
            if (x - a) % 48 < 4 and 8 < x - a < b - a - 8:              # pulsos de datos
                px[x, y - 1] = C("azul_cable")
                px[x, y + 2] = C("azul_cable")
    return img


def racks():
    """Capa de torre: dos periodos de 384 px identicos (se repite en vertical sin costura)."""
    img, d = canvas(FW, FH)
    for col in range(0, FW, 448):
        x0, x1 = col + 188, col + 259
        for period in (0, FPERIOD):
            for k in range(3):
                y0 = period + k * 128 + 12
                d.rectangle((x0, y0, x1, y0 + 103), fill=C("cielo_medio"))
                d.rectangle((x0, y0, x0, y0 + 103), fill=C("gris_torre"))
                for j in range(4):
                    yy = y0 + 12 + j * 22
                    d.rectangle((x0 + 10, yy, x1 - 10, yy + 11), fill=C("nube_noche"))
                    if (k + j + col // 448) % 3 == 0:
                        d.rectangle((x1 - 20, yy + 4, x1 - 19, yy + 5), fill=C("azul_sombra"))
    return img


def layers():
    return {name: builder() for (_n, name, _s), builder in zip(LAYERS, (cielo, torres, cables))}


def composite(tower=False):
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for img in layers().values():
        out.alpha_composite(img)
    if tower:
        out.alpha_composite(racks().crop((0, 0, W, H)))
    return out


def data_text():
    layer_rows = [{"name": n, "texture": "res://" + os.path.join(BG_DIR, f).replace(os.sep, "/"),
                   "scroll_scale": [s, 0.0], "repeat_size": [W, 0], "repeat_times": 3,
                   "tower": dict({"scroll_scale": [s, 0.0], "repeat_size": [W, 0]}, **TOWER_DIM.get(n, {}))}
                  for n, f, s in LAYERS]
    layer_rows.append({"name": FACADE[0], "tower_only": True,
                       "texture": "res://" + os.path.join(BG_DIR, FACADE[1]).replace(os.sep, "/"),
                       "scroll_scale": [1.0, 1.0], "repeat_size": [0, FH], "repeat_times": 2,
                       "tower": {"dim": 0.2}})
    data = {
        "_notes": ("Fondo del Mundo 6 «La Nube» (generado por tools/gen_world6_background.py; no editar a mano). "
                   "Mismo formato que data/world1_background.json (scripts/levels/world1_background.gd): capas de "
                   "atras hacia delante con scroll_scale y repeat_size; cielo con torres lejanas, racks en paralaje "
                   "y cables. En modo torre (6-1, camara por secciones) las tres quedan fijas en Y y la capa Racks "
                   "(tower_only) se mueve con el nivel y se repite en vertical sin costura; tower_dim oscurece un "
                   "poco las capas para que las plataformas destaquen."),
        "z_index": -100,
        "tower_dim": {"color": list(C("nube_noche")[:3]), "amount": 0.3},
        "layers": layer_rows,
    }
    return json.dumps(data, indent="\t", ensure_ascii=False) + "\n"


# La escena usa World6Background (hereda de World1Background): el audio del Mundo 6 (paso 25) se enlazara por su
# clase, como en los Mundos 3-5.
SCENE_TEXT = ('[gd_scene load_steps=2 format=3]\n\n'
              '[ext_resource type="Script" path="res://scripts/levels/world6_background.gd" id="1_bg"]\n\n'
              '[node name="World6Background" type="Node2D"]\n'
              'script = ExtResource("1_bg")\n'
              'data_path = "res://data/world6_background.json"\n')


def images():
    out = dict(layers())
    out[FACADE[1]] = racks()
    return out


def main(argv):
    check = "--check" in argv
    errors = []
    for name, img in images().items():
        path = os.path.join(REPO, BG_DIR, name)
        if check:
            if not os.path.exists(path) or Image.open(path).convert("RGBA").tobytes() != img.tobytes():
                errors.append("%s no esta al dia" % os.path.join(BG_DIR, name))
        else:
            img.save(path, optimize=True)
    for rel, text in ((DATA_REL, data_text()), (SCENE_REL, SCENE_TEXT)):
        path = os.path.join(REPO, rel)
        if check:
            if not os.path.exists(path) or open(path, encoding="utf-8").read() != text:
                errors.append("%s no esta al dia" % rel)
        else:
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text)
    if "--preview" in argv:
        prev = argv[argv.index("--preview") + 1]
        both = Image.new("RGBA", (W, H * 2))
        both.paste(composite(), (0, 0))
        both.paste(composite(tower=True), (0, H))
        both.save(prev)
    for error in errors:
        print("gen_world6_background: %s (python3 -I tools/gen_world6_background.py)" % error, file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
