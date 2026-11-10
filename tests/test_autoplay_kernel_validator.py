"""Validador de la arena 2-bossk con las variantes de Kernel de Autoplay (Kernel M2 jefe, 2026-11-10,
docs/propuesta-kernel.md §8.1; tools/validate_boss.py, _autoplay_kernel_checks).

- 2-bossk valida sin errores con su informe «autoplay_kernel» (mira, clones, arena corrupta, ventanas de las cuatro
  fases, pausa y energia de cuatro fases); 2-boss de Caché no lo tiene (ni con lap 2 en una copia sin el flag) y su
  informe es el de siempre.
- Negativos con copias de los datos del jefe: bloqueo de la mira de menos de 6 cuadros, clon que nace fuera de la
  barra, clones mas rapidos que Isak, un turno sin tramo seguro, un aviso de la zona corrupta demasiado corto para
  salir, una ventana «Siguiente» demasiado corta, un clip desconocido y una pelea torpe que no suma los golpes.
Uso: PATH=/usr/bin:$PATH python3 -I tests/test_autoplay_kernel_validator.py (unos segundos)."""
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


class AutoplayKernelValidatorTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.level_k = _load("data/levels/2-bossk.json")
        cls.level_c = _load("data/levels/2-boss.json")
        cls.boss = _load("data/bosses/autoplay.json")
        cls.res_k = vb.validate_arena(cls.level_k, ROOT)

    def _errors_with(self, mutate):
        boss = copy.deepcopy(self.boss)
        mutate(boss["kernel_variants"])
        res = vb.validate_arena(copy.deepcopy(self.level_k), ROOT, boss=boss)
        return [e["message"] for e in res["errors"]]

    def test_kernel_arena_validates(self):
        self.assertTrue(self.res_k["ok"], self.res_k["errors"])
        k = self.res_k["boss"]["autoplay_kernel"]
        self.assertEqual({"aim", "summon", "corrupt", "windows", "mark", "energy"} - set(k), set())
        self.assertEqual(len(k["corrupt"]["turns"]), 3)
        self.assertEqual([w["phase"] for w in k["windows"]], [1, 2, 3, 4], "Ventanas de las cuatro fases")
        self.assertEqual(len(k["energy"]["2"]["base"]["phases"]), 4, "Energia torpe de cuatro fases")
        self.assertGreaterEqual(k["aim"]["lock_frames"], 6)
        self.assertEqual(k["aim"]["phases"], ["1", "4"])

    def test_cache_arena_has_no_kernel_report(self):
        res = vb.validate_arena(copy.deepcopy(self.level_c), ROOT)
        self.assertTrue(res["ok"], res["errors"])
        self.assertNotIn("autoplay_kernel", res["boss"])
        lap2 = copy.deepcopy(self.level_c)
        lap2["lap"] = 2
        self.assertNotIn("autoplay_kernel", vb.validate_arena(lap2, ROOT)["boss"], "Con lap 2 sin el flag, tampoco")
        self.assertEqual([w["phase"] for w in res["boss"]["aw_windows"]], [1, 2, 3] * 3, "Caché: tres fases")

    def test_short_aim_lock_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["aim"].__setitem__("lock_s", 0.3))
        self.assertTrue(any("bloqueo de la mira" in e for e in errs), errs)

    def test_clone_off_the_bar_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["summon"]["spots"].__setitem__(0, [9.5, 10]))
        self.assertTrue(any("celda alcanzable de la barra" in e for e in errs), errs)

    def test_clones_faster_than_isak_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["summon"].__setitem__("chase_speed_px_s", 900.0))
        self.assertTrue(any("persiguen a" in e for e in errs), errs)

    def test_turn_without_safe_run_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"]["turns"].append(
            ["bar_left", "bar_right", "floor_left", "floor_right"]))
        self.assertTrue(any("tiles seguidos seguros" in e for e in errs), errs)

    def test_short_corrupt_warning_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"].__setitem__("warn_s", 1.6))
        self.assertTrue(any("salir de lo corrupto" in e for e in errs), errs)

    def test_short_next_window_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"].__setitem__("window_s", 2.0))
        self.assertTrue(any("Kernel: vuelta 2, fase 4: la ventana" in e for e in errs), errs)

    def test_unknown_clip_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"]["punish_clips"].append("laser_show"))
        self.assertTrue(any("clip desconocido" in e for e in errs), errs)

    def test_clumsy_windows_must_add_up(self):
        errs = self._errors_with(lambda kv: kv["validation_model"]["laps"]["2"]["windows"][3].append(1))
        self.assertTrue(any("las ventanas suman" in e for e in errs), errs)


if __name__ == "__main__":
    unittest.main()
