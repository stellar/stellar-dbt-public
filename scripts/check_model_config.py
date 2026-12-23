#!/usr/bin/env python
"""Fail if a model's config block is missing a required setting.

    python scripts/check_model_config.py

- Every model declares `materialized`. Otherwise it silently inherits the folder
  default in dbt_project.yml, and nothing in the file says how it is built.
- Every model in DATADIFF_FOLDERS declares `datadiff`. Otherwise a backfill
  publishes it without comparing the rebuilt table to the live one.

Models that should not have a `datadiff` go in DATADIFF_EXCEPTIONS with a reason.
Apart from that dict, this file is identical in stellar-dbt and
stellar-dbt-public. Stdlib only.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

DATADIFF_FOLDERS = ("marts", "omni_pdts", "snapshots")

# Model name -> why it has no datadiff.
DATADIFF_EXCEPTIONS = {
    "account_signers_current": "Current-state table, not backfilled.",
    "accounts_current": "Current-state table, not backfilled.",
    "claimable_balances_current": "Current-state table, not backfilled. Disabled.",
    "config_settings_current": "Current-state table, not backfilled.",
    "contract_code_current": "Current-state table, not backfilled.",
    "contract_data_current": "Current-state table, not backfilled.",
    "liquidity_pools_current": "Current-state table, not backfilled.",
    "offers_current": "Current-state table, not backfilled.",
    "trust_lines_current": "Current-state table, not backfilled.",
    "ttl_current": "Current-state table, not backfilled.",
}

JINJA_COMMENT = re.compile(r"\{#.*?#\}", re.DOTALL)
CONFIG_CALL = re.compile(r"\{\{-?\s*config\s*\(.*?\)\s*-?\}\}", re.DOTALL)
SET_BLOCK = re.compile(r"\{%-?\s*set\b.*?%\}", re.DOTALL)


def config_source(sql):
    """The config() call in `sql` plus its `set` blocks, or "" if it has no call.

    The `set` blocks are included because most models build a meta_config dict
    and pass it as **meta_config. Jinja comments are ignored.

    SQL comments and string literals are searched on purpose. Jinja renders
    before BigQuery sees the SQL, so dbt applies a config() call inside them.
    """
    sql = JINJA_COMMENT.sub("", sql)
    calls = CONFIG_CALL.findall(sql)
    return "\n".join(SET_BLOCK.findall(sql) + calls) if calls else ""


def sets(key, config):
    """True if `config` sets `key`, as a dict entry or a keyword argument."""
    return bool(re.search(r"""(?<![\w.])(["']?)%s\1\s*[:=](?!=)""" % key, config))


def problems_in(name, folder, sql):
    """What is wrong with one model's config."""
    config = config_source(sql)
    if not config:
        return ["no config block. Add one at the top of the file, e.g. "
                "{{ config(materialized='view') }}."]
    problems = []
    if not sets("materialized", config):
        problems.append("config does not set `materialized`.")
    if folder in DATADIFF_FOLDERS:
        has_datadiff = sets("datadiff", config)
        if not has_datadiff and name not in DATADIFF_EXCEPTIONS:
            problems.append("config does not set `datadiff`. Add it, or list the "
                            "model in DATADIFF_EXCEPTIONS with a reason.")
        if has_datadiff and name in DATADIFF_EXCEPTIONS:
            problems.append("sets `datadiff`, so remove it from DATADIFF_EXCEPTIONS.")
    return problems


def check(root):
    """Every problem in the project at `root`, one message each."""
    messages = []
    names = set()
    for path in sorted((root / "models").rglob("*.sql")):
        rel = path.relative_to(root)
        names.add(path.stem)
        for problem in problems_in(path.stem, rel.parts[1], path.read_text(encoding="utf-8")):
            messages.append("%s: %s" % (rel.as_posix(), problem))
    for name in sorted(set(DATADIFF_EXCEPTIONS) - names):
        messages.append("DATADIFF_EXCEPTIONS: no model named '%s'. Remove it." % name)
    return messages


def main():
    messages = check(ROOT)
    for message in messages:
        print(message)
    return 1 if messages else 0


if __name__ == "__main__":
    sys.exit(main())
