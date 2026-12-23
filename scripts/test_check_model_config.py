#!/usr/bin/env python
"""Unit tests for scripts/check_model_config.py.

    python scripts/test_check_model_config.py

Stdlib only. Identical in stellar-dbt and stellar-dbt-public.
"""

from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_model_config as cmc  # noqa: E402

VIEW = "{{ config(materialized='view') }}\nselect 1"
DATADIFF = "{'unique_key': ['day'], 'filters': {'column': 'day'}}"
META = ('{%% set meta_config = {\n    %s\n} %%}\n'
        "{{ config(meta=meta_config, **meta_config) }}\nselect 1")


class ProblemsIn(unittest.TestCase):
    def count(self, sql, folder="staging", name="m", exceptions=()):
        with mock.patch.object(cmc, "DATADIFF_EXCEPTIONS", dict.fromkeys(exceptions, "why")):
            return len(cmc.problems_in(name, folder, sql))

    def test_config_block_is_required(self):
        self.assertEqual(self.count(VIEW), 0)
        self.assertEqual(self.count("select 1"), 1)
        self.assertEqual(self.count("{# " + VIEW + " #}"), 1)

    def test_config_in_a_sql_comment_counts_because_dbt_applies_it(self):
        self.assertEqual(self.count("-- " + VIEW), 0)

    def test_materialized_is_required(self):
        self.assertEqual(self.count("{{ config(tags=['x']) }}"), 1)
        self.assertEqual(self.count(META % '"tags": ["x"]'), 1)
        self.assertEqual(self.count(META % '"materialized": "table"'), 0)

    def test_materialized_outside_the_config_does_not_count(self):
        sql = "{{ config(tags=['x']) }}\n-- materialized: view\nselect materialized = 1"
        self.assertEqual(self.count(sql), 1)

    def test_datadiff_is_required_only_in_some_folders(self):
        for folder in cmc.DATADIFF_FOLDERS:
            self.assertEqual(self.count(VIEW, folder), 1)
        self.assertEqual(self.count(VIEW, "intermediate"), 0)

    def test_nested_braces_do_not_end_the_config(self):
        sql = "{{ config(datadiff=%s, materialized='table') }}" % DATADIFF
        self.assertEqual(self.count(sql, "marts"), 0)

    def test_exceptions(self):
        self.assertEqual(self.count(VIEW, "marts", exceptions=["m"]), 0)
        sql = "{{ config(datadiff=%s, materialized='table') }}" % DATADIFF
        self.assertEqual(self.count(sql, "marts", exceptions=["m"]), 1)


class Check(unittest.TestCase):
    def test_reports_bad_models_and_stale_exceptions(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp, "models", "marts", "nested")
            folder.mkdir(parents=True)
            (folder / "bad.sql").write_text(VIEW, encoding="utf-8")
            with mock.patch.object(cmc, "DATADIFF_EXCEPTIONS", {"gone": "why"}):
                messages = cmc.check(Path(tmp))
        self.assertEqual(len(messages), 2)
        self.assertTrue(messages[0].startswith("models/marts/nested/bad.sql: "))
        self.assertIn("'gone'", messages[1])


if __name__ == "__main__":
    unittest.main()
