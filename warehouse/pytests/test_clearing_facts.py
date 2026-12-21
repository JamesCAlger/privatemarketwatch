import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import facts  # noqa: E402
import clearing_db  # noqa: E402

F = "int_rate_bound_finding:aaaa"


def _base(path, value="5.0"):
    return clearing_db.example_db(path, value=value)


def test_finding_rows_and_attributes(tmp_path):
    con = facts.open_db(_base(tmp_path / "b.duckdb"))
    assert facts.finding(con, F)["kind"] == "disposable_citation"
    assert facts.finding_rows(con, F) == [{"accession": "A", "context_id": "c-1", "report_date": "2026-03-31"}]
    assert facts.finding(con, "nope:x") is None


def test_report_dates_of_the_funds_filings_only(tmp_path):
    con = facts.open_db(clearing_db.example_db(tmp_path / "b.duckdb", rows=2, other_fund=True))
    assert facts.report_dates(con, "0000000001") == {"A": "2026-03-31"}
    assert facts.report_dates(con, "0000000009") == {}


def test_changed_fields_sees_a_new_value(tmp_path):
    base, trial = _base(tmp_path / "b.duckdb"), _base(tmp_path / "t.duckdb", value="4.5")
    (row,) = facts.changed_fields(base, trial, "0000000001")
    assert (row["field"], row["before"]["value"], row["after"]["value"]) == ("spread", "5.0", "4.5")
    assert facts.changed_fields(base, base, "0000000001") == []


def test_rows_fields_gives_every_field_of_each_row_with_dates_as_text(tmp_path):
    fields = [("A", "c-1", "0000000001", "2026-03-31", "maturity_date", "2030-01-31", None, "2030-01-31", "read", "r", "R1;R2",
               None)]
    con = facts.open_db(clearing_db.example_db(tmp_path / "b.duckdb", rows=2, fields=fields))
    got = facts.rows_fields(con, [("A", "c-1"), ("A", "c-2"), ("A", "nope")])
    assert sorted(got[("A", "c-1")]) == ["maturity_date", "spread"]
    assert got[("A", "c-1")]["maturity_date"] == {"value": "2030-01-31", "value_num": None, "value_date": "2030-01-31",
                                                   "status": "read", "reason": "r", "rule_id": "R1;R2"}
    assert sorted(got[("A", "c-2")]) == ["spread"] and got[("A", "nope")] == {}
    assert facts.rows_fields(con, []) == {}


def test_row_page_and_location_text(tmp_path):
    con = facts.open_db(_base(tmp_path / "b.duckdb"))
    page = facts.row_page(con, "A", "c-1")
    assert page["cells"] == ["Acme Corp", "First lien", "S+450", "1,000"]
    assert page["footnotes"] == [{"footnote_key": "A|7", "label": 7, "text": "Non-accrual"}]
    assert facts.location_text(con, "A", "row", "40") == "Acme Corp | First lien | S+450 | 1,000"
    assert facts.location_text(con, "A", "footnote", "A|7") == "Non-accrual"
    assert ("A", "row", "40") in facts.finding_locations(con, F)
    assert ("A", "footnote", "A|7") in facts.finding_locations(con, F)


def test_check_findings_gives_each_finding_of_a_check_with_its_rows(tmp_path):
    con = facts.open_db(clearing_db.example_db(tmp_path / "b.duckdb", rows=2, findings=[("x:1", "int_rate_bound_finding"), "y:1"],
                                               finding_rows=[("y:1", "c", "A", "c-1")]))
    assert facts.check_findings(con, "0000000001", "int_rate_bound_finding") == {F: {("A", "c-1"), ("A", "c-2")}, "x:1": set()}
    assert facts.check_findings(con, "0000000001", "c") == {"y:1": {("A", "c-1")}}
    assert facts.check_findings(con, "0000000009", "c") == {}


def test_row_locations_equal_the_finding_locations_of_the_same_rows(tmp_path):
    path = clearing_db.example_db(tmp_path / "b.duckdb", rows=3)
    con = clearing_db.duckdb.connect(str(path))
    con.execute("insert into int_position_heading values ('A', 'c-2', 38, 'First lien debt')")
    con.execute("delete from ledger_finding_row where context_id = 'c-3'")
    con.close()
    con = facts.open_db(path)
    keys = [(r["accession"], r["context_id"]) for r in facts.finding_rows(con, F)]
    assert keys == [("A", "c-1"), ("A", "c-2")]
    assert facts.row_locations(con, keys) == facts.finding_locations(con, F)
    assert ("A", "row", "38") in facts.row_locations(con, keys) and ("A", "row", "42") not in facts.row_locations(con, keys)
    assert facts.row_locations(con, [("A", "c-3")]) == {("A", "row", "42"), ("A", "footnote", "A|7")}
    assert facts.row_locations(con, []) == set()


def test_location_positions_names_each_positions_kind(tmp_path):
    path = clearing_db.example_db(tmp_path / "b.duckdb", rows=2)
    con = clearing_db.duckdb.connect(str(path))
    con.execute("insert into int_position_heading values ('A', 'c-1', 41, 'Loans')")  # c-2's printed row is c-1's heading
    con.close()
    con = facts.open_db(path)
    try:
        assert facts.location_positions(con, "A", "row", "40") == {"c-1": {"printed_row"}}
        assert facts.location_positions(con, "A", "row", "41") == {"c-1": {"heading"}, "c-2": {"printed_row"}}
        assert facts.location_positions(con, "A", "footnote", "A|7") == {"c-1": {"footnote"}, "c-2": {"footnote"}}
        assert facts.location_positions(con, "A", "text_block", "1") == {}
        assert facts.location_positions(con, "A", "row", "x") == {}
        assert facts.location_positions(con, "Z", "row", "40") == {}
    finally:
        con.close()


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


def test_the_many_row_facts_equal_the_one_row_facts(tmp_path):
    # the case folder reads rows_page, rows_tags, rows_field_read and rows_value_before; each must give, per key, exactly what
    # its one-row function gives, including a position not placed, with no tag and with no value before
    import duckdb
    path = clearing_db.example_db(tmp_path / "b.duckdb", rows=4)
    con = duckdb.connect(str(path))
    con.execute("delete from int_page_position where context_id = 'c-2'")
    con.execute("delete from stg_filed_fact where context_id = 'c-3'")
    con.execute("delete from int_position_value_before where context_id = 'c-4'")
    con.execute("insert into int_position_heading values ('A', 'c-1', 38, 'First lien'), ('A', 'c-1', 37, 'Software')")
    con.execute("insert into stg_filed_fact values ('A', 'g1', 'us-gaap:Other', 'c-1', 'usd', null, 5.0, '0')")
    # cases that exist in production (fix round 2: no duplicate (accession, row_index) of the document rows, tests
    # filed_document_row_key_unique, and no duplicate (accession, context_id, field) read, int_field_read_key_unique):
    # a position placed on several rows (baseline_int_page_position_several_rows), and three tags equal on concept, value
    # text and displayed text but not on unit, decimals or scale
    con.execute("insert into int_page_position values ('A', 'c-3', 3, 44), ('A', 'c-3', 3, 41)")
    con.execute("insert into stg_filed_fact values ('A', 't1', 'us-gaap:Tie', 'c-4', 'usd', 'x', 1.0, '2'), "
                "('A', 't2', 'us-gaap:Tie', 'c-4', 'eur', 'x', 1.0, '0'), ('A', 't3', 'us-gaap:Tie', 'c-4', 'usd', 'x', 1.0, '0')")
    con.execute("insert into stg_filed_fact_placement values ('A', 't1', 'X', '3'), ('A', 't2', 'X', '0'), ('A', 't3', 'X', '6')")
    con.close()
    con = facts.open_db(path)
    keys = [("A", f"c-{i}") for i in range(1, 6)]   # c-5 does not exist
    pages, tags = facts.rows_page(con, keys), facts.rows_tags(con, keys)
    reads, before = facts.rows_field_read(con, keys), facts.rows_value_before(con, keys)
    assert set(pages) == set(tags) == set(reads) == set(before) == set(keys)
    for a, c in keys:
        assert pages[(a, c)] == facts.row_page(con, a, c)
        assert tags[(a, c)] == facts.row_tags(con, a, c)
        assert reads[(a, c)] == facts.field_read(con, a, c)
        assert before[(a, c)] == facts.value_before(con, a, c)
    assert pages[("A", "c-2")]["row_index"] is None and tags[("A", "c-3")] == [] and before[("A", "c-4")] == {}
    assert (pages[("A", "c-3")]["row_index"], pages[("A", "c-3")]["cells"][0]) == (41, "Acme Corp")   # the first of 41, 42, 44
    assert [(t["unit_id"], t["decimals"], t["scale"]) for t in tags[("A", "c-4") ] if t["concept"] == "us-gaap:Tie"] == [
        ("eur", "0", "0"), ("usd", "0", "6"), ("usd", "2", "3")]
    assert len(pages[("A", "c-1")]["headings"]) == 2 and len(tags[("A", "c-1")]) == 2
    assert facts.rows_page(con, []) == {} and facts.rows_tags(con, []) == {}
    con.close()


def test_observation_keys_match_on_two_columns_not_a_joined_text(tmp_path):
    # fix round 1: 'A|x' + 'y' and 'A' + 'x|y' join to the same text; only the asked pair may come back
    path = clearing_db.make(tmp_path / "o.duckdb", int_observation=[
        ("A|x", "y", "0000000001", "2026-03-31", 1.0, "one"), ("A", "x|y", "0000000001", "2026-03-31", 2.0, "two")])
    con = facts.open_db(path)
    assert [r["issuer"] for r in facts.observation_full(con, "0000000001", [("A", "x|y")])] == ["two"]
    assert [r["issuer"] for r in facts.observation_rows(con, "0000000001", [("A|x", "y")])] == ["one"]
    assert facts.observation_full(con, "0000000002", [("A", "x|y")]) == []
    con.close()


def test_sql_text_doubles_a_quote():
    assert facts.sql_text("C:/a/o'b.duckdb") == "'C:/a/o''b.duckdb'"


def test_check_schema_reports_a_missing_or_unopenable_database(tmp_path):
    (missing,) = facts.check_schema(tmp_path / "nope.duckdb")
    assert missing.startswith("database:")
    bad = tmp_path / "bad.duckdb"
    bad.write_bytes(b"not a database")
    errors = facts.check_schema(bad)
    assert len(errors) == 1 and errors[0].startswith("database:")
