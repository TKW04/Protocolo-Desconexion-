#!/usr/bin/env python3
"""Generador de niveles por vuelta (paso 3 de docs/propuesta-kernel.md §8, 2026-11-04).

Cada nivel de Kernel es una REMEZCLA de su nivel de Caché (Decision del usuario 2026-11-04):
el JSON completo `data/levels/<base><sufijo>.json` (p. ej. 1-1k.json) se genera desde

- el nivel base `data/levels/<base>.json`,
- el perfil de la vuelta (`data/lap_profiles.json`, clave "2"), que se aplica SOLO al
  contenido del base (velocidades, vidas, temporizadores, compas, scroll, dificultad,
  objetivo, kit de habilidades, aspecto, ids de los desbloqueos), y
- el parche `data/levels/kernel/<id>.patch.json`, que se aplica despues y MANDA
  (lo que añade o cambia va tal cual, sin escalar).

Asi el validador, los bots y tools/build_level.py sirven sin cambios: leen un JSON completo.

Formato del parche (todas las claves son opcionales salvo base):
  {"base": "1-1", "lap": 2,
   "set": {clave de primer nivel: valor},            # sustituye (p. ej. name, target_duration_s)
   "grid": [{"x": col, "y": fila, "rows": ["..."]}], # sobrescribe caracteres del grid
   "remove": ["id", ...],                            # enemies[].id, objects[].params.id, secrets[].id,
                                                     # checkpoints[].id (error si no existe); un objeto
                                                     # sin id, por posicion: "tipo@x,y" (receiver@56,9)
   "set_params": {"id": {"param": valor | null}},    # null borra el param
   "add_enemies": [...], "add_objects": [...], "add_secrets": [...], "add_checkpoints": [...],
   "world_rules_skip": ["id", ...],                  # enemigos sin las world_enemy_rules del perfil
   "scroll_rule": {...},                             # sustituye la regla de scroll del mundo
                                                     # (world_scroll_rules del perfil) en este nivel
   "set_path": {"clave/subclave/indice": valor}}      # sustituye un valor anidado ya existente
                                                     # (p. ej. "scroll/reverses/0/trigger"; tanda K3),
                                                     # despues del perfil: el resto de la seccion
                                                     # conserva lo que el perfil escalo

Uso:
  python3 tools/build_lap_level.py                  # genera todos los parches de data/levels/kernel/
  python3 tools/build_lap_level.py <parche>...      # solo esos
  python3 tools/build_lap_level.py --check          # comprueba que los JSON generados estan al dia
  python3 tools/build_lap_level.py --base 1-1 --out <archivo.json>  # parche vacio (pruebas)

Codigos: 0 bien, 1 desfase (--check) o error del parche, 2 uso.
"""
import argparse
import copy
import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATCH_DIR = os.path.join("data", "levels", "kernel")
PATCH_SUFFIX = ".patch.json"
GENERATED_NOTE = ("GENERADO por tools/build_lap_level.py (paso 3 de docs/propuesta-kernel.md) desde %s + %s "
                  "y el perfil de la vuelta %d de data/lap_profiles.json. NO editar a mano: cambia el parche y "
                  "vuelve a generar.")


class PatchError(ValueError):
    pass


def _load(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def load_profile(lap, root=ROOT):
    profiles = _load(os.path.join(root, "data", "lap_profiles.json"))
    if str(lap) not in profiles:
        raise PatchError("data/lap_profiles.json no tiene perfil para la vuelta %d" % lap)
    return profiles[str(lap)]


def _round(value, like):
    if isinstance(like, int) and not isinstance(like, bool):
        return int(round(value))
    return round(float(value), 3)


def _enemy_defaults(root, kind):
    path = os.path.join(root, "data", "enemies", "%s.json" % kind)
    return _load(path) if os.path.exists(path) else {}


def _clamp(value, spec):
    if isinstance(spec, dict):
        if "min" in spec:
            value = max(value, spec["min"])
        if "max" in spec:
            value = min(value, spec["max"])
    return value


def _scaled(value, factor, floor):
    """value * factor sin bajar de `floor` ni de value si value ya estaba por debajo (el suelo nunca
    sube un valor: solo frena la bajada)."""
    out = value * factor
    if floor is not None and factor < 1.0:
        out = max(out, min(value, floor))
    return out


def _set_params(params, rule, ranges):
    """set {param: valor} de una regla (2026-11-05): valor fijo, acotado a level_params si es un numero."""
    for key, value in sorted(rule.get("set", {}).items()):
        if isinstance(value, (int, float)) and not isinstance(value, bool):
            value = _clamp(value, ranges.get(key))
        params[key] = copy.deepcopy(value)


def _merge_rules(common, world):
    """{tipo: regla} de "*" con las del mundo encima: por tipo se mezclan set y scale (el mundo gana)."""
    out = copy.deepcopy(common)
    for kind, rule in world.items():
        merged = out.setdefault(kind, {})
        for key, value in rule.items():
            if isinstance(value, dict) and isinstance(merged.get(key), dict):
                merged[key] = dict(merged[key], **value)
            else:
                merged[key] = copy.deepcopy(value)
    return out


def apply_world_rules(level, profile, root=ROOT):
    """world_enemy_rules del perfil (2026-11-05, Kernel M1 tras la prueba del usuario): reglas por mundo que se
    aplican DESPUES del parche a TODOS los enemigos del nivel (base y añadidos) de ese mundo ("*": de todos): set {param: valor} y
    scale {param: factor} (sobre el valor que ya tenga la instancia o el del tipo). Las arenas no cambian. Asi las
    reglas nuevas del M1 no tocan los niveles de Kernel de los Mundos 2-6."""
    by_world = profile.get("world_enemy_rules") or {}
    # "*": todos los mundos (p. ej. el zarpazo del Ladron de likes); la regla del mundo se SUMA a la de "*" por
    # tipo (set y scale se mezclan; el mundo gana en el mismo param).
    rules = _merge_rules(by_world.get("*", {}), by_world.get(str(level.get("world")), {}))
    if level.get("kind") == "boss":
        level.pop("_world_rules_skip", None)
        return level
    # world_object_rules (2026-11-10, Kernel del Mundo 2): lo mismo para los objetos (p. ej. la persecucion de
    # los clones de clone_zone), con los defaults y level_params del catalogo.
    by_world_obj = profile.get("world_object_rules") or {}
    obj_rules = _merge_rules(by_world_obj.get("*", {}), by_world_obj.get(str(level.get("world")), {}))
    if obj_rules:
        catalog = _object_catalog(root)
        for obj in level.get("objects", []):
            rule = obj_rules.get(obj.get("type"))
            if not rule:
                continue
            defaults, ranges = catalog.get(obj["type"], ({}, {}))
            params = obj.setdefault("params", {})
            _set_params(params, rule, ranges)
            _scale_params(params, {"scale": rule.get("scale", {})}, defaults, ranges)
    if not rules:
        level.pop("_world_rules_skip", None)
        return level
    skip = set(level.pop("_world_rules_skip", []))
    for enemy in level.get("enemies", []):
        rule = rules.get(enemy.get("type"))
        if not rule or enemy.get("id") in skip:
            continue
        defaults = _enemy_defaults(root, enemy["type"])
        when = rule.get("when") or {}
        # when {param: [valores]} (2026-11-10): la regla solo vale para las instancias con ese valor (el de la
        # instancia o el del tipo), p. ej. las Copias de Feed del M2 solo para los videos de ola y de cuenta.
        if any((enemy.get("params") or {}).get(key, defaults.get(key)) not in values for key, values in when.items()):
            continue
        ranges = defaults.get("level_params") or {}
        params = enemy.setdefault("params", {})
        _set_params(params, rule, ranges)
        _scale_params(params, {"scale": rule.get("scale", {})}, defaults, ranges)
        if not params:
            del enemy["params"]
    return level


def _scale_params(params, rule, defaults, ranges):
    """Aplica scale / scale_list / scale_nested de `rule` a `params` (en sitio). floor {param: v}
    (o {param: {clave: v}} en scale_nested): una bajada no pasa de v (regla del validador, p. ej.
    «encendida >= aviso + 0,25 s»); ranges (level_params) acota el resultado. defaults {param: v} de la
    regla (tanda K6): el valor del que se parte si la instancia no lo tiene y el catalogo no lo da en
    defaults (p. ej. count_s de la cuenta regresiva, que vive en la seccion del tipo)."""
    defaults = dict(defaults)
    defaults.update(rule.get("defaults", {}))
    floor = rule.get("floor", {})
    for key, factor in sorted(rule.get("scale", {}).items()):
        base = params.get(key, defaults.get(key))
        if isinstance(base, bool) or not isinstance(base, (int, float)):
            continue
        params[key] = _round(_clamp(_scaled(base, factor, floor.get(key)), ranges.get(key)), base)
    for key, factor in sorted(rule.get("scale_list", {}).items()):
        values = params.get(key, defaults.get(key))
        if isinstance(values, list):
            params[key] = [_round(_scaled(v, factor, floor.get(key)), v)
                           if isinstance(v, (int, float)) and not isinstance(v, bool) else v for v in values]
    for key, inner in sorted(rule.get("scale_nested", {}).items()):
        items = params.get(key, defaults.get(key))
        if not isinstance(items, list):
            continue
        out = []
        for item in items:
            item = copy.deepcopy(item)
            if isinstance(item, dict):
                for sub, factor in sorted(inner.items()):
                    if isinstance(item.get(sub), (int, float)) and not isinstance(item.get(sub), bool):
                        sub_floor = (floor.get(key) or {}).get(sub)
                        item[sub] = _round(_scaled(item[sub], factor, sub_floor), item[sub])
            out.append(item)
        params[key] = out


def _lap_ids(root, lap):
    """{id de Caché: id de la vuelta} de las filas de data/hub.json con base_level en esa vuelta."""
    out = {}
    hub = _load(os.path.join(root, "data", "hub.json"))
    for world in hub.get("worlds", []):
        for level in world.get("levels", []):
            if lap in level.get("laps", []) and level.get("base_level"):
                out[str(level["base_level"])] = str(level["id"])
    return out


def _object_catalog(root):
    """{tipo: (defaults, level_params)} de todos los catalogos (data/world<N>_objects.json)."""
    out = {}
    for path in sorted(glob.glob(os.path.join(root, "data", "world*_objects.json"))):
        for kind, entry in _load(path).get("types", {}).items():
            if isinstance(entry, dict):
                out[kind] = (entry.get("defaults", {}), entry.get("level_params") or {})
    return out


def glitch_text(text, char="▒"):
    """El texto con una letra cambiada por `char` (sign_glitch del perfil; paso 5 de
    docs/propuesta-kernel.md): la letra mas cercana al centro (sin tocar espacios ni signos)."""
    if not text:
        return text
    middle = len(text) // 2
    for offset in range(len(text)):
        for i in (middle - offset, middle + offset):
            if 0 <= i < len(text) and text[i].isalpha():
                return text[:i] + char + text[i + 1:]
    return text


def apply_profile(base, profile, lap, root=ROOT):
    """Nivel base con el perfil de la vuelta aplicado (sin parche)."""
    level = copy.deepcopy(base)
    base_id = str(base["id"])
    level["id"] = base_id + str(profile.get("id_suffix", "k"))
    level["base_level"] = base_id
    level["lap"] = lap
    if profile.get("lap_look"):
        level["lap_look"] = profile["lap_look"]
    for key in ("hazard_damage_scale", "fall_sync_damage"):
        # Borde del scroll y caidas (2026-11-10, Kernel del Mundo 2, en todo Kernel): lo aplica el juego
        # (GameState.apply_hazard_damage y LevelRunner al reaparecer tras una caida).
        if profile.get(key) is not None:
            level[key] = float(profile[key])
    if profile.get("enemy_damage_scale") is not None:
        # Dano de enemigos, jefes y lo que lanzan (2026-11-05): lo aplica el juego
        # (GameState.apply_enemy_damage) con el enemy_damage_scale del nivel, tambien en las arenas.
        level["enemy_damage_scale"] = float(profile["enemy_damage_scale"])
    if level.get("kind") == "boss":
        # Arena de jefe (docs/propuesta-kernel.md §5.1): la misma arena con lap 2; los numeros de Kernel son la
        # tabla laps.2 del jefe (data/bosses/*.json, ya validada), asi que el perfil no toca su contenido.
        ids = _lap_ids(root, lap)
        for unlock in level.get("unlocks", []):
            if unlock.get("type") == "level" and str(unlock.get("id")) in ids:
                unlock["id"] = ids[str(unlock["id"])]
        return level
    if isinstance(level.get("difficulty"), int):
        level["difficulty"] = min(int(profile.get("difficulty_max", 5)),
                                  level["difficulty"] + int(profile.get("difficulty_add", 0)))
    if isinstance(level.get("target_duration_s"), (int, float)):
        level["target_duration_s"] = int(round(level["target_duration_s"] * float(profile.get("target_duration_scale", 1.0))))
    if profile.get("abilities_available") is not None:
        level["abilities_available"] = dict(profile["abilities_available"])
    remove_types = set(profile.get("remove_types", []))
    level["objects"] = [o for o in level.get("objects", []) if o.get("type") not in remove_types]
    for enemy in level.get("enemies", []):
        rule = profile.get("enemy_rules", {}).get(enemy.get("type"))
        if not rule:
            continue
        defaults = _enemy_defaults(root, enemy["type"])
        ranges = defaults.get("level_params") or {}
        params = enemy.setdefault("params", {})
        _scale_params(params, rule, defaults, ranges)
        _set_params(params, rule, ranges)
        add = rule.get("health_add")
        if add:
            health = params.get("health", defaults.get("health"))
            if isinstance(health, (int, float)) and health >= add.get("min", 0):
                params["health"] = _round(_clamp(health + add.get("add", 0), ranges.get("health")), health)
        if not params:
            del enemy["params"]
    catalog = _object_catalog(root)
    for obj in level.get("objects", []):
        rule = profile.get("object_rules", {}).get(obj.get("type"))
        if rule:
            defaults, ranges = catalog.get(obj["type"], ({}, {}))
            _scale_params(obj.setdefault("params", {}), rule, defaults, ranges)
    scroll = level.get("scroll")
    factor = float(profile.get("scroll_speed_scale", 1.0))
    if isinstance(scroll, dict) and factor != 1.0:
        if isinstance(scroll.get("default_speed_tiles_s"), (int, float)):
            scroll["default_speed_tiles_s"] = _round(scroll["default_speed_tiles_s"] * factor, 0.0)
        for stage in scroll.get("stages", []):
            if isinstance(stage.get("speed_tiles_s"), (int, float)):
                stage["speed_tiles_s"] = _round(stage["speed_tiles_s"] * factor, 0.0)
    wrule = (profile.get("world_scroll_rules") or {}).get(str(level.get("world")))
    if isinstance(scroll, dict) and wrule:
        apply_scroll_rule(scroll, wrule)
    glitch = profile.get("sign_glitch") or {}
    for obj in level.get("objects", []):
        for field in glitch.get("fields", {}).get(obj.get("type"), []):
            params = obj.get("params") or {}
            if isinstance(params.get(field), str):
                params[field] = glitch_text(params[field], str(glitch.get("char", "▒")))
    ids = _lap_ids(root, lap)
    for unlock in level.get("unlocks", []):
        if unlock.get("type") == "level" and str(unlock.get("id")) in ids:
            unlock["id"] = ids[str(unlock["id"])]
    return level


def apply_scroll_rule(scroll, rule):
    """world_scroll_rules del perfil (2026-11-10, Kernel del Mundo 2: «que nunca pause» y «moverse rapido»), sobre
    el scroll ya escalado por scroll_speed_scale: speed_scale (x las velocidades de default y stages),
    min_speed_tiles_s (ningun tramo por debajo: sin tramos lentos), reverse_speed_scale (x la velocidad de las
    inversiones) y respawn_only_stops (las paradas no paran al cruzarlas: solo colocan el scroll al reaparecer
    tras morir; ScrollCamera / tools/scroll_model.py). El parche puede sustituirla con scroll_rule y afinar una
    parada con set_path (scroll/stops/<i>/respawn_only)."""
    factor = float(rule.get("speed_scale", 1.0))
    floor = rule.get("min_speed_tiles_s")

    def speed(value):
        out = value * factor
        if floor is not None:
            out = max(out, float(floor))
        return _round(out, 0.0)

    if isinstance(scroll.get("default_speed_tiles_s"), (int, float)):
        scroll["default_speed_tiles_s"] = speed(scroll["default_speed_tiles_s"])
    for stage in scroll.get("stages", []):
        if isinstance(stage.get("speed_tiles_s"), (int, float)):
            stage["speed_tiles_s"] = speed(stage["speed_tiles_s"])
    rev_factor = float(rule.get("reverse_speed_scale", 1.0))
    for rev in scroll.get("reverses", []):
        if isinstance(rev.get("speed_tiles_s"), (int, float)) and rev_factor != 1.0:
            rev["speed_tiles_s"] = _round(rev["speed_tiles_s"] * rev_factor, 0.0)
    if rule.get("respawn_only_stops"):
        for stop in scroll.get("stops", []):
            stop["respawn_only"] = True


def _find(level, entry_id):
    """Por id, o por posicion «tipo@x,y» (objetos del base sin id, p. ej. receiver@56,9)."""
    if "@" in entry_id:
        kind, _, where = entry_id.partition("@")
        try:
            x, y = (int(v) for v in where.split(","))
        except ValueError:
            return None
        for key in ("objects", "enemies"):
            for i, item in enumerate(level.get(key, [])):
                if item.get("type") == kind and item.get("x") == x and item.get("y") == y:
                    return key, i, item
        return None
    for key in ("enemies", "secrets", "checkpoints"):
        for i, item in enumerate(level.get(key, [])):
            if item.get("id") == entry_id:
                return key, i, item
    for i, item in enumerate(level.get("objects", [])):
        if (item.get("params") or {}).get("id") == entry_id:
            return "objects", i, item
    return None


def apply_patch(level, patch):
    """Aplica el parche (manda sobre el perfil). Lanza PatchError si algo no cuadra."""
    level = copy.deepcopy(level)
    for entry_id in patch.get("remove", []):
        found = _find(level, entry_id)
        if found is None:
            raise PatchError("remove: no existe '%s' en el nivel base" % entry_id)
        key, index, _ = found
        del level[key][index]
    for entry_id, changes in sorted(patch.get("set_params", {}).items()):
        found = _find(level, entry_id)
        if found is None:
            raise PatchError("set_params: no existe '%s'" % entry_id)
        params = found[2].setdefault("params", {})
        for key, value in changes.items():
            if value is None:
                params.pop(key, None)
            else:
                params[key] = value
    grid = level.get("grid", [])
    for block in patch.get("grid", []):
        x, y = int(block["x"]), int(block["y"])
        for dy, row in enumerate(block.get("rows", [])):
            r = y + dy
            if r < 0 or r >= len(grid) or x < 0 or x + len(row) > len(grid[r]):
                raise PatchError("grid: el bloque (%d, %d) se sale del nivel" % (x, y))
            grid[r] = grid[r][:x] + row + grid[r][x + len(row):]
    for key in ("enemies", "objects", "secrets", "checkpoints"):
        level.setdefault(key, []).extend(copy.deepcopy(patch.get("add_" + key, [])))
    for key, value in patch.get("set", {}).items():
        level[key] = copy.deepcopy(value)
    for path, value in sorted(patch.get("set_path", {}).items()):
        _set_path(level, path, value)
    if patch.get("world_rules_skip"):
        # Enemigos (por id) a los que no se aplican las world_enemy_rules del perfil (2026-11-10): el parche manda.
        level["_world_rules_skip"] = list(patch["world_rules_skip"])
    return level


def _set_path(level, path, value):
    """set_path del parche: "a/b/0/c" -> level["a"]["b"][0]["c"] = valor (la ruta tiene que existir)."""
    parts = path.split("/")
    node = level
    for depth, part in enumerate(parts):
        last = depth == len(parts) - 1
        if isinstance(node, list):
            if not part.isdigit() or int(part) >= len(node):
                raise PatchError("set_path: '%s' no existe en el nivel" % path)
            key = int(part)
        elif isinstance(node, dict):
            if part not in node:
                raise PatchError("set_path: '%s' no existe en el nivel" % path)
            key = part
        else:
            raise PatchError("set_path: '%s' no existe en el nivel" % path)
        if last:
            node[key] = copy.deepcopy(value)
        else:
            node = node[key]


def generate(base, patch, root=ROOT, patch_name="parche vacio"):
    lap = int(patch.get("lap", 2))
    profile = load_profile(lap, root)
    if isinstance(patch.get("scroll_rule"), dict):
        profile = copy.deepcopy(profile)
        profile.setdefault("world_scroll_rules", {})[str(base.get("world"))] = patch["scroll_rule"]
    level = apply_world_rules(apply_patch(apply_profile(base, profile, lap, root), patch), profile, root)
    note = GENERATED_NOTE % ("data/levels/%s.json" % base["id"], patch_name, lap)
    level["_notes"] = note + (" Notas del parche: " + patch["_notes"] if patch.get("_notes") else "")
    return _ordered(level)


def _ordered(level):
    """_notes, id, base_level y lap primero; el resto en el orden del base."""
    out = {}
    for key in ("_notes", "id", "name", "base_level", "lap", "lap_look", "enemy_damage_scale", "hazard_damage_scale",
                "fall_sync_damage"):
        if key in level:
            out[key] = level[key]
    for key, value in level.items():
        out.setdefault(key, value)
    return out


def dumps(level):
    return json.dumps(level, ensure_ascii=False, indent="\t") + "\n"


def output_path(root, base, profile_suffix):
    return os.path.join(root, "data", "levels", "%s%s.json" % (base, profile_suffix))


def build_from_patch(patch_path, root=ROOT):
    """(ruta de salida, texto generado) del parche."""
    patch = _load(patch_path)
    if not isinstance(patch.get("base"), str):
        raise PatchError("%s: falta base" % patch_path)
    base = _load(os.path.join(root, "data", "levels", "%s.json" % patch["base"]))
    lap = int(patch.get("lap", 2))
    profile = load_profile(lap, root)
    out = output_path(root, patch["base"], profile.get("id_suffix", "k"))
    expected = os.path.basename(out)[:-len(".json")] + PATCH_SUFFIX
    if os.path.basename(patch_path) != expected:
        raise PatchError("%s: el parche de %s debe llamarse %s" % (patch_path, patch["base"], expected))
    rel = os.path.relpath(patch_path, root)
    return out, dumps(generate(base, patch, root, rel))


def patches(root=ROOT):
    return sorted(glob.glob(os.path.join(root, PATCH_DIR, "*" + PATCH_SUFFIX)))


def main(argv):
    parser = argparse.ArgumentParser(description="Genera los niveles de Kernel desde Caché + parche + perfil.")
    parser.add_argument("patches", nargs="*", help="parches (por defecto, todos los de data/levels/kernel/)")
    parser.add_argument("--check", action="store_true", help="falla si algun JSON generado no esta al dia")
    parser.add_argument("--base", default=None, help="genera con un parche vacio desde este nivel (pruebas)")
    parser.add_argument("--lap", type=int, default=2, help="vuelta del parche vacio (--base)")
    parser.add_argument("--out", default=None, help="salida de --base (por defecto, la salida estandar)")
    parser.add_argument("--root", default=ROOT, help=argparse.SUPPRESS)
    args = parser.parse_args(argv[1:])
    root = args.root
    if args.base:
        try:
            base = _load(os.path.join(root, "data", "levels", "%s.json" % args.base))
            text = dumps(generate(base, {"base": args.base, "lap": args.lap}, root))
        except (OSError, ValueError) as exc:
            print("build_lap_level: %s" % exc, file=sys.stderr)
            return 1
        if args.out:
            with open(args.out, "w", encoding="utf-8") as handle:
                handle.write(text)
        else:
            sys.stdout.write(text)
        return 0
    paths = args.patches or patches(root)
    if not paths:
        print("build_lap_level: sin parches en %s" % PATCH_DIR)
        return 0
    failed = False
    for path in paths:
        try:
            out, text = build_from_patch(path, root)
        except (OSError, ValueError) as exc:
            print("build_lap_level: %s" % exc, file=sys.stderr)
            failed = True
            continue
        current = open(out, encoding="utf-8").read() if os.path.exists(out) else None
        rel = os.path.relpath(out, root)
        if args.check:
            if current != text:
                print("%s: desfasado respecto a %s (ejecuta tools/build_lap_level.py)" % (rel, os.path.relpath(path, root)))
                failed = True
            continue
        if current != text:
            with open(out, "w", encoding="utf-8") as handle:
                handle.write(text)
            print("generado %s" % rel)
        else:
            print("al dia %s" % rel)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
