"""Paso 6 de docs/propuesta-mundo-6.md §10.1 y §11 (2026-11-03): el validador modela el Mundo 6 «La Nube»
(tools/world6_model.py y la banda de tools/scroll_model.py): interruptor Modo Avion y nodos de sesion, nodos de
servidor, copias optimizadas, zonas remix, fotos de la galeria y la camara por secciones. Las salas de los pasos 2-5
validan con su camino exportado y los negativos sinteticos fallan como deben.
Uso: python3 -I tests/test_world6_validator.py
"""

import copy
import json
import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import validate_level  # noqa: E402
import world6_model  # noqa: E402

LEVELS = os.path.join(ROOT, "data", "levels")
ROOMS = ("nodos_test", "copias_test", "galeria_test", "secciones_test")
_CACHE = {}


def load(name):
    with open(os.path.join(LEVELS, name + ".json"), encoding="utf-8") as handle:
        return json.load(handle)


def run(level, export=None, schema=True, memories=None):
    return validate_level.validate(level, ROOT, export=export, check_schema=schema, memories=memories)


def room(name):
    if name not in _CACHE:
        export = []
        _CACHE[name] = (run(load(name), export=export), export)
    return _CACHE[name]


def messages(result):
    return [e["message"] for e in result["errors"]]


def obj(level, obj_id):
    return next(o for o in level["objects"] if (o.get("params") or {}).get("id") == obj_id)


def actions(export):
    return [s["action"] for s in export[0]["steps"]]


class RoomsTest(unittest.TestCase):
    def test_rooms_validate(self):
        for name in ROOMS:
            result, export = room(name)
            self.assertTrue(result["ok"], "%s: %s" % (name, messages(result)))
            self.assertTrue(export, "%s exporta su camino" % name)

    def test_nodes_room_path(self):
        result, export = room("nodos_test")
        acts = actions(export)
        self.assertEqual(acts.count("disconnect_node"), 2, "Los dos nodos de servidor")
        self.assertIn("airplane", acts)
        self.assertIn("close_session", acts)
        self.assertLess(acts.index("airplane"), acts.index("close_session"), "Interruptor antes de la sesion")
        steps = export[0]["steps"]
        large = next(s for s in steps if s["action"] == "disconnect_node" and s.get("cap"))
        self.assertEqual(large["hits"], 3)
        times = result["world6"]["session_times"]
        self.assertEqual(len(times), 1)
        self.assertGreaterEqual(times[0]["left_s"], 1.5, "Queda margen de zona al cerrar la sesion")
        session = result["world6"]["sessions"][0]
        self.assertGreaterEqual(session["distance_tiles"], 3.0)

    def test_gallery_photos_lit_on_path(self):
        result, _ = room("galeria_test")
        self.assertTrue(all(p["lit"] for p in result["world6"]["photos"]))

    def test_copies_inside_their_zones(self):
        result, _ = room("copias_test")
        self.assertEqual(result["world6"]["remix"]["outside"], [])
        self.assertEqual(len(result["world6"]["copies"]), 5)

    def test_sections_scroll_only_in_its_band(self):
        result, export = room("secciones_test")
        info = result["plan"]["scroll"] if "plan" in result and "scroll" in result["plan"] else None
        self.assertTrue(any(s["action"] == "wait_scroll" for s in export[0]["steps"]), "Esperas del scroll en la banda")
        self.assertIsNotNone(info, "El plan pasa por el scroll de la banda")
        self.assertGreaterEqual(info["margin_min_tiles"], info["required_tiles"])


class LowerTest(unittest.TestCase):
    def test_optimized_copy_is_faster(self):
        level = load("copias_test")
        out = world6_model.lower(level, {"types": {}}, None, ROOT)
        bubble = next(e for e in out["enemies"] if e["id"] == "copia_notificacion")
        with open(os.path.join(ROOT, "data", "enemies", "alert_bubble.json"), encoding="utf-8") as h:
            base = json.load(h)["patrol_speed_px_s"]
        # 2026-11-04 (ajustes del Mundo 6): cada copia con su escala y sus params (vida y movimientos propios).
        self.assertAlmostEqual(bubble["params"]["patrol_speed_px_s"], base * 1.6)
        self.assertEqual(bubble["params"]["health"], 4, "La Copia de Notificacion aguanta mas de 2 disparos")
        self.assertGreater(bubble["params"]["copy_burst_every_s"], 0.0, "Aceleron")
        vitrina = next(e for e in out["enemies"] if e["id"] == "copia_vitrina")
        with open(os.path.join(ROOT, "data", "enemies", "influencer_bot.json"), encoding="utf-8") as h:
            cooldown = json.load(h)["cooldown_s"]
        self.assertAlmostEqual(vitrina["params"]["cooldown_s"], cooldown / 1.5)
        self.assertTrue(vitrina["params"]["copy_double_flash"])
        feed = next(e for e in out["enemies"] if e["id"] == "copia_feed")
        self.assertEqual(feed["params"]["ray_count"], 3, "La Copia de Feed lanza 3 rayos a la vez")
        for e in out["enemies"]:
            self.assertGreaterEqual(e["params"]["health"], 3, "%s: mas vida que el original" % e["id"])

    def test_feed_copy_rays_in_the_plan(self):
        """Los rayos de mas de la Copia de Feed estan en el modelo de amenazas (level_plan.ray_offsets)."""
        import level_plan  # noqa: E402
        self.assertEqual(level_plan.ray_offsets(1, 2), (0,))
        self.assertEqual(level_plan.ray_offsets(3, 2), (0, -2, 2))
        self.assertEqual(level_plan.ray_offsets(2, 3), (0, -3))

    def test_level_without_world6_is_unchanged(self):
        level = load("tower_test")
        self.assertIs(world6_model.lower(level, {"types": {}}, None, ROOT), level)


class NegativesTest(unittest.TestCase):
    def tearDown(self):
        world6_model.CONFIG_OVERRIDES.clear()

    def test_session_node_does_not_fall_to_a_pulse(self):
        level = load("nodos_test")
        level["objects"] = [o for o in level["objects"] if o["type"] != "airplane_switch"]
        result = run(level, schema=False)
        self.assertFalse(result["ok"])
        self.assertTrue(any("ningun gesto lo cierra" in m for m in messages(result)), messages(result))
        self.assertTrue(any("no hay camino" in m for m in messages(result)), "El pulso no lo abre")

    def test_session_node_out_of_switch_radius(self):
        level = load("nodos_test")
        obj(level, "modo_avion_1")["x"] = 15
        result = run(level, schema=False)
        self.assertFalse(result["ok"])
        self.assertTrue(any("fuera del radio de su interruptor" in m for m in messages(result)), messages(result))

    def test_switch_too_close_to_its_node(self):
        level = load("nodos_test")
        obj(level, "modo_avion_1")["x"] = 19
        result = run(level, schema=False)
        self.assertTrue(any("el pulso que lo enciende renovaria la sesion" in m for m in messages(result)),
                        messages(result))

    def test_zone_without_a_safe_cell(self):
        level = load("nodos_test")
        # Pinchos en todo el suelo de la zona (columnas 14-25 de la fila 9), tambien bajo el pedestal, y el nodo mas
        # alto (filas 5-9): encima de el ya se esta fuera del radio.
        row = list(level["grid"][9])
        for c in range(14, 26):
            if c != 21:
                row[c] = "^"
        level["grid"][9] = "".join(row)
        node = obj(level, "sesion_1")
        node["y"] = 5
        node.setdefault("params", {})["height_tiles"] = 5
        result = run(level, schema=False)
        self.assertTrue(any("sin ninguna celda segura" in m for m in messages(result)), messages(result))

    def test_optimized_copy_without_visual_warning(self):
        with open(os.path.join(ROOT, "data", "world6_objects.json"), encoding="utf-8") as h:
            opt = json.load(h)["optimized"]
        bad = copy.deepcopy(opt)
        bad["types"]["ghost"]["warn_states"] = []
        world6_model.CONFIG_OVERRIDES["optimized"] = bad
        result = run(load("copias_test"), schema=False)
        self.assertTrue(any("copia_chat sin aviso visual" in m for m in messages(result)), messages(result))
        bad = copy.deepcopy(opt)
        bad["min_warn_frames"] = 4
        world6_model.CONFIG_OVERRIDES["optimized"] = bad
        result = run(load("copias_test"), schema=False)
        self.assertTrue(any("sin aviso visual" in m for m in messages(result)), messages(result))

    def test_piece_outside_its_remix_zone(self):
        level = load("copias_test")
        level["objects"] = [o for o in level["objects"] if (o.get("params") or {}).get("id") != "remix_m3"]
        result = run(level, schema=False)
        self.assertTrue(any("copia_vitrina es del Mundo 3 y esta fuera" in m for m in messages(result)),
                        messages(result))
        level = load("copias_test")
        obj(level, "remix_m2")["params"]["world"] = 4
        result = run(level, schema=False)
        self.assertTrue(any("copia_feed es del Mundo 2" in m for m in messages(result)), messages(result))

    def test_unlit_photo_on_the_path(self):
        # Con una sola apagada el hueco (3 tiles) aun se salta; con dos seguidas (6 tiles), no.
        memories = [m for m in world6_model.DEFAULT_MEMORIES if m not in ("boss_w3_l1", "boss_w4_l1")]
        result = run(load("galeria_test"), memories=memories)
        self.assertFalse(result["ok"])
        self.assertTrue(any("foto_3 apagada" in m for m in messages(result)), messages(result))
        self.assertTrue(any("foto_4 apagada" in m for m in messages(result)), messages(result))

    def test_zone_closes_before_the_session(self):
        with open(os.path.join(ROOT, "data", "world6_objects.json"), encoding="utf-8") as h:
            sw = json.load(h)["airplane_switch"]
        world6_model.CONFIG_OVERRIDES["airplane_switch"] = dict(sw, active_s=3.5)
        result = run(load("nodos_test"), schema=False)
        self.assertTrue(any("se cierra antes" in m for m in messages(result)), messages(result))

    def test_server_pulse_only_from_outside_its_wave(self):
        """2026-11-04 (ajustes del 6-1): el plan no pulsa un nodo de servidor desde dentro de su onda. Con la onda de
        2 tiles de antes el pulso de 96 px no llega desde fuera: el nodo normal se desconecta a golpes al suelo; con la
        de 1 tile, a pulsos, y siempre con el cuerpo de Isak fuera de la onda."""
        with open(os.path.join(ROOT, "data", "world6_objects.json"), encoding="utf-8") as h:
            sn = json.load(h)["server_node"]
        self.assertEqual(sn["wave_tiles"], 1)
        _, export = room("nodos_test")
        step = next(s for s in export[0]["steps"] if s["action"] == "disconnect_node" and not s.get("cap"))
        self.assertEqual(step["with"], "pulse")
        node_x0 = 8 * 64.0
        x = float(step.get("x_px", step["shot"]["x"] if isinstance(step.get("shot"), dict) else 0.0))
        self.assertTrue(x + 16.0 <= node_x0 - 64.0 or x - 16.0 >= node_x0 + 64.0 + 64.0,
                        "Pulsa con el cuerpo fuera de la onda (x %.1f)" % x)
        world6_model.CONFIG_OVERRIDES["server_node"] = dict(sn, wave_tiles=2)
        export = []
        run(load("nodos_test"), export=export, schema=False)
        hows = [s["with"] for s in export[0]["steps"] if s["action"] == "disconnect_node" and not s.get("cap")] \
            if export else []
        self.assertNotIn("pulse", hows, "Con la onda de 2 tiles el pulso base no llega desde fuera")


class FeedCopyGatesTest(unittest.TestCase):
    """Paso 12b: el tramo expuesto a una Copia de Feed se rehace sin perder los pasos de las puertas."""

    def test_gate_steps_survive_the_timed_stretch(self):
        level = load("nodos_test")
        # Copia de Feed (rayo) en una zona remix del Mundo 2 que ve todo el pasillo de los nodos.
        level["enemies"] = [{"id": "copia_feed", "type": "autoplay_video", "x": 16, "y": 6,
                             "params": {"clip": "ray", "facing": -1, "ray_tiles": 5, "pre_trigger_tiles": 3,
                                        "optimized": True}}]
        grid = [list(row) for row in level["grid"]]
        grid[6][16] = "E"
        level["grid"] = ["".join(row) for row in grid]
        level["objects"].append({"type": "remix_zone", "x": 13, "y": 1,
                                 "params": {"id": "remix_m2", "zone": [13, 1, 12, 9], "world": 2}})
        export = []
        result = run(level, export=export)
        self.assertTrue(result["ok"], messages(result))
        crossings = result["plan"]["banners"]
        self.assertTrue(any("copia_feed" in c.get("feed", []) for c in crossings), "Hay tramo con tiempo")
        acts = actions(export)
        self.assertEqual(acts.count("disconnect_node"), 2, "Los dos nodos se desconectan: %s" % acts)
        self.assertIn("airplane", acts)
        self.assertIn("close_session", acts)
        self.assertLess(acts.index("airplane"), acts.index("close_session"))
        # Cada puerta se hace donde el camino deja a Isak (el movimiento anterior acaba en su celda).
        steps = export[0]["steps"]
        for k, st in enumerate(steps):
            if st["action"] in world6_model.ACTIONS:
                prev = next(s for s in reversed(steps[:k]) if "to" in s)
                self.assertEqual(prev["to"]["cell"], st["at"]["cell"], "%s en su celda" % st["action"])


class VitrineAimTest(unittest.TestCase):
    """Mira y laser de la Copia de Vitrina (2026-11-04, pedido del usuario; tools/world3_model.py): tras el doble
    flash, si vio a Isak, la mira se fija y el laser le da si el camino sigue dentro (con AIM_MARGIN_PX de holgura);
    el plan la aturde antes con el pulso o es un error."""

    def tearDown(self):
        world6_model.CONFIG_OVERRIDES.clear()

    @staticmethod
    def vitrina(result):
        return next(e for e in result["world3"]["enemies"] if e["kind"] == "influencer_bot")

    def test_aim_is_in_the_plan_and_the_path_is_not_hit(self):
        result, _ = room("copias_test")
        info = self.vitrina(result)
        self.assertIn("aims", info, "La copia apunta en el modelo")
        self.assertFalse([a for a in info["aims"] if a["result"] == "hit"])

    def test_double_flash_is_modelled(self):
        for name in ("copias_test",):
            info = self.vitrina(room(name)[0])
            if info["flashes"] or info["covered"]:
                self.assertGreaterEqual(info["charges"], 2, "Dos cargas seguidas")

    def test_reticle_that_cannot_be_dodged_needs_a_pulse(self):
        import world3_model  # noqa: E402
        with open(os.path.join(ROOT, "data", "world6_objects.json"), encoding="utf-8") as h:
            opt = json.load(h)["optimized"]
        bad = copy.deepcopy(opt)
        bad["types"]["influencer_bot"]["params"]["copy_aim_radius_px"] = 4000.0
        world6_model.CONFIG_OVERRIDES["optimized"] = bad
        result = run(load("copias_test"))
        info = self.vitrina(result)
        errs = [m for m in messages(result) if "Copia de Vitrina" in m]
        stunned = [a for a in info.get("aims", []) if a["result"] == "stunned"] or info["stuns"]
        self.assertTrue(errs or stunned, "La mira imposible de esquivar se aturde con el pulso o es un error")
        self.assertFalse([a for a in info.get("aims", []) if a["result"] == "hit"] and not errs)
        self.assertEqual(world3_model._rect_circle_gap((0, 0, 10, 10), (5, 5)), 0.0)
        self.assertAlmostEqual(world3_model._rect_circle_gap((0, 0, 10, 10), (13, 14)), 5.0)


if __name__ == "__main__":
    unittest.main()
