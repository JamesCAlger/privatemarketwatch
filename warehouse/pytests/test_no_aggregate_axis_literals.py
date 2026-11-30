"""Totals slice T1: the axes of row role rule 10 are named once, in seeds/aggregate_axis.csv.

No SQL file under models/, macros/ or tests/ may write an axis local name of the seed (in code or in a comment):
int_role_structure reads the seed instead. Unit-test rows in the .yml files are invented input data and are not
checked. The kind none row names no axis and is skipped.
"""
import csv
import re
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parent.parent
SEED = WAREHOUSE / "seeds" / "aggregate_axis.csv"
CHECKED = ["models", "macros", "tests"]
KINDS = {"class", "industry", "affiliation", "issuer", "none", "excluded"}


def seed_rows():
    with open(SEED, encoding="utf-8", newline="") as fh:
        return list(csv.DictReader(fh))


def seed_axes():
    return sorted(r["axis"] for r in seed_rows() if r["kind"] != "none")


def literals_in(text, axes):
    """The axis local names written in text, as whole words, case-insensitive (a lowercased regex counts too)."""
    return sorted(a for a in axes if re.search(r"(?<![A-Za-z0-9_])" + re.escape(a) + r"(?![A-Za-z0-9_])", text, re.I))


def test_seed_shape():
    rows = seed_rows()
    axes = [r["axis"] for r in rows]
    assert len(axes) == len(set(axes))
    assert {r["kind"] for r in rows} <= KINDS
    assert [r["kind"] for r in rows].count("none") == 1
    assert all(re.fullmatch(r"[A-Za-z]+Axis", a) for a in seed_axes())


def test_no_sql_file_writes_an_aggregate_axis():
    axes = seed_axes()
    found = {}
    for folder in CHECKED:
        for path in sorted((WAREHOUSE / folder).rglob("*.sql")):
            hits = literals_in(path.read_text(encoding="utf-8"), axes)
            if hits:
                found[path.relative_to(WAREHOUSE).as_posix()] = hits
    assert found == {}


def test_the_check_finds_an_axis_and_ignores_a_longer_name():
    axes = ["InvestmentTypeAxis", "InvestmentIssuerNameAxis"]
    assert literals_in("m.axis like '%:InvestmentTypeAxis'", axes) == ["InvestmentTypeAxis"]
    assert literals_in("pattern '^investmenttypeaxis$'", axes) == ["InvestmentTypeAxis"]
    # a longer local name that ends with a listed one is not that axis
    assert literals_in("m.axis like '%:FundInvestmentTypeAxis'", axes) == []
    assert literals_in("kind = 'issuer'", axes) == []
