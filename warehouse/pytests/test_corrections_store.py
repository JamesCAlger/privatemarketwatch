import pytest

from readings_loader import CORRECTION_COLUMNS, LoadError, content_id, corrections_store as cs

FUND = "0000000001"


def _row(**over):
    row = {c: "" for c in CORRECTION_COLUMNS}
    row.update(cik=FUND, report_date="2026-03-31", accession="0000000001-26-000001", context_id="c-1", field="cost",
               value="100", kind="value", store="row_corrections", evidence='a "quote", and\na second line',
               source_file="row_corrections.csv")
    row.update(over)
    row["correction_id"] = content_id(row, CORRECTION_COLUMNS, "correction_id")
    return row


def test_round_trip_keeps_every_column_and_id(tmp_path):
    rows = [_row(), _row(context_id="c-2", value="")]
    cs.write_fund(tmp_path / f"{FUND}.csv", rows)
    cs.write_copied_ids(tmp_path, [FUND])
    got, rules, hashes = cs.read_store(tmp_path, [FUND])
    assert sorted(got, key=lambda r: r["context_id"]) == rows
    assert rules == [] and list(hashes) == [f"{FUND}.csv"]


def test_missing_fund_file_stops_the_load(tmp_path):
    with pytest.raises(LoadError, match="no corrections file"):
        cs.read_store(tmp_path, [FUND])


def test_row_of_another_fund_stops_the_load(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(cik="0000000002")])
    with pytest.raises(LoadError, match="another fund"):
        cs.read_store(tmp_path, [FUND])


def test_changed_header_stops_the_load(tmp_path):
    (tmp_path / f"{FUND}.csv").write_text("cik,field\n", encoding="utf-8")
    with pytest.raises(LoadError, match="columns"):
        cs.read_store(tmp_path, [FUND])


def test_row_without_a_field_stops_the_load(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(field="")])
    with pytest.raises(LoadError, match="empty field"):
        cs.read_store(tmp_path, [FUND])


def test_a_row_keyed_by_a_production_row_id_stops_the_load(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(context_id="", row_id="r1")])
    with pytest.raises(LoadError, match="row of its own"):
        cs.read_store(tmp_path, [FUND])


# The copy script (scripts/corrections_copy.py): small production files in tmp_path, invented fund.
ROW_HEADER = ("cik,report_date,accession_number,bdc_investment_identifier,field,value,reason,source_evidence,author,"
              "date_added,src_context_id\n")


def _copy_script():
    import importlib.util
    from pathlib import Path
    path = Path(__file__).resolve().parents[1] / "scripts" / "corrections_copy.py"
    spec = importlib.util.spec_from_file_location("corrections_copy", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _production(tmp_path, value="100"):
    overrides = tmp_path / "overrides"
    overrides.mkdir(exist_ok=True)
    line = f"1,2026-03-31,0000000001-26-000001,Acme,cost,{value},why,where,me,2026-11-01,c-1\n"
    (overrides / "row_corrections.csv").write_text(ROW_HEADER + line, encoding="utf-8")
    (overrides / "row_corrections_by_context.csv").write_text(ROW_HEADER, encoding="utf-8")
    (overrides / "agent_b2_corrections").mkdir(exist_ok=True)
    (overrides / "agent_investigate_rules").mkdir(exist_ok=True)
    scope = tmp_path / "scope.json"
    scope.write_text('{"findings_scope": {"ciks": ["%s"]}}' % FUND, encoding="utf-8")
    return ["--overrides", str(overrides), "--store", str(tmp_path / "store"), "--scope-file", str(scope)]


def test_copy_twice_stops_with_already_taken(tmp_path, capsys):
    script, args = _copy_script(), _production(tmp_path)
    assert script.main(["copy", *args]) == 0
    assert "copied 1 corrections and 0 rules" in capsys.readouterr().out
    with pytest.raises(SystemExit, match="already taken"):
        script.main(["copy", *args])


def test_check_is_clean_after_the_copy_and_names_an_edited_correction(tmp_path, capsys):
    script, args = _copy_script(), _production(tmp_path)
    assert script.main(["copy", *args]) == 0
    assert script.main(["check", *args]) == 0
    _production(tmp_path, value="999")
    capsys.readouterr()
    assert script.main(["check", *args]) == 1
    out = capsys.readouterr().out
    assert "new in production: 0000000001 correction " in out and "gone from production: 0000000001 correction " in out


NEW = dict(store="warehouse", expected_value="0.5", evidence="page 12", reason="tag scaled wrongly",
           author="agent:r1", date_added="2026-12-20", source_file="corrections", identifier="Acme")


def test_a_new_correction_with_everything_loads(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(**NEW)])
    assert len(cs.read_store(tmp_path, [FUND])[0]) == 1


@pytest.mark.parametrize("missing", ["context_id", "expected_value", "evidence", "reason", "author", "date_added"])
def test_a_new_correction_without_a_required_cell_stops_the_load(tmp_path, missing):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(**{**NEW, missing: ""})])
    with pytest.raises(LoadError, match=missing):
        cs.read_store(tmp_path, [FUND])


@pytest.mark.parametrize("missing", ["expected_value", "evidence", "reason"])
def test_a_new_correction_with_a_cell_of_spaces_stops_the_load(tmp_path, missing):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(**{**NEW, missing: "   "})])
    with pytest.raises(LoadError, match=missing):
        cs.read_store(tmp_path, [FUND])


def test_a_new_correction_of_another_kind_stops_the_load(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row(**{**NEW, "kind": "evidence"})])
    with pytest.raises(LoadError, match="kind value"):
        cs.read_store(tmp_path, [FUND])


def test_a_copied_correction_needs_no_old_value(tmp_path):
    cs.write_fund(tmp_path / f"{FUND}.csv", [_row()])
    cs.write_copied_ids(tmp_path, [FUND])
    assert len(cs.read_store(tmp_path, [FUND])[0]) == 1
