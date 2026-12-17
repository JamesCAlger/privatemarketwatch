import sys
from pathlib import Path

import duckdb

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import compare_builds as cb  # noqa: E402


def _db(path, rows, extra=""):
    con = duckdb.connect(str(path))
    con.execute("create table int_source_row as select * from (values ('A1', '0000000001'), ('A2', '0000000002')) "
                "t(accession, cik)")
    con.execute("create table int_x (accession varchar, v double, correction_id varchar)")
    if rows:
        con.executemany("insert into int_x values (?, ?, ?)", rows)
    if extra:
        con.execute(extra)
    con.close()
    return path


def _by_model(result):
    return {r["model"]: r for r in result}


def test_equal_databases_have_no_difference(tmp_path):
    rows = [("A1", 1.0, "x"), ("A1", None, "y")]
    r = cb.compare(_db(tmp_path / "a.duckdb", rows), _db(tmp_path / "b.duckdb", rows))
    assert all(x["left_only"] == 0 and x["right_only"] == 0 and not x["error"] for x in r)


def test_a_changed_value_and_a_repeated_row_are_seen(tmp_path):
    left = _db(tmp_path / "a.duckdb", [("A1", 1.0, "x"), ("A1", 2.0, "y"), ("A1", 2.0, "y")])
    right = _db(tmp_path / "b.duckdb", [("A1", 1.5, "x"), ("A1", 2.0, "y")])
    x = _by_model(cb.compare(left, right))["int_x"]
    assert (x["left_only"], x["right_only"]) == (2, 1)


def test_fund_filter_uses_the_accession_when_a_model_has_no_cik(tmp_path):
    left = _db(tmp_path / "a.duckdb", [("A1", 1.0, "x"), ("A2", 9.0, "z")])
    right = _db(tmp_path / "b.duckdb", [("A1", 1.0, "x")])
    assert _by_model(cb.compare(left, right, cik="0000000001"))["int_x"]["left_only"] == 0
    assert _by_model(cb.compare(left, right))["int_x"]["left_only"] == 1


def test_ignored_column_is_not_compared(tmp_path):
    left = _db(tmp_path / "a.duckdb", [("A1", 1.0, "x")])
    right = _db(tmp_path / "b.duckdb", [("A1", 1.0, "new")])
    assert _by_model(cb.compare(left, right))["int_x"]["left_only"] == 1
    assert _by_model(cb.compare(left, right, ignore=("correction_id",)))["int_x"]["left_only"] == 0


def test_a_model_on_one_side_only_is_reported(tmp_path):
    left = _db(tmp_path / "a.duckdb", [], "create table only_left as select '0000000001' as cik")
    x = _by_model(cb.compare(left, _db(tmp_path / "b.duckdb", [])))["only_left"]
    assert x["error"] == "missing on the right"
