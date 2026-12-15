"""Slice 6 S4 and S5 (2026-12-14): the reason list and the absent-rate groups are data (seeds unresolved_reason, absent_rate_group);
their conditions are code (int_unresolved_reason, int_absent_rate_group). These tests keep the two in step: every reason in the seed
has exactly one condition line in the model and no condition names a reason the seed does not list; every group's place in the CASE
of the group model follows its rank. Read from the files; no database is needed."""
import csv
import re
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parent.parent
REASON_SQL = WAREHOUSE / "models" / "intermediate" / "checks" / "int_unresolved_reason.sql"
GROUP_SQL = WAREHOUSE / "models" / "intermediate" / "checks" / "int_absent_rate_group.sql"
THEN = re.compile(r"\bthen '([a-z0-9_]+)' end\b")
CASE_ID = re.compile(r"\bthen '([a-z0-9_]+)'$|^\s*else '([a-z0-9_]+)'$", re.M)


def _seed(name):
    with open(WAREHOUSE / "seeds" / f"{name}.csv", encoding="utf-8", newline="") as fh:
        return list(csv.DictReader(fh))


def _code(path):
    return "\n".join(line.split("--", 1)[0] for line in path.read_text(encoding="utf-8").splitlines())


def _reason_conditions(text):
    return THEN.findall(text)


def _case_order(text):
    """The group ids in the order the CASE of the group model names them."""
    return [a or b for a, b in CASE_ID.findall(text)]


def test_every_reason_has_one_condition_and_no_other():
    seed = _seed("unresolved_reason")
    ids = [r["reason_id"] for r in seed]
    assert len(ids) == len(set(ids))
    conditions = _reason_conditions(_code(REASON_SQL))
    assert sorted(conditions) == sorted(set(conditions)), "a reason has two condition lines"
    assert set(conditions) == set(ids) - {"unexplained"}


def test_ranks_are_unique_and_unexplained_is_last():
    for name in ("unresolved_reason", "absent_rate_group"):
        ranks = [int(r["rank"]) for r in _seed(name)]
        assert len(ranks) == len(set(ranks)), name
    seed = _seed("unresolved_reason")
    assert max(seed, key=lambda r: int(r["rank"]))["reason_id"] == "unexplained"


def test_dropped_reasons_stay_out():
    # owner after S0: equity_no_rate dropped; design note B.3: undrawn_no_rate not in the list
    ids = {r["reason_id"] for r in _seed("unresolved_reason")}
    assert not ids & {"equity_no_rate", "undrawn_no_rate"}


def test_group_case_follows_the_rank_per_field():
    seed = _seed("absent_rate_group")
    order = _case_order(_code(GROUP_SQL))
    assert sorted(order) == sorted(r["group_id"] for r in seed)
    for field in ("interest_rate", "spread"):
        by_rank = [r["group_id"] for r in sorted((r for r in seed if r["field"] == field), key=lambda r: int(r["rank"]))]
        assert [g for g in order if g in by_rank] == by_rank, field


def test_the_checks_bite():
    # a second condition line for one reason, a condition for a reason the seed lacks, and a CASE out of rank order are found
    text = "case when a then 'x' end, case when b then 'x' end, case when c then 'y' end"
    found = _reason_conditions(text)
    assert sorted(found) != sorted(set(found)) and "y" in found
    case = "case\n  when a then 'g2'\n  when b then 'g1'\n  else 'g3'\nend"
    assert _case_order(case) == ["g2", "g1", "g3"]
