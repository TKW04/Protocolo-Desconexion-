"""Validador de la arena 1-bossk con las variantes de Kernel de Alerta Mayor (2026-11-06, docs/propuesta-kernel.md §8.1;
tools/validate_boss.py, _alert_kernel_checks).

- 1-bossk valida sin errores con su informe «kernel» (mira, invocaciones, arena corrupta, ventanas de las cuatro fases,
  marca y energia de cuatro fases); 1-boss de Caché no lo tiene (ni con lap 2 en una copia sin el flag).
- Negativos con copias de los datos del jefe: bloqueo de la mira de menos de 6 cuadros, invocacion dentro del terreno,
  un turno que deja menos de min_safe_tiles de suelo seguro, un aviso de la zona corrupta demasiado corto para salir,
  una ventana de la fase 4 demasiado corta y una pelea torpe que pide mas golpes que los de una marca.
Uso: PATH=/usr/bin:$PATH python3 -I tests/test_alert_major_kernel_validator.py (unos segundos)."""
import copy
import json
import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import validate_boss as vb  # noqa: E402


def _load(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return json.load(f)


class AlertMajorKernelValidatorTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.level_k = _load("data/levels/1-bossk.json")
        cls.level_c = _load("data/levels/1-boss.json")
        cls.boss = _load("data/bosses/alert_major.json")
        cls.res_k = vb.validate_arena(cls.level_k, ROOT)

    def _errors_with(self, mutate, level=None):
        boss = copy.deepcopy(self.boss)
        mutate(boss["kernel_variants"])
        res = vb.validate_arena(copy.deepcopy(level or self.level_k), ROOT, boss=boss)
        return [e["message"] for e in res["errors"]]

    def test_kernel_arena_validates(self):
        self.assertTrue(self.res_k["ok"], self.res_k["errors"])
        k = self.res_k["boss"]["kernel"]
        self.assertEqual(set(["aim", "summon", "corrupt", "windows", "mark", "energy"]) - set(k), set())
        self.assertEqual(len(k["corrupt"]["turns"]), 4)
        self.assertIn(4, [w["phase"] for w in k["windows"]], "Ventana de la fase 4")
        self.assertEqual(len(k["energy"]["2"]["base"]["phases"]), 4, "Energia torpe de cuatro fases")
        self.assertGreaterEqual(k["aim"]["lock_frames"], 6)

    def test_cache_arena_has_no_kernel_report(self):
        res = vb.validate_arena(copy.deepcopy(self.level_c), ROOT)
        self.assertTrue(res["ok"], res["errors"])
        self.assertNotIn("kernel", res["boss"])
        lap2 = copy.deepcopy(self.level_c)
        lap2["lap"] = 2
        self.assertNotIn("kernel", vb.validate_arena(lap2, ROOT)["boss"], "Con lap 2 sin el flag, tampoco")

    def test_short_aim_lock_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["aim"].__setitem__("lock_s", 0.3))
        self.assertTrue(any("bloqueo de la mira" in e for e in errs), errs)

    def test_summon_inside_terrain_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase2"]["summon"]["spots"].__setitem__(0, [5.0, 8.4]))
        self.assertTrue(any("choca con el terreno" in e for e in errs), errs)

    def test_turn_without_safe_floor_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"]["turns"].append(["floor_left", "floor_mid", "floor_right"]))
        self.assertTrue(any("suelo seguro" in e for e in errs), errs)

    def test_short_corrupt_warning_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"].__setitem__("warn_s", 1.8))
        self.assertTrue(any("salir de lo corrupto" in e for e in errs), errs)

    def test_short_phase4_window_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["window_s"].__setitem__("4", 2.0))
        self.assertTrue(any("fase 4: la ventana" in e for e in errs), errs)

    def test_clumsy_window_over_mark_hits_is_an_error(self):
        errs = self._errors_with(lambda kv: kv.__setitem__("mark_hits", 1))
        self.assertTrue(any("cada marca da" in e for e in errs), errs)


if __name__ == "__main__":
    unittest.main()
