"""Slice 6 S9: docs/ledger_status.md is current (scripts/ledger_status.py --check).

The status file is written from the last build, target/warehouse.duckdb. CI has no real-data build, so the --check test skips
there with that reason; the pure formatting tests run everywhere. Unlike the model map (no database needed), a stale file is
caught only where the build's database exists.
"""
import datetime as dt
import importlib.util
from pathlib import Path

import pytest

WAREHOUSE = Path(__file__).resolve().parent.parent

SPEC = importlib.util.spec_from_file_location("ledger_status", WAREHOUSE / "scripts" / "ledger_status.py")
ls = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ls)


@pytest.mark.skipif(not ls.DB.exists(), reason="no build database (target/warehouse.duckdb), as in CI: the status file is "
                                                "generated from the last real-data build and cannot be checked without it")
def test_the_status_file_is_current():
    assert ls.main(["--check"]) == 0, "docs/ledger_status.md is out of date: run scripts/ledger_status.py from warehouse/"


def test_numbers_and_names_are_formatted_for_the_terminal():
    assert ls.musd(None) == "-"
    assert ls.musd(2051512345.0) == "2,051.5"
    assert ls.first_number("34 positions (31 and 3)") == 34
    assert ls.first_number("17,062 positions") == 17062
    assert ls.first_number("no count") == -1
    assert ls.short_check("int_owner_rule_pending_finding") == "owner_rule_pending"
    assert ls.ascii_text("a–b  c") == "a?b c"


def test_owner_items_keep_open_and_unclear_not_in_the_ledger_open_first():
    items = [
        {"item_id": "a", "state": "open", "in_ledger": "yes: some finding", "rows_behind": "900 rows"},
        {"item_id": "b", "state": "unclear", "in_ledger": "no", "rows_behind": "500 rows"},
        {"item_id": "c", "state": "open", "in_ledger": "no", "rows_behind": "5 rows"},
        {"item_id": "d", "state": "open", "in_ledger": "partly: R1b", "rows_behind": "50 rows"},
        {"item_id": "e", "state": "answered", "in_ledger": "no", "rows_behind": "9,999 rows"},
    ]
    assert [i["item_id"] for i in ls.owner_items(items)] == ["d", "c", "b"]


def test_render_is_deterministic_and_orders_the_queue_by_fair_value():
    def q(fid, fv, kind, state="open", closed=False):
        return {"finding_id": fid, "check": "int_x_finding", "cik": "0000000001", "field": None, "reason_or_group": "g",
                "kind": kind, "positions": 1, "latest_report_date": dt.date(2026, 3, 31), "fair_value_latest": fv,
                "fair_value_all": fv, "size_null_reason": None, "state": state, "closed": closed, "produced": True,
                "proposals": 0, "next_step": "none" if closed else "agent"}
    build = {"queue": [q("int_x_finding:b", 1e6, "fix_only"), q("int_x_finding:a", None, "to_confirm"),
                       q("int_x_finding:c", 9e6, None), q("int_x_finding:d", 5e8, "disposable", "disposed", True)],
             "side": [], "unexplained": (0, 0), "unresolved": (2, 10), "rules": []}
    one = ls.render(build, [], {"0000000001": "Invented Fund"})
    assert one == ls.render(build, [], {"0000000001": "Invented Fund"})
    queue = one.split("## The queue", 1)[1]
    # open findings only, largest first, no size last; the disposed one is not in the queue
    assert queue.index("int_x_finding:c") < queue.index("int_x_finding:b") < queue.index("int_x_finding:a")
    assert "int_x_finding:d" not in queue
    assert "Published positions with any unresolved field: 2 of 10." in one
    assert one.isascii() and "\r" not in one
