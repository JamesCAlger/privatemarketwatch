import csv
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import case_folder, requests, settings  # noqa: E402
import clearing_db  # noqa: E402

F = "int_rate_bound_finding:aaaa"
ALLOWED_FILES = {"finding.json", "rows.csv", "value_before.csv", "page.json", "tags.json", "rows_to_read.csv", "form.json",
                 "README.txt"}


def _csv(path):
    with open(path, newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def test_the_folder_holds_exactly_the_allowed_files(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert {p.name for p in out.iterdir()} == ALLOWED_FILES
    assert json.loads((out / "finding.json").read_text())["kind"] == "disposable_citation"
    finding = json.loads((out / "finding.json").read_text())
    assert set(finding) == {"finding_id", "check", "cik", "report_date", "summary", "field", "reason_or_group", "kind"}
    (row,) = _csv(out / "rows.csv")
    assert (row["accession"], row["context_id"], row["issuer"]) == ("A", "c-1", "Acme Corp")
    assert _csv(out / "value_before.csv") == [{"accession": "A", "context_id": "c-1", "field": "basis_spread", "value_before": "5.0"}]
    page = json.loads((out / "page.json").read_text())
    assert page["A|c-1"]["cells"][0] == "Acme Corp"
    tags = json.loads((out / "tags.json").read_text())
    assert set(tags["A|c-1"]) == {"tags", "field_read"}
    assert "request" in (out / "README.txt").read_text()
    assert json.loads((out / "form.json").read_text())["finding_id"] == F


def test_a_position_with_no_value_before_is_marked_not_given_a_value(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", value_before=False)
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert _csv(out / "value_before.csv") == [{"accession": "A", "context_id": "c-1", "field": "",
                                               "value_before": case_folder.NO_VALUE_BEFORE}]
    assert "cannot be corrected by a warehouse correction yet" in case_folder.NO_VALUE_BEFORE


def test_the_draw_is_fixed_by_batch_and_finding(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=25)
    a = case_folder.build(db, F, tmp_path / "a", batch_id="b1", settings=settings.load())
    b = case_folder.build(db, F, tmp_path / "b", batch_id="b1", settings=settings.load())
    c = case_folder.build(db, F, tmp_path / "c", batch_id="b2", settings=settings.load())
    drawn = (a / "rows_to_read.csv").read_text()
    assert drawn == (b / "rows_to_read.csv").read_text() and drawn.count("\n") == 21
    assert drawn != (c / "rows_to_read.csv").read_text()
    keys = [r["context_id"] for r in _csv(a / "rows_to_read.csv")]
    assert {"c-25", "c-16"} <= set(keys)   # the ten largest by fair value are always drawn
    assert {"c-%d" % n for n in range(16, 26)} <= set(keys)


def test_all_rows_are_drawn_when_there_are_few(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=20)
    out = case_folder.build(db, F, tmp_path / "a", batch_id="b1", settings=settings.load())
    assert len(_csv(out / "rows_to_read.csv")) == 20


def test_a_finding_without_rows_still_builds_and_says_so(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=0)
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert {p.name for p in out.iterdir()} == ALLOWED_FILES
    assert json.loads((out / "finding.json").read_text())["summary"] == "s"
    assert _csv(out / "rows.csv") == [] and _csv(out / "rows_to_read.csv") == []
    assert "no position rows" in (out / "README.txt").read_text()


def test_an_unknown_finding_is_refused(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    with pytest.raises(ValueError, match="no such finding"):
        case_folder.build(db, "nope:x", tmp_path / "case", batch_id="b1", settings=settings.load())


def test_a_folder_inside_the_repository_is_refused(tmp_path):
    with pytest.raises(ValueError, match="outside the repository"):
        case_folder.build(clearing_db.example_db(tmp_path / "b.duckdb"), F, case_folder.WAREHOUSE / "x", batch_id="b1",
                          settings=settings.load())


def test_an_existing_folder_is_refused(tmp_path):
    (tmp_path / "case").mkdir()
    with pytest.raises(ValueError, match="already exists"):
        case_folder.build(clearing_db.example_db(tmp_path / "b.duckdb"), F, tmp_path / "case", batch_id="b1",
                          settings=settings.load())


def test_nothing_of_another_fund_or_other_runs_is_in_the_folder(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", other_fund=True)
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    text = "".join(p.read_text(encoding="utf-8") for p in out.iterdir())
    assert "Other Fund Issuer" not in text and "0000000002" not in text


def _common(tmp_path, **over):
    kw = dict(cik="0000000001", accessions_allowed={"A"}, baseline_db=clearing_db.example_db(tmp_path / "b.duckdb", other_fund=True),
              filed_dir=clearing_db.example_filed(tmp_path / "filed"), served_dir=tmp_path / "served")
    kw.update(over)
    return kw


def test_requests_serve_only_the_funds_filings(tmp_path):
    common = _common(tmp_path)
    assert requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 40}, **common)["rows"]
    assert "refused" in requests.serve({"kind": "filing_rows", "accession": "B", "row_from": 1, "row_to": 2}, **common)
    assert "refused" in requests.serve({"kind": "run_records"}, **common)
    assert len(list((tmp_path / "served").iterdir())) == 3


def test_requests_refuse_missing_extra_and_odd_keys(tmp_path):
    common = _common(tmp_path)
    for bad in [{"kind": "filing_rows", "accession": "A", "row_from": 1},
                {"kind": "filing_rows", "accession": "A", "row_from": 1, "row_to": 2, "extra": 1},
                {"kind": "filing_rows", "accession": "A", "row_from": "x", "row_to": 2},
                {"kind": "filing_rows", "accession": "A", "row_from": 5, "row_to": 2},
                {"kind": "filing_rows", "accession": "../A", "row_from": 1, "row_to": 2},
                {"kind": "filing_text", "accession": "A"},
                {"kind": "fund_rows", "report_date": "2026/03/31"},
                {}, {"kind": 5}]:
        assert "refused" in requests.serve(bad, **common), bad


def test_filing_rows_are_capped_at_200(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 0, "row_to": 100000}, **common)
    assert len(got["rows"]) <= 200
    assert got["rows"][0]["cells"][0] == "Acme Corp"


def test_filing_text_finds_blocks_and_footnotes(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "filing_text", "accession": "A", "contains": "non-accrual"}, **common)
    assert [m["where"] for m in got["matches"]] == ["text_block", "footnote"]
    assert requests.serve({"kind": "filing_text", "accession": "A", "contains": "zzz"}, **common)["matches"] == []
    assert "refused" in requests.serve({"kind": "filing_text", "accession": "A", "contains": ""}, **common)


def test_fund_rows_are_the_funds_own_only(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)["rows"]
    assert {r["issuer"] for r in got} == {"Acme Corp"}
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": "acme"}, **common)["rows"]
    assert len(got) == 1
    assert requests.serve({"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": "other"}, **common)["rows"] == []


def test_an_answer_and_its_request_are_traced(tmp_path):
    common = _common(tmp_path)
    requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)
    requests.serve({"kind": "nope"}, **common)
    first, second = sorted((tmp_path / "served").iterdir())
    assert first.name == "001.json" and second.name == "002.json"
    rec = json.loads(first.read_text())
    assert rec["request"]["kind"] == "fund_rows" and "rows" in rec["answer"]
    assert "refused" in json.loads(second.read_text())["answer"]
