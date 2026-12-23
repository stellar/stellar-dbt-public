#!/usr/bin/env python
"""Fail if any model .sql file does not call `config()`.

    python scripts/check_model_config.py

A model with no config block silently inherits the folder defaults in
dbt_project.yml, so nothing in the file says how it is built. Stdlib only.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

JINJA_COMMENT = re.compile(r"\{#.*?#\}", re.DOTALL)
CONFIG_CALL = re.compile(r"\{\{-?\s*config\s*\(")


def has_config(sql):
    """True if `sql` calls config() outside a Jinja comment.

    SQL comments and string literals are searched on purpose. Jinja renders
    before BigQuery sees the SQL, so dbt applies a config() call inside them.
    """
    return bool(CONFIG_CALL.search(JINJA_COMMENT.sub("", sql)))


def models_missing_config(root):
    """Paths, relative to `root`, of the models with no config block."""
    return [
        path.relative_to(root).as_posix()
        for path in sorted((root / "models").rglob("*.sql"))
        if not has_config(path.read_text(encoding="utf-8"))
    ]


def main():
    missing = models_missing_config(ROOT)
    for path in missing:
        print("%s: no config block. Add one at the top of the file, e.g. "
              "{{ config(materialized='view') }}." % path)
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
