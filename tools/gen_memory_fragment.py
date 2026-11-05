#!/usr/bin/env python3
"""Genera el arte del FRAGMENTO del mensaje sellado (memory_pickup con un memory_id kind
fragment; tanda K2 de docs/propuesta-kernel.md §4.2, 2026-11-04; PROPUESTA).

Un trozo de sobre (la esquina izquierda del sobre de tools/gen_memory_pickup.py) con el
borde derecho roto en dientes, media solapa y el sello partido (medio rombo de
borde_luz con el corte en debug_cian), que GLITCHEA como la carpeta de Kernel: en dos
cuadros una franja horizontal se desplaza 2 px y deja un eco cian desplazado. Mismas
reglas que el sobre: solo colores de assets/palettes/mundo1.gpl + effects_pulse.gpl,
SIN rojos ni ambar (el rojo es dano; el ambar, puntos de atencion), alfa 0 o 255,
24 x 20 dibujado a x2 (draw_scale de la seccion memory_pickup).

Salidas (rutas relativas a assets/sprites/):
  pickups/memory_fragment_idle_00..03.png     reposo: 0 base, 1 franja desplazada,
                                              2 halo cian, 3 eco cian (el bote va por codigo)
  pickups/memory_fragment_collect_00..03.png  recogida: destello, el trozo se parte en
                                              tiras, anillo y chispas (el ascenso, por codigo)
  memory_fragment_frames.tres                 SpriteFrames (memory_fragment_idle y
                                              memory_fragment_collect) para MemoryPickup

Uso (desde la raiz del repo):
  /usr/bin/python3 tools/gen_memory_fragment.py [--check] [--preview <png>]
--check no escribe nada y falla (codigo 1) si los PNG o el .tres del disco no son los
que genera el script, o si algun cuadro usa un color prohibido o un alfa intermedio.
"""
import os
import site
import sys

sys.path.append(site.getusersitepackages())
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
from gen_energy_objects import PAL, Canvas, REPO  # noqa: E402
from gen_hub_objects import sprite_frames_tres  # noqa: E402
from PIL import Image  # noqa: E402

N = PAL["noche_profunda"]
BL = PAL["borde_luz"]
W = PAL["banner_blanco"]
G = PAL["banner_gris"]
R = PAL["resplandor"]
C = PAL["debug_cian"]
CD = PAL["pulse_dim"]
CC = PAL["pulse_core"]

FORBIDDEN = ("alerta", "alerta_sombra", "carmin", "carmin_brillo", "ambar", "ambar_sombra")

SIZE = (24, 20)
IDLE_FRAMES = 4
COLLECT_FRAMES = 4
ANIMS = [
    ("memory_fragment_idle", "pickups/memory_fragment_idle", IDLE_FRAMES, 6.0, True),
    ("memory_fragment_collect", "pickups/memory_fragment_collect", COLLECT_FRAMES, 12.0, False),
]
FRAMES_TRES = "memory_fragment_frames.tres"

# Trozo: caja de la mitad izquierda del sobre (inclusiva) y el borde roto a la derecha.
X0, Y0, X1, Y1 = 4, 6, 15, 17
# Columna del borde roto por fila (dientes): cuanto entra el corte en cada fila.
TEETH = [0, 1, 3, 2, 0, 2, 3, 1, 0, 2, 1, 3]


def piece(cv, flash=False):
    """Trozo de sobre con el borde derecho dentado, media solapa y el sello partido."""
    for j, y in enumerate(range(Y0, Y1 + 1)):
        right = X1 - TEETH[j % len(TEETH)]
        cv.hline(X0, right, y, N)
        if Y0 < y < Y1:
            cv.hline(X0 + 1, right - 1, y, W)
    for (x, y) in ((X0, Y0), (X0, Y1)):
        cv.px[x, y] = (0, 0, 0, 0)
    if flash:
        return
    cv.hline(X0 + 1, X1 - 3, Y1 - 1, G)               # sombra del borde inferior
    for k in range(4):                                # pliegue inferior izquierdo
        cv.p(X0 + 1 + k, Y1 - 1 - k, G)
    for k in range(0, 6):                             # media solapa (diagonal hacia el centro)
        cv.p(X0 + 1 + k, Y0 + 1 + k, BL)
        cv.p(X0 + 2 + k, Y0 + 1 + k, R)
    # sello partido: medio rombo de borde_luz con el corte cian en el borde roto
    sx, sy = 11, 12
    for dy in range(-2, 3):
        half = 2 - abs(dy)
        cv.hline(sx - half, sx, sy + dy, BL)
    cv.vline(sx + 1, sy - 2, sy + 2, C)
    cv.p(sx - 1, sy, N)


def shift_band(cv, y0, y1, dx):
    """Desplaza dx px a la derecha la franja de filas y0..y1 (glitch)."""
    rows = [[cv.px[x, y] for x in range(cv.w)] for y in range(y0, y1 + 1)]
    for i, y in enumerate(range(y0, y1 + 1)):
        for x in range(cv.w):
            src = x - dx
            cv.px[x, y] = rows[i][src] if 0 <= src < cv.w else (0, 0, 0, 0)


def echo(cv, dx, color):
    """Eco de 1 px del color dado a la derecha de lo opaco (aberracion), sin pisarlo."""
    opaque = [(x, y) for y in range(cv.h) for x in range(cv.w) if cv.px[x, y][3] == 255]
    solid = set(opaque)
    for (x, y) in opaque:
        q = (x + dx, y)
        if q not in solid and 0 <= q[0] < cv.w:
            cv.px[q[0], q[1]] = color


def idle(f):
    cv = Canvas(*SIZE)
    piece(cv)
    if f == 1:
        shift_band(cv, 9, 11, 2)
    elif f == 2:
        cv.halo(CD, only_dirs=lambda x, y: (x + y) % 2 == 0)
        cv.sparkle(20, 4)
    elif f == 3:
        echo(cv, 1, C)
        shift_band(cv, 14, 15, -1)
    return cv.img


def ring(cv, cx, cy, r, color, dashed=False):
    pts = set()
    d = r // 2
    for i in range(-d, d + 1):
        pts |= {(cx + i, cy - r), (cx + i, cy + r), (cx - r, cy + i), (cx + r, cy + i)}
    for k in range(1, r - d):
        for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            pts.add((cx + sx * (d + k), cy + sy * (r - k)))
    for (x, y) in pts:
        if not dashed or (x + y) % 2 == 0:
            cv.p(x, y, color)


def collect(f):
    cv = Canvas(*SIZE)
    if f == 0:      # destello: el trozo entero en blanco con halo cian
        piece(cv, flash=True)
        cv.halo(C)
    elif f == 1:    # se parte en tiras que se separan
        piece(cv)
        shift_band(cv, 6, 8, 2)
        shift_band(cv, 12, 13, -2)
        cv.sparkle(20, 3, big=True)
    elif f == 2:    # anillo cian y tiras sueltas
        ring(cv, 11, 11, 8, C)
        for k, y in enumerate((8, 11, 14)):
            cv.hline(8 + k, 13 + k, y, W)
            cv.p(14 + k, y, CD)
    else:           # anillo abierto y chispas que se apagan
        ring(cv, 11, 10, 9, CD, dashed=True)
        cv.sparkle(5, 6)
        cv.sparkle(18, 15)
    return cv.img


def outputs():
    out = {}
    for f in range(IDLE_FRAMES):
        out[f"pickups/memory_fragment_idle_{f:02d}.png"] = idle(f)
    for f in range(COLLECT_FRAMES):
        out[f"pickups/memory_fragment_collect_{f:02d}.png"] = collect(f)
    return out


def frames_resource():
    return sprite_frames_tres([
        (anim, ["res://assets/sprites/%s_%02d.png" % (prefix, i) for i in range(n)], fps, loop)
        for anim, prefix, n, fps, loop in ANIMS])


def color_errors(name, img):
    errs = []
    banned = {PAL[k][:3] for k in FORBIDDEN if k in PAL}
    allowed = {v[:3] for v in PAL.values()}
    for (r, g, b, a) in img.getdata():
        if a not in (0, 255):
            errs.append(f"{name}: alfa intermedio {a}")
            break
        if a == 255 and (r, g, b) in banned:
            errs.append(f"{name}: color prohibido {(r, g, b)}")
            break
        if a == 255 and (r, g, b) not in allowed:
            errs.append(f"{name}: color fuera de la paleta {(r, g, b)}")
            break
    return errs


def check():
    dest = os.path.join(REPO, "assets/sprites")
    errs = []
    imgs = outputs()
    for k, im in imgs.items():
        errs += color_errors(k, im)
        p = os.path.join(dest, k)
        if not os.path.exists(p):
            errs.append(f"falta {k}")
            continue
        cur = Image.open(p).convert("RGBA")
        if cur.size != im.size or list(cur.getdata()) != list(im.getdata()):
            errs.append(f"{k} no es el que genera el script")
    tres = os.path.join(dest, FRAMES_TRES)
    if not os.path.exists(tres) or open(tres, encoding="utf-8").read() != frames_resource():
        errs.append(f"{FRAMES_TRES} no es el que genera el script")
    print("\n".join(errs) if errs else f"gen_memory_fragment --check: OK ({len(imgs)} PNG + {FRAMES_TRES})")
    return 1 if errs else 0


def preview(imgs, path, scale=8):
    bg = PAL["cielo"]
    pad = 6
    names = list(imgs)
    width = (SIZE[0] + pad) * IDLE_FRAMES + pad
    sheet = Image.new("RGBA", (width, (SIZE[1] + pad) * 2 + pad), bg)
    for i, k in enumerate(names):
        row, col = divmod(i, IDLE_FRAMES)
        sheet.alpha_composite(imgs[k], (pad + col * (SIZE[0] + pad), pad + row * (SIZE[1] + pad)))
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(path)


def main(argv):
    if "--check" in argv:
        return check()
    imgs = outputs()
    errs = [e for k, im in imgs.items() for e in color_errors(k, im)]
    if errs:
        print("\n".join(errs))
        return 1
    dest = os.path.join(REPO, "assets/sprites")
    for k, im in imgs.items():
        p = os.path.join(dest, k)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p)
    with open(os.path.join(dest, FRAMES_TRES), "w", encoding="utf-8") as fh:
        fh.write(frames_resource())
    if "--preview" in argv:
        preview(imgs, argv[argv.index("--preview") + 1])
    print(f"{len(imgs)} PNG + {FRAMES_TRES}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
