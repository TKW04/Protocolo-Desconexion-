#!/usr/bin/env python3
"""Valida los sprites del Aviso (warning_sign) que escribe tools/gen_warning_sign.py.

Comprueba:
  - existen todos los cuadros esperados (gen_warning_sign.ANIMS) y ningun warning_sign_*.png de mas;
  - cada cuadro mide 96x96, es RGBA con alfa 0/255 y solo usa colores de mundo1.gpl sin debug_cian;
  - la silueta no toca los bordes del lienzo (ningun pixel opaco en la primera o ultima fila/columna);
  - los PNG estan al dia con el generador (mismos pixeles).

Uso (desde la raiz del repo): python3 -I tools/validate_warning_sign.py
  (en este Mac: /usr/bin/python3 tools/validate_warning_sign.py)
Sale con 0 si todo esta bien y con 1 si hay errores.
"""
import os
import re
import site
import sys

sys.path.append(site.getusersitepackages())
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
from PIL import Image  # noqa: E402
import gen_warning_sign as gen  # noqa: E402

ALLOWED = {c[:3] for name, c in gen.P.items() if name != "debug_cian"}


def expected_files():
    return [f"{gen.PREFIX}_{anim}_{i:02d}.png" for anim, n in gen.ANIMS.items() for i in range(n)]


def check_image(name, img, errors):
    if img.size != (gen.FW, gen.FH):
        errors.append(f"{name}: mide {img.size}, se esperaba {(gen.FW, gen.FH)}")
        return
    if img.mode != "RGBA":
        errors.append(f"{name}: modo {img.mode}, se esperaba RGBA")
        img = img.convert("RGBA")
    bad_alpha, bad_color = set(), set()
    for r, g, b, a in img.getdata():
        if a not in (0, 255):
            bad_alpha.add(a)
        elif a == 255 and (r, g, b) not in ALLOWED:
            bad_color.add((r, g, b))
    if bad_alpha:
        errors.append(f"{name}: alfa fuera de 0/255: {sorted(bad_alpha)[:5]}")
    if bad_color:
        errors.append(f"{name}: colores fuera de la paleta (o debug_cian): {sorted(bad_color)[:5]}")
    box = img.getchannel("A").getbbox()
    if box is None:
        errors.append(f"{name}: cuadro vacio")
    elif box[0] == 0 or box[1] == 0 or box[2] == gen.FW or box[3] == gen.FH:
        errors.append(f"{name}: la silueta toca el borde del lienzo {box}")


def main():
    errors = []
    if not os.path.isdir(gen.OUT_DIR):
        print(f"validate_warning_sign: falta {gen.OUT_DIR}")
        return 1
    expected = expected_files()
    present = {f for f in os.listdir(gen.OUT_DIR) if re.fullmatch(gen.PREFIX + r"_.+_\d\d\.png", f)}
    for f in expected:
        if f not in present:
            errors.append(f"falta {f}")
    for f in sorted(present - set(expected)):
        errors.append(f"sobra {f}")
    fresh = gen.outputs()
    for anim, frames in fresh.items():
        for i, want in enumerate(frames):
            name = f"{gen.PREFIX}_{anim}_{i:02d}.png"
            path = os.path.join(gen.OUT_DIR, name)
            if not os.path.exists(path):
                continue
            img = Image.open(path)
            check_image(name, img, errors)
            if img.convert("RGBA").tobytes() != want.tobytes():
                errors.append(f"{name}: no esta al dia con tools/gen_warning_sign.py")
    if errors:
        for e in errors:
            print("ERROR:", e)
        print(f"validate_warning_sign: {len(errors)} errores")
        return 1
    print(f"validate_warning_sign: OK ({len(expected)} cuadros)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
