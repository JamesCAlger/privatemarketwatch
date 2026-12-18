import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import facts  # noqa: E402
import clearing_db  # noqa: E402

F = "int_rate_bound_finding:aaaa"


def _base(path, value="5.0"):
    return clearing_db.make(
        path,
        ledger_finding=[(F, "int_rate_bound_finding", "0000000001", None, "s", "seen")],
        ledger_finding_attribute=[(F, "int_rate_bound_finding", "spread", "g", "disposable_citation")],
        ledger_finding_row=[(F, "int_rate_bound_finding", "0000000001", "A", "c-1", "2026-03-31")],
        int_observation_field=[("A", "c-1", "0000000001", "2026-03-31", "spread", value, float(value), None, "normalised",
                                None, None, None)],
        int_page_position=[("A", "c-1", 3, 40)],
        stg_filed_document_row=[("A", 40, 3, ["Acme Corp", "First lien", "S+450", "1,000"])],
        int_position_footnote=[("A", "c-1", "A|7")],
        int_footnote_printed=[("A", "A|7", 7, "Non-accrual")],
    )


def test_finding_rows_and_attributes(tmp_path):
    con = facts.open_db(_base(tmp_path / "b.duckdb"))
    assert facts.finding(con, F)["kind"] == "disposable_citation"
    assert facts.finding_rows(con, F) == [{"accession": "A", "context_id": "c-1", "report_date": "2026-03-31"}]
    assert facts.finding(con, "nope:x") is None


def test_changed_fields_sees_a_new_value(tmp_path):
    base, trial = _base(tmp_path / "b.duckdb"), _base(tmp_path / "t.duckdb", value="4.5")
    (row,) = facts.changed_fields(base, trial, "0000000001")
    assert (row["field"], row["before"]["value"], row["after"]["value"]) == ("spread", "5.0", "4.5")
    assert facts.changed_fields(base, base, "0000000001") == []


def test_row_page_and_location_text(tmp_path):
    con = facts.open_db(_base(tmp_path / "b.duckdb"))
    page = facts.row_page(con, "A", "c-1")
    assert page["cells"] == ["Acme Corp", "First lien", "S+450", "1,000"]
    assert page["footnotes"] == [{"footnote_key": "A|7", "label": 7, "text": "Non-accrual"}]
    assert facts.location_text(con, "A", "row", "40") == "Acme Corp | First lien | S+450 | 1,000"
    assert facts.location_text(con, "A", "footnote", "A|7") == "Non-accrual"
    assert ("A", "row", "40") in facts.finding_locations(con, F)
    assert ("A", "footnote", "A|7") in facts.finding_locations(con, F)


def test_check_schema_finds_a_missing_column(tmp_path):
    path = _base(tmp_path / "b.duckdb")
    assert facts.check_schema(path) == []
    import duckdb
    con = duckdb.connect(str(path))
    con.execute("alter table int_block_check drop column status")
    con.close()
    assert any("int_block_check" in e for e in facts.check_schema(path))


def test_unsure_rules_and_value_before(tmp_path):
    path = clearing_db.make(
        tmp_path / "u.duckdb",
        class_value_rule=[("R1a", "page"), ("R1a_unsure_basis", "unsure")],
        int_class_text_rule=[("t-1", "LOAN"), ("t-2", None), ("t-3", "")],
        int_position_value_before=[("A", "c-1", "basis_spread", "0.045"), ("A", "c-1", "maturity_date", "(empty)")],
    )
    con = facts.open_db(path)
    assert facts.unsure_rules(con, ["R1a", "R1a_unsure_basis", "t-1", "t-2", "t-3"]) == {"R1a_unsure_basis", "t-1"}
    assert facts.unsure_rules(con, []) == set()
    assert facts.value_before(con, "A", "c-1") == {"basis_spread": "0.045", "maturity_date": "(empty)"}


def test_settings_load_refuses_a_missing_or_unknown_key(tmp_path):
    import json
    import pytest
    from clearing import settings
    data = settings.load()
    assert data["signature_fair_value_share"] == 0.05 and data["unsure_rulings"] == []
    bad = dict(data)
    del bad["max_retries"]
    (tmp_path / "missing.json").write_text(json.dumps(bad), encoding="ascii")
    with pytest.raises(ValueError):
        settings.load(tmp_path / "missing.json")
    (tmp_path / "unknown.json").write_text(json.dumps(dict(data, extra=1)), encoding="ascii")
    with pytest.raises(ValueError):
        settings.load(tmp_path / "unknown.json")


def test_value_before_of_an_unknown_position_is_a_missing_key(tmp_path):
    # Task 4 fix round 1: int_position_value_before has no row for a position whose value is not known; never '(empty)'
    con = facts.open_db(clearing_db.make(tmp_path / "v.duckdb",
                                         int_position_value_before=[("A", "c-1", "fair_value", "(empty)")]))
    assert facts.value_before(con, "A", "c-2") == {}
    assert facts.value_before(con, "A", "c-1") == {"fair_value": "(empty)"}


def test_changed_fields_with_a_quote_in_the_path(tmp_path):
    folder = tmp_path / "o'brien"
    folder.mkdir()
    base, trial = _base(folder / "b.duckdb"), _base(folder / "t.duckdb", value="4.5")
    (row,) = facts.changed_fields(base, trial, "0000000001")
    assert row["after"]["value"] == "4.5"
    assert facts.check_schema(base) == []


def test_sql_text_doubles_a_quote():
    assert facts.sql_text("C:/a/o'b.duckdb") == "'C:/a/o''b.duckdb'"


def test_check_schema_reports_a_missing_or_unopenable_database(tmp_path):
    (missing,) = facts.check_schema(tmp_path / "nope.duckdb")
    assert missing.startswith("database:")
    bad = tmp_path / "bad.duckdb"
    bad.write_bytes(b"not a database")
    errors = facts.check_schema(bad)
    assert len(errors) == 1 and errors[0].startswith("database:")
