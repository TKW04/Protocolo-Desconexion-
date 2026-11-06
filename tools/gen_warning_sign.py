#!/usr/bin/env python3
"""Genera los sprites del Aviso (enemigo `warning_sign`) con los colores de assets/palettes/mundo1.gpl.

Mismo estilo que la Burbuja de alerta (tools/gen_alert_bubble.py) y los enemigos del Mundo 1
(tools/gen_world1_enemies.py): pixeles logicos de 2x2 px, contorno de silueta de 2 px en
noche_profunda que sigue la forma (sin recuadro ni fondo), solo colores del mundo (sin debug_cian) y
alfa 0/255.

El Aviso es una notificacion GRANDE ambar: tarjeta redondeada de 72x64 px (contorno incluido) con una
colita corta abajo a la izquierda (8 px mas: caja total de 72x72 px en reposo) y dentro un triangulo
de peligro grande (relleno noche_profunda, borde ambar_sombra) con el "!" en banner_blanco. Flota, sin
patas. La linea de mira y el laser los dibuja el juego por codigo; aqui solo va el cuerpo.

Lienzo de 96x96 px por cuadro. La TARJETA esta centrada en el lienzo: su centro coincide con el
centro del lienzo (48, 48), que es donde el juego pone el centro del cuerpo. El "ojo" (origen del
rayo) es el centro del triangulo: EYE_OFFSET = (0, 6) px desde el centro del lienzo, es decir el
pixel (48, 54) del lienzo. Se dibuja mirando a la derecha (el retroceso de fire va hacia la
izquierda); el juego lo voltea si dispara hacia la izquierda.

Animaciones (assets/sprites/enemies/warning_sign/warning_sign_<anim>_<NN>.png):
  idle     6  flota (+-2 px) y un brillo banner_blanco recorre el borde de la tarjeta
  aim      4  el triangulo se enciende (borde en alerta) y la tarjeta vibra 2 px
  lock     4  bloqueo: el cuerpo alterna alerta / banner_blanco y el "!" brilla con halo
  fire     2  retroceso de 2 px y destello en el ojo
  stunned  4  gris (banner_gris / resplandor / tile_luz), triangulo apagado y chispas que giran
  defeat   5  destello con grietas, se parte en trozos que se alejan, esquirlas y polvo

Tambien escribe assets/sprites/enemies/warning_sign/_preview.png: todos los cuadros x4 sobre
noche_profunda, una fila de siluetas en negro (primer cuadro de cada animacion) y, para comparar, la
silueta de la Burbuja (bubble_idle_00) y del punto rojo (badge_idle_00).
Validador: tools/validate_warning_sign.py (prueba tests/test_warning_sign_art.py).

Uso: python3 -I tools/gen_warning_sign.py   (en este Mac: /usr/bin/python3 tools/gen_warning_sign.py)
"""
import math
import os
import site
import sys

sys.path.append(site.getusersitepackages())
from PIL import Image, ImageDraw  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTE = os.path.join(ROOT, "assets", "palettes", "mundo1.gpl")
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "enemies", "warning_sign")
PREFIX = "warning_sign"
UNIT = 2
FW = FH = 96
LW, LH = FW // UNIT, FH // UNIT  # 48x48 logicos
CLEAR = (0, 0, 0, 0)

ANIMS = {"idle": 6, "aim": 4, "lock": 4, "fire": 2, "stunned": 4, "defeat": 5}

# Ojo (origen del rayo): centro del triangulo, en px desde el centro del lienzo.
EYE_OFFSET = (0, 6)
EYE = (24.0 + EYE_OFFSET[0] / UNIT, 24.0 + EYE_OFFSET[1] / UNIT)  # en logicos (borde de celda)

# Tarjeta (relleno, logicos, inclusivo); el contorno queda 1 logico fuera: x 6..41, y 8..39.
CARD = (7, 9, 40, 38)
CORNER = 5.0
# Triangulo: vertice arriba en y = 13, base en y = 35 (continuo), media anchura maxima 13,5.
TRI_TOP, TRI_BOT, TRI_HW = 13.0, 35.0, 13.5


def load_palette(path):
    colors = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            parts = line.split()
            if len(parts) >= 4 and all(p.isdigit() for p in parts[:3]):
                colors[parts[3]] = tuple(int(p) for p in parts[:3]) + (255,)
    return colors


P = load_palette(PALETTE)


class Frame:
    def __init__(self):
        self.px = [[None] * LW for _ in range(LH)]

    def put(self, x, y, color):
        if 0 <= x < LW and 0 <= y < LH and color is not None:
            self.px[y][x] = color

    def get(self, x, y):
        return self.px[y][x] if 0 <= x < LW and 0 <= y < LH else None

    def image(self):
        img = Image.new("RGBA", (FW, FH), CLEAR)
        d = ImageDraw.Draw(img)
        for y in range(LH):
            for x in range(LW):
                c = self.px[y][x]
                if c is not None:
                    d.rectangle([x * UNIT, y * UNIT, x * UNIT + UNIT - 1, y * UNIT + UNIT - 1], fill=P[c])
        return img


# ------------------------------------------------------------------ formas
def in_card(x, y, dx=0, dy=0):
    x0, y0, x1, y1 = CARD
    x0, x1, y0, y1 = x0 + dx, x1 + dx, y0 + dy, y1 + dy
    if not (x0 <= x <= x1 and y0 <= y <= y1):
        return False
    cx = min(max(x + 0.5, x0 + CORNER), x1 + 1 - CORNER)
    cy = min(max(y + 0.5, y0 + CORNER), y1 + 1 - CORNER)
    return math.hypot(x + 0.5 - cx, y + 0.5 - cy) <= CORNER


def in_tail(x, y, dx=0, dy=0):
    # colita corta abajo a la izquierda: 4 filas que se estrechan hacia la izquierda
    y0 = CARD[3] + 1 + dy
    i = y - y0
    if not 0 <= i < 4:
        return False
    left = 12 + dx - i
    right = 18 + dx - 2 * i
    return left <= x <= right


def body_mask(dx=0, dy=0):
    return {(x, y) for y in range(LH) for x in range(LW) if in_card(x, y, dx, dy) or in_tail(x, y, dx, dy)}


def in_tri(x, y, dx=0, dy=0):
    yc = y + 0.5 - dy
    if not TRI_TOP <= yc <= TRI_BOT:
        return False
    hw = (yc - TRI_TOP) / (TRI_BOT - TRI_TOP) * TRI_HW + 0.6
    return abs(x + 0.5 - dx - 24.0) <= hw


def neighbors4(x, y):
    return ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))


def neighbors8(x, y):
    return [(x + a, y + b) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]


def outline(f, mask, color="noche_profunda"):
    for (x, y) in mask:
        for n in neighbors8(x, y):
            if n not in mask and f.get(*n) is None:
                f.put(n[0], n[1], color)


def exclamation_cells(dx=0, dy=0):
    cells = []
    for i, y in enumerate(range(17, 28)):
        w0 = 0 if i < 8 else 1
        for x in range(22 + w0, 26 - w0):
            cells.append((x + dx, y + dy))
    for y in range(29, 32):
        for x in range(23, 25):
            cells.append((x + dx, y + dy))
    for x in (22, 25):
        cells.append((x + dx, 30 + dy))
    return cells


def card(f, dx=0, dy=0, body="ambar", shade="ambar_sombra", hi="banner_blanco", tri_fill="noche_profunda",
         tri_rim="ambar_sombra", mark="banner_blanco", mark_halo=None, shine=None):
    """Tarjeta con contorno, sombra abajo a la derecha, brillo arriba a la izquierda y el triangulo.

    shine: angulo (grados, 0 = derecha, sentido horario en pantalla) del brillo que recorre el borde."""
    mask = body_mask(dx, dy)
    for (x, y) in mask:
        lit = (x + 2, y + 2) in mask and (x + 1, y + 1) in mask
        f.put(x, y, body if lit else shade)
    if hi is not None:
        # canto superior izquierdo: arco de brillo de 1 logico y un punto
        for (x, y) in mask:
            if ((x, y - 1) not in mask or (x - 1, y) not in mask) and (x, y) in mask:
                if x <= CARD[0] + dx + 9 and y <= CARD[1] + dy + 9:
                    f.put(x, y, hi)
    if shine is not None:
        cx, cy = 24.0 + dx, 24.0 + dy
        rim = [(x, y) for (x, y) in mask if any(n not in mask for n in neighbors4(x, y)) and in_card(x, y, dx, dy)]
        for (x, y) in rim:
            ang = math.degrees(math.atan2(y + 0.5 - cy, x + 0.5 - cx)) % 360
            diff = (ang - shine + 180) % 360 - 180
            if abs(diff) <= 9:
                f.put(x, y, "banner_blanco")
                inner = (x + (1 if x + 0.5 < cx else -1) * (abs(x + 0.5 - cx) > 15),
                         y + (1 if y + 0.5 < cy else -1) * (abs(y + 0.5 - cy) > 13))
                if abs(diff) <= 4 and inner in mask:
                    f.put(inner[0], inner[1], "banner_blanco")
    tri = {(x, y) for y in range(LH) for x in range(LW) if in_tri(x, y, dx, dy)}
    for (x, y) in tri:
        edge = any(n not in tri for n in neighbors4(x, y))
        f.put(x, y, tri_rim if edge else tri_fill)
    if mark is not None:
        cells = exclamation_cells(dx, dy)
        if mark_halo is not None:
            cs = set(cells)
            for (x, y) in cells:
                for n in neighbors8(x, y):
                    if n not in cs and n in tri and f.get(*n) == tri_fill:
                        f.put(n[0], n[1], mark_halo)
        for (x, y) in cells:
            f.put(x, y, mark)
    outline(f, mask)
    return mask


def spark(f, x, y, color, big=True):
    f.put(x, y, color)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        f.put(x + dx, y + dy, color)
    if big:
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
            f.put(x + dx, y + dy, color)


# ------------------------------------------------------------------ animaciones
def idle_frames(n):
    bob = [0, -1, -1, 0, 1, 1]
    frames = []
    for i in range(n):
        f = Frame()
        card(f, dy=bob[i % len(bob)], shine=(200 + i * 360 / n) % 360)
        frames.append(f)
    return frames


def aim_frames(n):
    shake = [0, 1, 0, -1]
    frames = []
    for i in range(n):
        f = Frame()
        card(f, dx=shake[i % 4], tri_rim="alerta_sombra" if i == 0 else "alerta",
             mark="ambar" if i == 0 else "banner_blanco")
        frames.append(f)
    return frames


def lock_frames(n):
    frames = []
    for i in range(n):
        f = Frame()
        if i % 2 == 0:
            card(f, body="alerta", shade="alerta_sombra", hi="banner_blanco", tri_rim="banner_blanco",
                 mark="banner_blanco", mark_halo="ambar")
        else:
            card(f, body="banner_blanco", shade="banner_gris", hi=None, tri_rim="alerta",
                 mark="banner_blanco", mark_halo="alerta")
        frames.append(f)
    return frames


def eye_flash(f, dx, size):
    """Destello en el ojo: nucleo redondo banner_blanco, anillo alerta y rayos en cruz."""
    ex, ey = EYE[0] + dx, EYE[1]
    core, ring = (2.2, 3.3) if size >= 3 else (1.5, 2.4)
    for y in range(int(ey) - 6, int(ey) + 6):
        for x in range(int(ex) - 6, int(ex) + 6):
            d = math.hypot(x + 0.5 - ex, y + 0.5 - ey)
            if d <= core:
                f.put(x, y, "banner_blanco")
            elif d <= ring:
                f.put(x, y, "alerta")
    arm = size + 3
    for k in range(int(ring) + 1, arm + 1):
        c = "banner_blanco" if k < arm else "ambar"
        for x in (int(ex) - 1, int(ex)):
            f.put(x, int(ey) - 1 - k, c)
            f.put(x, int(ey) + k, c)
        for y in (int(ey) - 1, int(ey)):
            f.put(int(ex) - 1 - k, y, c)
            f.put(int(ex) + k, y, c)


def fire_frames(n):
    frames = []
    for i in range(n):
        f = Frame()
        dx = -1 if i == 0 else 0
        card(f, dx=dx, body="ambar", tri_rim="alerta", mark=None if i == 0 else "banner_blanco")
        eye_flash(f, dx, 4 if i == 0 else 2)
        frames.append(f)
    return frames


STUN = dict(body="banner_gris", shade="resplandor", hi="banner_blanco", tri_fill="tile_luz",
            tri_rim="resplandor", mark="resplandor")


def stunned_frames(n):
    frames = []
    for i in range(n):
        f = Frame()
        card(f, dy=1, **STUN)
        a0 = i * 2 * math.pi / n
        for k in range(2):
            a = a0 + k * math.pi
            sx = int(round(24 + math.cos(a) * 13))
            sy = int(round(5 + math.sin(a) * 2))
            spark(f, sx, sy, "banner_blanco" if k == 0 else "ambar", big=math.sin(a) > 0)
        frames.append(f)
    return frames


def color_grid(**kw):
    """Cuerpo sin contorno (para trocearlo)."""
    f = Frame()
    mask = card(f, **kw)
    return {(x, y): f.get(x, y) for (x, y) in mask | {(x, y) for y in range(LH) for x in range(LW)
                                                     if in_tri(x, y)}}


SECTORS = 6


def sector(x, y):
    ang = math.degrees(math.atan2(y + 0.5 - 24.0, x + 0.5 - 24.0)) % 360
    return int(((ang + 15) % 360) // (360 / SECTORS))


def defeat_frames(n):
    frames = []
    # 0: destello con grietas
    f = Frame()
    card(f, body="banner_blanco", shade="banner_gris", hi=None, tri_fill="alerta", tri_rim="banner_blanco",
         mark="banner_blanco")
    for k in range(SECTORS):
        a = math.radians(k * 360 / SECTORS - 15 + 360 / SECTORS)
        for r in range(4, 19):
            x, y = int(24 + math.cos(a) * r), int(24 + math.sin(a) * r)
            if f.get(x, y) not in (None, "noche_profunda"):
                f.put(x, y, "noche_profunda")
    frames.append(f)
    grid = color_grid()
    pieces = {}
    for (x, y), c in grid.items():
        pieces.setdefault(sector(x, y), {})[(x, y)] = c
    # 1-2: trozos que se alejan (el 2, mas lejos y desgastados)
    for dist, erode in ((3, 0), (5, 1)):
        f = Frame()
        for k, cells in pieces.items():
            a = math.radians(k * 360 / SECTORS - 15 + 180 / SECTORS)
            ox, oy = int(round(math.cos(a) * dist)), int(round(math.sin(a) * dist))
            cs = dict(cells)
            for _ in range(erode):
                cs = {p: c for p, c in cs.items() if all(nb in cs for nb in neighbors4(*p))}
            moved = {(x + ox, y + oy): c for (x, y), c in cs.items()}
            for (x, y), c in moved.items():
                f.put(x, y, c)
            outline(f, set(moved))
        frames.append(f)
    # 3: esquirlas ambar
    f = Frame()
    for k in range(10):
        a = math.radians(k * 36 + 10)
        gx, gy = int(round(24 + math.cos(a) * 17)), int(round(24 + math.sin(a) * 15 + 2))
        f.put(gx, gy, "ambar")
        f.put(gx + 1, gy, "ambar")
        f.put(gx, gy + 1, "ambar_sombra")
        f.put(gx + 1, gy + 1, "ambar_sombra")
    spark(f, 24, 24, "banner_blanco", big=False)
    frames.append(f)
    # 4: polvo que se apaga
    f = Frame()
    for k in range(8):
        a = math.radians(k * 45 + 25)
        f.put(int(round(24 + math.cos(a) * 19)), int(round(24 + math.sin(a) * 17 + 4)), "banner_gris")
    frames.append(f)
    return frames[:n]


BUILDERS = {"idle": idle_frames, "aim": aim_frames, "lock": lock_frames, "fire": fire_frames,
            "stunned": stunned_frames, "defeat": defeat_frames}


def outputs():
    """{anim: [Image, ...]} con los cuadros generados (sin escribir nada)."""
    sheets = {}
    for anim, count in ANIMS.items():
        frames = [f.image() for f in BUILDERS[anim](count)]
        assert len(frames) == count, anim
        sheets[anim] = frames
    return sheets


def silhouette(img, fg=(0, 0, 0, 255), bg=None):
    bg = bg or P["banner_blanco"]
    out = Image.new("RGBA", img.size, bg)
    out.paste(Image.new("RGBA", img.size, fg), (0, 0), img)
    return out


def preview(sheets):
    scale, pad = 4, 8
    cell = FW * scale + pad
    cols = max(len(v) for v in sheets.values())
    rows = len(sheets) + 1
    img = Image.new("RGBA", (pad + cols * cell, pad + rows * cell), P["noche_profunda"])
    d = ImageDraw.Draw(img)
    y = pad
    for frames in sheets.values():
        for i, im in enumerate(frames):
            x = pad + i * cell
            d.rectangle([x, y, x + FW * scale - 1, y + FH * scale - 1], outline=P["tile_luz"])
            img.alpha_composite(im.resize((FW * scale, FH * scale), Image.NEAREST), (x, y))
        y += cell
    sil = [frames[0] for frames in sheets.values()][:cols - 2]
    for rel in ("bubble_idle_00.png", "badge_idle_00.png"):
        p = os.path.join(ROOT, "assets", "sprites", "enemies", rel)
        if os.path.exists(p):
            sil.append(Image.open(p).convert("RGBA"))
    for i, im in enumerate(sil[:cols]):
        x = pad + i * cell
        img.paste(silhouette(im).resize((im.width * scale, im.height * scale), Image.NEAREST), (x, y))
    return img


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for old in os.listdir(OUT_DIR):
        if old.startswith(PREFIX + "_") and old.endswith(".png"):
            os.remove(os.path.join(OUT_DIR, old))
    sheets = outputs()
    for anim, frames in sheets.items():
        for i, im in enumerate(frames):
            im.save(os.path.join(OUT_DIR, f"{PREFIX}_{anim}_{i:02d}.png"))
    preview(sheets).save(os.path.join(OUT_DIR, "_preview.png"))
    print(f"gen_warning_sign: {sum(len(v) for v in sheets.values())} cuadros en {OUT_DIR}")


if __name__ == "__main__":
    main()
