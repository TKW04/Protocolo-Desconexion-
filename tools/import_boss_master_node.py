#!/usr/bin/env python3
"""Arte final del Nodo Maestro (Mundo 6; plan y gasto en docs/plan-arte-mundo-6.md,
2026-11-04).

Rehace los cuadros del rack desde las hojas de AutoSprite guardadas en
hojas/master_node/<anim>/spritesheet.png (5 x 5 cuadros de 512), sacadas del base
dibujado por script (tools/gen_master_node_base.py) y subido con upload_character:

  1. En cada animacion, la celda de referencia (la primera de ANIMS) da la caja
     del CUERPO del rack (las columnas casi enteras de opaco; las bahias que salen
     en Defrag quedan fuera: tools/import_boss_vendor.body_box). Esa caja llena
     BODY_ART pixeles de arte (la caja de 3 x 6 tiles a rejilla 4) con MARGIN_ART
     de margen. Todas las celdas de la animacion usan la misma transformacion.
  2. Cada celda se reduce (media por caja, alfa premultiplicado), el alfa se
     umbraliza y pasa a mundo6_provisional.gpl sin los rojos (dano y el nucleo:
     el LED rojo de la ventana lo pone el codigo), los ambares ni el Lavanda del
     Debug (EXCLUDE); los pixeles sueltos se quitan. El borde de la silueta va a
     EDGE (plata, el filo del provisional) para que el rack no se funda con el
     cielo oscuro de la arena.
  3. Se amplia x GRID sin filtro.

El rack siempre mira de frente (sin reflejar). Lienzo de CANVAS px colocado en
BODY_OFFSET_PX de la esquina de la caja (MasterNode.ART_BODY_OFFSET). Salida:
assets/sprites/bosses/master_node/master_node_<anim>_<NN>.png. Los fps y cuando
sale cada animacion, en MasterNode.ART_ANIMS.

Uso:
    /usr/bin/python3 tools/import_boss_master_node.py           # rehace los PNG
    /usr/bin/python3 tools/import_boss_master_node.py --check   # comprueba que estan al dia
"""

import argparse
import os
import site
import sys
import tempfile

sys.path.append(site.getusersitepackages())
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from PIL import Image  # noqa: E402
import reduce_palette  # noqa: E402
from import_boss_curator import cell_image, parse_cells  # noqa: E402
from import_boss_curator import ALPHA_CUT  # noqa: E402
from import_boss_vendor import body_box, despeckle  # noqa: E402

GPL = os.path.join(ROOT, "assets", "palettes", "mundo6_provisional.gpl")
## Rojos (dano, el nucleo), ambares (puntos de atencion) y el Lavanda del Debug fuera.
EXCLUDE = ["alerta", "alerta_sombra", "ambar", "ambar_sombra", "debug_lavanda"]
FORBIDDEN = EXCLUDE
EDGE = "plata"
SHEETS = os.path.join(ROOT, "hojas", "master_node")
OUT = os.path.join(ROOT, "assets", "sprites", "bosses", "master_node")
PREFIX = "master_node"

## Cuerpo: 48 x 96 pixeles de arte a rejilla 4 = la caja de 3 x 6 tiles (192 x 384).
BODY_ART = (48, 96)
## Margen en pixeles de arte (x: las bahias de Defrag y las que salen en defeat,
## hasta 9 a cada lado: con 8 se cortaban los ultimos cuadros, 2026-11-04; y: la
## inclinacion de defeat).
MARGIN_ART = (10, 4)
GRID = 4
CANVAS_ART = (BODY_ART[0] + 2 * MARGIN_ART[0], BODY_ART[1] + 2 * MARGIN_ART[1])
CANVAS = (CANVAS_ART[0] * GRID, CANVAS_ART[1] * GRID)
## Esquina del lienzo respecto a la de la caja (px del juego); la copia
## MasterNode.ART_BODY_OFFSET.
BODY_OFFSET_PX = (-MARGIN_ART[0] * GRID, -MARGIN_ART[1] * GRID)

## Animaciones sin nada que salga por los lados: se borra lo opaco fuera de las
## columnas del cuerpo (CLIP_PAD px de la hoja de holgura). La IA dejo una mancha
## blanca suelta a la izquierda del rack en idle y swap.
CLIP_X = ("idle", "window_open", "swap")
CLIP_PAD = 6

## window_open: la escotilla abierta de la IA se queda a la izquierda de su hueco
## y, con el nucleo por codigo (WeakPoint) dentro del hueco, parecian dos
## compuertas (2026-11-04). En los cuadros en que la puerta ya salio del hueco se
## repinta esa franja (columnas del cuerpo DOOR_COLS, filas DOOR_ROWS, en pixeles
## de arte respecto a la caja del cuerpo) con la del primer cuadro (la escotilla
## cerrada) sin la escotilla: la rejilla de la izquierda y el panel liso.
DOOR_ANIM = "window_open"
DOOR_COLS = (-1, 17)
DOOR_ROWS = (71, 90)
## Columna del panel liso entre la rejilla y la escotilla (primer cuadro).
DOOR_PLAIN_COL = 14
## Columnas que la puerta abierta ocupa y la escotilla cerrada no (si cambian
## respecto al primer cuadro, la puerta ya salio del hueco).
DOOR_PROBE_COLS = (-1, 12)

## anim: celdas (la referencia es la primera).
ANIMS = {
    "idle": "0-23",
    "window_open": "0-24",
    "swap": "0-24",
    "rise": "0-23",
    "descend": "0-24",
    "defeat": "0-24",
}


def source_rect(box):
    x0, y0, x1, y1 = box
    sx, sy = (x1 - x0) / BODY_ART[0], (y1 - y0) / BODY_ART[1]
    mx, my = MARGIN_ART
    return (x0 - mx * sx, y0 - my * sy, x1 + mx * sx, y1 + my * sy)


def to_art(cell, src):
    pad = max(cell.size)
    big = Image.new("RGBA", (cell.width + 2 * pad, cell.height + 2 * pad), (0, 0, 0, 0))
    big.paste(cell, (pad, pad))
    src = (src[0] + pad, src[1] + pad, src[2] + pad, src[3] + pad)
    small = big.convert("RGBa").resize(CANVAS_ART, Image.BOX, box=src).convert("RGBA")
    px = small.load()
    for y in range(small.height):
        for x in range(small.width):
            p = px[x, y]
            px[x, y] = (p[0], p[1], p[2], 255) if p[3] >= ALPHA_CUT else (0, 0, 0, 0)
    return small


def clip_x(cell, x0, x1):
    """Borra lo opaco fuera de las columnas [x0, x1) de la celda."""
    out = cell.copy()
    blank = Image.new("RGBA", out.size, (0, 0, 0, 0))
    if x0 > 0:
        out.paste(blank.crop((0, 0, x0, out.height)), (0, 0))
    if x1 < out.width:
        out.paste(blank.crop((x1, 0, out.width, out.height)), (x1, 0))
    return out


def reduce_art(art, allowed, rgb):
    edge_color = rgb[EDGE] + (255,)
    out = despeckle(reduce_palette.reduce_image(art, allowed))
    px = out.load()
    w, h = out.size
    edge = []
    for y in range(h):
        for x in range(w):
            if not px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < w and 0 <= ny < h) or not px[nx, ny][3]:
                    edge.append((x, y))
                    break
    for x, y in edge:
        px[x, y] = edge_color
    return out


def hide_open_door(art, first):
    """Repinta la franja de la puerta abierta con la del primer cuadro sin la escotilla."""
    mx, _ = MARGIN_ART
    px, ref = art.load(), first.load()
    rows = range(DOOR_ROWS[0] + MARGIN_ART[1], DOOR_ROWS[1] + MARGIN_ART[1])
    probe = range(DOOR_PROBE_COLS[0] + mx, DOOR_PROBE_COLS[1] + mx)
    if all(px[x, y] == ref[x, y] for y in rows for x in probe):
        return art
    for y in rows:
        for x in range(DOOR_COLS[0] + mx, DOOR_COLS[1] + mx):
            src = x if x < DOOR_PLAIN_COL + mx else DOOR_PLAIN_COL + mx
            px[x, y] = ref[src, y]
    return art


def allowed_colors():
    return reduce_palette.select_colors(reduce_palette.load_gpl(GPL), exclude=EXCLUDE)


def build(out_dir):
    allowed = allowed_colors()
    rgb = dict(allowed)
    files = []
    os.makedirs(out_dir, exist_ok=True)
    for anim, cells_spec in ANIMS.items():
        sheet = Image.open(os.path.join(SHEETS, anim, "spritesheet.png")).convert("RGBA")
        cells = parse_cells(cells_spec)
        box = body_box(cell_image(sheet, cells[0]))
        src = source_rect(box)
        first = None
        for i, c in enumerate(cells):
            cell = cell_image(sheet, c)
            if anim in CLIP_X:
                cell = clip_x(cell, box[0] - CLIP_PAD, box[2] + CLIP_PAD)
            art = reduce_art(to_art(cell, src), allowed, rgb)
            if anim == DOOR_ANIM:
                if first is None:
                    first = art.copy()
                else:
                    art = hide_open_door(art, first)
            name = f"{PREFIX}_{anim}_{i:02d}.png"
            art.resize(CANVAS, Image.NEAREST).save(os.path.join(out_dir, name))
            files.append(name)
    return files, allowed


def check():
    bad = []
    full = reduce_palette.load_gpl(GPL)
    forbidden = {tuple(c) for n, c in full if n in FORBIDDEN}
    with tempfile.TemporaryDirectory() as tmp:
        files, allowed = build(tmp)
        for f in files:
            mine, theirs = os.path.join(OUT, f), os.path.join(tmp, f)
            if not os.path.exists(mine):
                bad.append(f"{f}: falta")
                continue
            a, b = Image.open(mine).convert("RGBA"), Image.open(theirs).convert("RGBA")
            if a.size != b.size or a.tobytes() != b.tobytes():
                bad.append(f"{f}: no esta al dia")
            errs = reduce_palette.check_image(a, allowed)
            if errs:
                bad.append(f"{f}: {'; '.join(errs)}")
            if any(p[3] and p[:3] in forbidden for p in a.getdata()):
                bad.append(f"{f}: rojo, ambar o el Lavanda del Debug (reservados)")
        extra = sorted(f for f in os.listdir(OUT) if f.endswith(".png") and f not in files) if os.path.isdir(OUT) else []
        for f in extra:
            bad.append(f"{f}: sobra")
    for b in bad:
        print(b)
    print(f"{'FALLO' if bad else 'OK'}: {len(files)} cuadros del Nodo Maestro")
    return 1 if bad else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description="Arte final del Nodo Maestro (AutoSprite)")
    ap.add_argument("--check", action="store_true", help="comprueba que los PNG estan al dia y en la paleta")
    args = ap.parse_args(argv)
    if args.check:
        return check()
    files, _ = build(OUT)
    print(f"Escritos {len(files)} cuadros del Nodo Maestro en {os.path.relpath(OUT, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
