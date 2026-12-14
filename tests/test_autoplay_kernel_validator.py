"""Validador de la arena 2-bossk con las variantes de Kernel de Autoplay «El feed manda» (Kernel M2 jefe, rehechas
el 2026-11-12, docs/propuesta-kernel.md §8.1; tools/validate_boss.py, _autoplay_kernel_checks).

- 2-bossk valida sin errores con su informe «autoplay_kernel» (Historias, REC, Subida, ventanas de las cuatro fases,
  pausa y energia de cuatro fases); 2-boss de Caché no lo tiene (ni con lap 2 en una copia sin el flag) y su informe
  es el de siempre.
- Negativos con copias de los datos del jefe: un expire que deja menos de dos Historias vivas, un aviso de las
  Historias demasiado corto para salir, un «▶» del REC de menos de 6 cuadros, un aviso de la Subida demasiado corto
  para llegar a un hueco, un directo con dos huecos a la vez, una ventana «Siguiente» demasiado corta, un clip
  desconocido y una pelea torpe que no suma los golpes.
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
        self.assertEqual({"stories", "rec", "upload", "windows", "mark", "energy"} - set(k), set())
        self.assertEqual(k["stories"]["segments"], 5)
        self.assertEqual(sorted(k["stories"]["worst_exit_s"]), [1, 2, 3, 4])
        self.assertGreaterEqual(k["rec"]["play_delay_frames"], 6)
        self.assertEqual(k["upload"]["bar_pairs"], 5)
        self.assertEqual([w["phase"] for w in k["windows"]], [1, 2, 3, 4], "Ventanas de las cuatro fases")
        self.assertEqual(len(k["energy"]["2"]["base"]["phases"]), 4, "Energia torpe de cuatro fases")

    def test_cache_arena_has_no_kernel_report(self):
        res = vb.validate_arena(copy.deepcopy(self.level_c), ROOT)
        self.assertTrue(res["ok"], res["errors"])
        self.assertNotIn("autoplay_kernel", res["boss"])
        lap2 = copy.deepcopy(self.level_c)
        lap2["lap"] = 2
        self.assertNotIn("autoplay_kernel", vb.validate_arena(lap2, ROOT)["boss"], "Con lap 2 sin el flag, tampoco")
        self.assertEqual([w["phase"] for w in res["boss"]["aw_windows"]], [1, 2, 3] * 3, "Caché: tres fases")

    def test_too_many_expired_stories_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["stories"]["count_per_phase"].__setitem__(0, 4))
        self.assertTrue(any("al menos dos vivas" in e for e in errs), errs)

    def test_short_story_warning_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["stories"].__setitem__("warn_s", 0.5))
        self.assertTrue(any("para salir (safe_k" in e for e in errs), errs)

    def test_short_rec_play_delay_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["rec"].__setitem__("play_delay_s", 0.1))
        self.assertTrue(any("REC: el «▶» dura" in e and "cuadros" in e for e in errs), errs)

    def test_short_upload_warning_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["upload"].__setitem__("warn_s", 0.2))
        self.assertTrue(any("hasta un hueco (gap_k" in e or "hasta el hueco (gap_k" in e for e in errs), errs)

    def test_live_two_gaps_is_an_error(self):
        errs = self._errors_with(lambda kv: kv["phase4"]["live"].__setitem__("off_s", 3.0))
        self.assertTrue(any("un hueco a la vez" in e for e in errs), errs)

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
