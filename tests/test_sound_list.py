"""Lista de sonidos para quien hace el audio (2026-11-04; tools/gen_sound_list.py).

docs/lista-sonidos.md y docs/lista-sonidos.csv cubren TODOS los IDs de data/audio.json (una fila
cada uno en el CSV, en una tabla del .md), estan al dia con el generador, el CSV lleva BOM para
Excel y un ID del catalogo sin entrada en el generador es un error.
"""
import copy
import csv
import io
import os
import sys
import unittest

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(REPO, "tools"))
import gen_sound_list as gsl  # noqa: E402


class SoundListTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = gsl.load_catalog()
        cls.ids = set(cls.data["sounds"])
        with open(gsl.CSV_PATH, encoding="utf-8", newline="") as f:
            cls.csv_text = f.read()
        with open(gsl.MD_PATH, encoding="utf-8") as f:
            cls.md_text = f.read()

    def csv_rows(self):
        return list(csv.DictReader(io.StringIO(self.csv_text.lstrip("﻿"))))

    def test_csv_has_bom_and_columns(self):
        self.assertTrue(self.csv_text.startswith("﻿"))
        header = next(csv.reader(io.StringIO(self.csv_text.lstrip("﻿"))))
        self.assertEqual(header, gsl.COLUMNS + ["Entregado"])

    def test_csv_covers_every_catalog_id_once(self):
        rows = [r for r in self.csv_rows() if r["Estado"] != gsl.ST_PLANNED]
        listed = [r["ID"] for r in rows]
        self.assertEqual(len(listed), len(set(listed)), "IDs repetidos en el CSV")
        self.assertEqual(set(listed), self.ids)

    def test_planned_rows_are_not_catalog_ids(self):
        planned = {r["ID"] for r in self.csv_rows() if r["Estado"] == gsl.ST_PLANNED}
        self.assertFalse(planned & self.ids)

    def test_md_lists_every_catalog_id_in_a_table(self):
        for sid in self.ids:
            self.assertIn("| `%s` |" % sid, self.md_text, sid)

    def test_files_are_up_to_date(self):
        md, csv_text = gsl.generate(self.data)
        self.assertEqual(md, self.md_text, "docs/lista-sonidos.md no está al día: python3 tools/gen_sound_list.py")
        self.assertEqual(csv_text, self.csv_text, "docs/lista-sonidos.csv no está al día")

    def test_counts_match_statuses(self):
        rows = gsl.rows(self.data)
        self.assertEqual(len(rows), len(self.ids))
        self.assertTrue(all(r["Estado"] in (gsl.ST_FINAL, gsl.ST_PROV, gsl.ST_PARTIAL, gsl.ST_NONE) for r in rows))

    def test_new_catalog_id_without_entry_fails(self):
        data = copy.deepcopy(self.data)
        data["sounds"]["sfx_nuevo_sin_lista"] = {"bus": "World"}
        with self.assertRaises(SystemExit):
            gsl.rows(data)


if __name__ == "__main__":
    unittest.main()
