"""Paleta del Mundo 6 «La Nube» (paso 0 de docs/propuesta-mundo-6.md §11).

VARIANTE B «Cielo de servidor» Y DEBUG BASE LAVANDA #b7a2ff, DECIDIDOS POR EL USUARIO (2026-11-03, §9.1): cielo gris
azulado oscuro (#141822-#2a3140) detras de todo lo jugable; la plata y el blanco frio solo en las torres y los cables,
lejos de Isak y de Eco. Los hex de los 12 colores propios son de desarrollo: el paso 7 los mide en maqueta
(tools/palette_mundo6_variants.py) sin cambiar la variante. Las piezas por script del Mundo 6 los leen por nombre de
data/world6_objects.json (seccion palette).

El Debug base (fuera de las zonas remix) es el de debug_colors["6"] de data/hud.json; dentro de una zona remix el
Debug toma el color de ese mundo (debug_colors["1"]..["5"]): A16 cerrada el 2026-11-03, el color es solo estetico.
Se reservan los del Mundo 1 que significan algo en todo el juego: alerta / alerta_sombra (dano) y ambar /
ambar_sombra (puntos de atencion).

--check comprueba que el .gpl y la seccion palette estan al dia y las reglas de docs/propuesta-mundo-6.md §9.1:
  1. el Debug base y los de zona (debug_colors 1-5) a dE76 >= 30 del rojo de dano (alerta / alerta_sombra) y del
     carmin del punto debil, tambien con el tinte del Debug; debug_colors["6"] es el Lavanda de la paleta;
  2. el contorno negro de 1 px de lo que el Debug revela contrasta >= 3:1 sobre el Debug base y sobre cada Debug de
     zona;
  3. ningun color del mundo por encima de L* 92 salvo el Debug (el blanco queda para el Debug del Mundo 5);
  4. el cian de Isak y la esfera de Eco (la de siempre: Eco se ve igual en todos los mundos, decision del usuario del
     2026-10-29) contrastan >= 3:1 sobre el fondo jugable (cielo_fondo, cielo_medio y gris_jugable);
  5. los filos de color de las copias optimizadas (seccion optimized de data/world6_objects.json, desde el paso 3)
     son el debug_colors de su mundo;
  6. sin rojos ni naranjas fuera de los reservados (tono 0-45 o 330-360 saturado, o dE < 30 del rojo de dano);
  7. el Debug base se distingue de los Debug de zona: dE >= 30 frente a cada uno (y frente al cian de Isak).
Se informan, sin exigir: dE del Lavanda frente al texto del HUD (#f2f4f8).

Genera assets/palettes/mundo6_provisional.gpl y escribe la seccion palette de data/world6_objects.json.
Con --check sale con 1 si algo no esta al dia o una regla falla (imprime las medidas con --verbose).

Uso: python3 -I tools/palette_mundo6_provisional.py [--check] [--verbose]
"""
import colorsys
import json
import math
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GPL = os.path.join(ROOT, "assets", "palettes", "mundo6_provisional.gpl")
OBJECTS = os.path.join(ROOT, "data", "world6_objects.json")
HUD = os.path.join(ROOT, "data", "hud.json")
DEBUG_MODE = os.path.join(ROOT, "data", "debug_mode.json")

TITLE = "Mundo 6 La Nube - variante B (Cielo de servidor; hex de desarrollo, Debug Lavanda decidido)"
# (nombre, hex, funcion)
COLORS = [
    ("nube_noche", "0b0e15", "Negro de referencia de §9.1: contorno de 1 px de lo que revela el Debug"),
    ("cielo_fondo", "141822", "Cielo gris azulado oscuro: fondo jugable"),
    ("cielo_medio", "1e2430", "Cielo medio: torres lejanas en paralaje"),
    ("gris_jugable", "2a3140", "Suelo y paredes de los servidores (lo jugable)"),
    ("gris_torre", "4a5366", "Cuerpo de las torres, bordes de las plataformas"),
    ("plata", "8e98ab", "Plata de las torres y del filo de las copias optimizadas"),
    ("plata_clara", "c4cbd8", "Brillo de la plata (solo en torres y cables, lejos de lo jugable)"),
    ("texto_claro", "dde3ec", "Blanco frio (L* <= 92): carteles del sistema, icono del Modo Avion listo"),
    ("texto_tenue", "7d8698", "Texto apagado: Modo Avion enfriandose, etiquetas"),
    ("azul_cable", "6f9fd8", "Luces azul palido de los cables y LED de los nodos"),
    ("azul_sombra", "3b5a85", "Sombra de los cables"),
    ("azul_palido", "a9c6ec", "LED encendido, aviso de la onda del nodo de servidor"),
    ("alerta", "ff4a2a", "Rojo de dano (el del Mundo 1, reservado: pinchos y puntos debiles)"),
    ("alerta_sombra", "a3221c", "Sombra de lo rojo (reservado)"),
    ("ambar", "ffa000", "Puntos de atencion (el del Mundo 1, reservado)"),
    ("ambar_sombra", "a85f00", "Sombra de los puntos de atencion (reservado)"),
]
## Decidido por el usuario el 2026-11-03 (docs/propuesta-mundo-6.md §9.1, opcion 1 «Lavanda»).
DEBUG = ("debug_lavanda", "b7a2ff", "Debug base del Mundo 6: Lavanda (DECIDIDO; debug_colors[\"6\"] de data/hud.json)")

## Reservados del Mundo 1 (significan lo mismo en todo el juego).
RESERVED = {"alerta": "ff4a2a", "alerta_sombra": "a3221c", "ambar": "ffa000", "ambar_sombra": "a85f00"}
## Carmin del punto debil (Mundo 1) y su brillo.
CARMIN = ("e0004a", "ff5a8c")
## Cian de la ropa de Isak (hoja importada).
ISAK_CYANS = ("29defa", "36c0d4")
## Esfera de Eco (borde_luz y banner_blanco del Mundo 1): la misma en todos los mundos.
ECO_COLORS = ("9bb0e8", "f2f4f8")
## Texto del HUD (banner_blanco del Mundo 1).
HUD_TEXT = "f2f4f8"
OUTLINE_NAME = "nube_noche"
BACKS = ("cielo_fondo", "cielo_medio", "gris_jugable")
ZONE_WORLDS = ("1", "2", "3", "4", "5")

# Umbrales de §9.1.
MIN_DE_RED = 30.0
MIN_CONTRAST = 3.0
MAX_L = 92.0
WARM_HUES = ((0.0, 45.0), (330.0, 360.0))
WARM_MIN_SAT = 0.4
MIN_DE_ZONES = 30.0


# ------------------------------------------------------------------ color
def hx(value):
    value = value.lower().lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def hsv(value):
    return colorsys.rgb_to_hsv(*(c / 255.0 for c in hx(value)))


def _lin(v):
    v /= 255.0
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def rel_lum(c):
    return 0.2126 * _lin(c[0]) + 0.7152 * _lin(c[1]) + 0.0722 * _lin(c[2])


def ratio(a, b):
    la, lb = rel_lum(a), rel_lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def lab(c):
    r, g, b = (_lin(v) for v in c)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def f(t):
        return t ** (1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
    fx, fy, fz = f(x), f(y), f(z)
    return 116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)


def de(a, b):
    """Delta E CIE76 (Lab), como tools/palette_mundo1_preview.py."""
    return math.dist(lab(a), lab(b))


def tint(c, tint_hex):
    """Tinte del Debug sin vineta (la misma formula que tools/palette_mundo5_provisional.tint)."""
    with open(DEBUG_MODE, encoding="utf-8") as fh:
        cfg = json.load(fh)
    t = tuple(x / 255.0 for x in hx(tint_hex))
    base = [x / 255.0 for x in c]
    luma = 0.299 * base[0] + 0.587 * base[1] + 0.114 * base[2]
    mono = [luma * k * cfg["tint_gain"] for k in t]
    s = cfg["tint_strength"]
    out = [b + (m - b) * s for b, m in zip(base, mono)]
    return tuple(max(0, min(255, round(x * 255))) for x in out)


def _in_hues(value, ranges, min_sat):
    h, s, v = hsv(value)
    return s >= min_sat and v >= 0.2 and any(lo <= h * 360.0 <= hi for lo, hi in ranges)


def _hud_colors():
    with open(HUD, encoding="utf-8") as fh:
        raw = json.load(fh).get("debug_colors", {})
    return {k: str(v).lower().lstrip("#") for k, v in raw.items()}


def _hud_debug():
    return _hud_colors().get("6", "")


def zone_colors():
    """Debug de cada zona remix: el del mundo de origen (debug_colors 1-5)."""
    hud = _hud_colors()
    return {w: hud[w] for w in ZONE_WORLDS if w in hud}


def _optimized_edges():
    """Filos de las copias optimizadas (seccion optimized.edge_colors; vacio hasta el paso 3)."""
    if not os.path.exists(OBJECTS):
        return {}
    with open(OBJECTS, encoding="utf-8") as fh:
        data = json.load(fh)
    edges = data.get("optimized", {}).get("edge_colors", {})
    return {str(k): str(v).lower().lstrip("#") for k, v in edges.items() if not str(k).startswith("_")}


# ------------------------------------------------------------------ medidas
def metrics(colors=None, debug_hex=None, zones=None):
    rows = COLORS if colors is None else colors
    p = {n: hx(v) for n, v, _ in rows}
    dbg = DEBUG[1] if debug_hex is None else debug_hex
    zones = zone_colors() if zones is None else zones
    debugs = [dbg] + list(zones.values())
    reds = [hx(RESERVED["alerta"]), hx(RESERVED["alerta_sombra"])] + [hx(c) for c in CARMIN]
    own = [(n, v) for n, v, _ in rows if n not in RESERVED]
    outline = p[OUTLINE_NAME]
    return {
        "de_debug_red": min(de(hx(d), r) for d in debugs for r in reds),
        "de_debug_red_tint": min(de(hx(d), tint(r, d)) for d in debugs for r in reds),
        "cr_outline_debug": min(ratio(outline, hx(d)) for d in debugs),
        "max_l": max(lab(p[n])[0] for n, _v, _r in rows),
        "too_light": [n for n, _v, _r in rows if lab(p[n])[0] > MAX_L],
        "cr_isak": min(ratio(hx(c), p[b]) for c in ISAK_CYANS for b in BACKS),
        "cr_eco": min(ratio(hx(c), p[b]) for c in ECO_COLORS for b in BACKS),
        "warm": [n for n, v in own if _in_hues(v, WARM_HUES, WARM_MIN_SAT)
                 or min(de(p[n], r) for r in reds[:2]) < MIN_DE_RED],
        "de_debug_zones": min([de(hx(dbg), hx(z)) for z in zones.values()] + [de(hx(dbg), hx(c)) for c in ISAK_CYANS]),
        "de_debug_hud": de(hx(dbg), hx(HUD_TEXT)),
        "cr_debug_back": ratio(hx(dbg), p["cielo_fondo"]),
    }


def check_rules(colors=None, debug_hex=None, zones=None, edges=None):
    rows = COLORS if colors is None else colors
    hexes = {n: v for n, v, _ in rows}
    dbg = DEBUG[1] if debug_hex is None else debug_hex
    zones = zone_colors() if zones is None else zones
    edges = _optimized_edges() if edges is None else edges
    errors = []
    for name, value in RESERVED.items():
        if hexes.get(name) != value:
            errors.append("%s esta reservado (#%s)" % (name, value))
    m = metrics(rows, dbg, zones)
    # 1. Debug (base y de zona) frente al rojo de dano y al carmin.
    if m["de_debug_red"] < MIN_DE_RED:
        errors.append("regla 1: un Debug (base o de zona) esta demasiado cerca del rojo de dano o del carmin "
                      "(dE %.1f < %.0f)" % (m["de_debug_red"], MIN_DE_RED))
    if m["de_debug_red_tint"] < MIN_DE_RED:
        errors.append("regla 1: con el tinte del Debug el rojo de dano se acerca al Debug (dE %.1f < %.0f)"
                      % (m["de_debug_red_tint"], MIN_DE_RED))
    if _hud_debug() != dbg:
        errors.append("regla 1: debug_colors[\"6\"] de data/hud.json (#%s) no es el Debug de la paleta (#%s)"
                      % (_hud_debug(), dbg))
    # 2. Contorno negro de lo que revela el Debug.
    if m["cr_outline_debug"] < MIN_CONTRAST:
        errors.append("regla 2: el contorno negro sobre un Debug < 3:1 (%.2f)" % m["cr_outline_debug"])
    # 3. Nada por encima de L* 92 salvo el Debug.
    if m["too_light"]:
        errors.append("regla 3: colores por encima de L* %.0f (reservado al Debug): %s"
                      % (MAX_L, ", ".join(m["too_light"])))
    # 4. Isak y Eco sobre el fondo jugable.
    if m["cr_isak"] < MIN_CONTRAST:
        errors.append("regla 4: el cian de Isak sobre el fondo jugable < 3:1 (%.2f)" % m["cr_isak"])
    if m["cr_eco"] < MIN_CONTRAST:
        errors.append("regla 4: la esfera de Eco sobre el fondo jugable < 3:1 (%.2f)" % m["cr_eco"])
    # 5. Filos de las copias optimizadas = debug_colors de su mundo.
    hud = _hud_colors()
    for world, value in sorted(edges.items()):
        if world not in ZONE_WORLDS or hud.get(world) != value:
            errors.append("regla 5: el filo de las copias del Mundo %s (#%s) no es su debug_colors (#%s)"
                          % (world, value, hud.get(world, "?")))
    # 6. Sin rojos ni naranjas.
    if m["warm"]:
        errors.append("regla 6: rojos o naranjas fuera de los reservados: %s" % ", ".join(m["warm"]))
    # 7. El Debug base se distingue de los de zona y del cian de Isak.
    if m["de_debug_zones"] < MIN_DE_ZONES:
        errors.append("regla 7: el Debug base se confunde con un Debug de zona o con el cian de Isak (dE %.1f < %.0f)"
                      % (m["de_debug_zones"], MIN_DE_ZONES))
    return errors


def metrics_line(m):
    return ("Debug dE rojo %.0f (con tinte %.0f) · contorno %.1f:1 sobre los Debug · L* max %.1f · Isak %.1f:1 · "
            "Eco %.1f:1 · Lavanda dE zonas/Isak %.0f · Lavanda %.1f:1 sobre el cielo · (informa) Lavanda-texto HUD dE %.0f"
            % (m["de_debug_red"], m["de_debug_red_tint"], m["cr_outline_debug"], m["max_l"], m["cr_isak"],
               m["cr_eco"], m["de_debug_zones"], m["cr_debug_back"], m["de_debug_hud"]))


# ------------------------------------------------------------------ salida
def gpl_text():
    lines = ["GIMP Palette", "Name: " + TITLE, "Columns: 4",
             "# Variante B «Cielo de servidor» y Debug base Lavanda (#b7a2ff), decididos por el usuario el 2026-11-03;"
             " los hex propios son de desarrollo (se miden en maqueta en el paso 7).",
             "# Generado por tools/palette_mundo6_provisional.py"]
    for name, value, role in COLORS + [DEBUG]:
        r, g, b = hx(value)
        lines.append("# %s: %s" % (name, role))
        lines.append("%3d %3d %3d\t%s" % (r, g, b, name))
    return "\n".join(lines) + "\n"


def palette_section():
    out = {"_notes": "Variante B «Cielo de servidor» (tools/palette_mundo6_provisional.py; no editar a mano): colores "
                     "del Mundo 6 por nombre. La variante y debug_lavanda (#b7a2ff) los decidio el usuario el "
                     "2026-11-03; los demas hex son de desarrollo."}
    for name, value, _role in COLORS + [DEBUG]:
        out[name] = "#" + value
    return out


def new_objects():
    return {
        "_notes": "Catalogo de objetos del Mundo 6 «La Nube» (docs/propuesta-mundo-6.md). Mismo formato que "
                  "data/world1_objects.json. Un nivel del Mundo 6 usa los tipos de los Mundos 1-5 mas los de este "
                  "archivo (tools/level_catalog.py los une en ese orden; gana el del mundo mas alto). Colores: "
                  "seccion palette (la escribe tools/palette_mundo6_provisional.py). Los tipos llegan desde el paso 1.",
        "tile_size": 64,
        "types": {},
    }


def write_objects(data, palette):
    """Escribe la seccion palette sin reformatear el resto del archivo (solo sustituye su bloque)."""
    block = json.dumps({"palette": palette}, ensure_ascii=False, indent="\t")[1:-1].strip("\n")
    text = open(OBJECTS, encoding="utf-8").read() if os.path.exists(OBJECTS) else ""
    new, n = re.subn(r'\t"palette": \{.*?\n\t\}', lambda _m: block, text, count=1, flags=re.S)
    if n != 1:
        data = data or new_objects()
        data["palette"] = palette
        new = json.dumps(data, ensure_ascii=False, indent="\t") + "\n"
    with open(OBJECTS, "w", encoding="utf-8") as fh:
        fh.write(new)


def main(argv):
    check = "--check" in argv
    errors = check_rules()
    data = {}
    if os.path.exists(OBJECTS):
        with open(OBJECTS, encoding="utf-8") as fh:
            data = json.load(fh)
    if check:
        current = open(GPL, encoding="utf-8").read() if os.path.exists(GPL) else ""
        if current != gpl_text():
            errors.append("%s no esta al dia (ejecuta tools/palette_mundo6_provisional.py)" % os.path.relpath(GPL, ROOT))
        if data.get("palette") != palette_section():
            errors.append("la seccion palette de data/world6_objects.json no esta al dia")
        if "--verbose" in argv or errors:
            print(metrics_line(metrics()))
        for e in errors:
            print("ERROR: " + e, file=sys.stderr)
        return 1 if errors else 0
    for e in errors:
        print("AVISO: " + e, file=sys.stderr)
    with open(GPL, "w", encoding="utf-8") as fh:
        fh.write(gpl_text())
    write_objects(data, palette_section())
    print(metrics_line(metrics()))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
