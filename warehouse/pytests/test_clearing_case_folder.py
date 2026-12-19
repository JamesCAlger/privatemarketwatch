import csv
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import case_folder, facts, package, requests, settings  # noqa: E402
import clearing_db  # noqa: E402

F = "int_rate_bound_finding:aaaa"
ALLOWED_FILES = {"finding.json", "rows.csv", "value_before.csv", "page.json", "tags.json", "rows_to_read.csv", "form.json",
                 "README.txt"}


def _csv(path):
    with open(path, newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def _header(path):
    with open(path, newline="", encoding="utf-8") as fh:
        return next(csv.reader(fh))


# --- the plan's tests (Task 6 step 3) -----------------------------------------------------------------------------------------

def test_the_folder_holds_exactly_the_allowed_files(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert {p.name for p in out.iterdir()} == ALLOWED_FILES
    assert json.loads((out / "finding.json").read_text())["kind"] == "disposable_citation"


def test_the_draw_is_fixed_by_batch_and_finding(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=25)   # 25 finding rows, fair values 1..25
    a = case_folder.build(db, F, tmp_path / "a", batch_id="b1", settings=settings.load())
    b = case_folder.build(db, F, tmp_path / "b", batch_id="b1", settings=settings.load())
    c = case_folder.build(db, F, tmp_path / "c", batch_id="b2", settings=settings.load())
    drawn = (a / "rows_to_read.csv").read_text()
    assert drawn == (b / "rows_to_read.csv").read_text() and drawn.count("\n") == 21  # header + 20
    assert drawn != (c / "rows_to_read.csv").read_text()


def test_a_folder_inside_the_repository_is_refused(tmp_path):
    with pytest.raises(ValueError, match="outside the repository"):
        case_folder.build(clearing_db.example_db(tmp_path / "b.duckdb"), F, case_folder.WAREHOUSE / "x", batch_id="b1",
                          settings=settings.load())


def test_requests_serve_only_the_funds_filings(tmp_path):
    served = tmp_path / "served"
    common = dict(cik="0000000001", accessions_allowed={"A"}, baseline_db=clearing_db.example_db(tmp_path / "b.duckdb"),
                  filed_dir=clearing_db.example_filed(tmp_path / "filed"), served_dir=served)
    assert requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 40}, **common)["rows"]
    assert "refused" in requests.serve({"kind": "filing_rows", "accession": "B", "row_from": 1, "row_to": 2}, **common)
    assert "refused" in requests.serve({"kind": "run_records"}, **common)
    assert len(list(served.iterdir())) == 3


# --- the contents of each file ------------------------------------------------------------------------------------------------

def test_each_file_holds_what_the_brief_lists(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    finding = json.loads((out / "finding.json").read_text())
    assert list(finding) == ["finding_id", "check", "cik", "report_date", "summary", "field", "reason_or_group", "kind"]
    assert finding["finding_id"] == F and finding["field"] == "basis_spread"
    (row,) = _csv(out / "rows.csv")
    assert (row["accession"], row["context_id"], row["report_date"], row["issuer"]) == ("A", "c-1", "2026-03-31", "Acme Corp")
    assert _csv(out / "value_before.csv") == [{"accession": "A", "context_id": "c-1", "field": "basis_spread", "value_before": "5.0"}]
    page = json.loads((out / "page.json").read_text())
    assert page["A|c-1"]["cells"] == ["Acme Corp", "First lien", "S+450", "1,000"]
    assert page["A|c-1"]["footnotes"] == [{"footnote_key": "A|7", "label": 7, "text": "Non-accrual"}]
    tags = json.loads((out / "tags.json").read_text())
    assert tags["A|c-1"]["tags"][0]["concept"] == "us-gaap:Spread"
    assert tags["A|c-1"]["field_read"] == {"spread": {"value_filed": "0.0450", "printed_text": "S+450", "unit": "pure",
                                                      "decimals": "4"}}
    assert _csv(out / "rows_to_read.csv") == [{"accession": "A", "context_id": "c-1", "report_date": "2026-03-31"}]
    assert json.loads((out / "form.json").read_text()) == package.template(F)   # one definition of the form (Task 7)
    readme = (out / "README.txt").read_text()
    assert "`request` is the only way to more material" in readme
    assert readme.count("\n") == 1   # one paragraph
    for name in ("finding.json", "rows.csv", "value_before.csv", "page.json", "tags.json", "rows_to_read.csv", "form.json"):
        assert name in readme


def test_rows_csv_has_every_observation_column(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    con = facts.open_db(db)
    columns = facts.observation_columns(con)
    con.close()
    assert _header(out / "rows.csv") == ["accession", "context_id", "report_date"] + [
        c for c in columns if c not in ("accession", "context_id", "report_date")]


def test_a_position_whose_value_before_is_not_known_has_no_line(tmp_path):
    # facts.value_before gives no key where the value cannot be known; the folder must not invent '(empty)' or any text for it
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=2)
    con = __import__("duckdb").connect(str(db))
    con.execute("delete from int_position_value_before where context_id = 'c-2'")
    con.close()
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert _csv(out / "value_before.csv") == [{"accession": "A", "context_id": "c-1", "field": "basis_spread", "value_before": "5.0"}]
    assert "no known value before" in (out / "README.txt").read_text()


def test_no_value_before_at_all_gives_a_header_only_file(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", value_before=False)
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert (out / "value_before.csv").read_text(encoding="utf-8") == "accession,context_id,field,value_before\n"


def test_a_finding_without_rows_still_builds_and_says_so(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=0)
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert {p.name for p in out.iterdir()} == ALLOWED_FILES
    assert json.loads((out / "finding.json").read_text())["summary"] == "s"
    assert _csv(out / "rows.csv") == [] and _csv(out / "rows_to_read.csv") == [] and _csv(out / "value_before.csv") == []
    assert _header(out / "rows.csv")[:3] == ["accession", "context_id", "report_date"] and len(_header(out / "rows.csv")) > 3
    assert json.loads((out / "page.json").read_text()) == {} and json.loads((out / "tags.json").read_text()) == {}
    assert "no position rows" in (out / "README.txt").read_text()


def test_a_position_not_placed_on_the_page_still_has_its_entries(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=2)
    con = __import__("duckdb").connect(str(db))
    con.execute("delete from int_page_position where context_id = 'c-2'")
    con.execute("delete from stg_filed_fact where context_id = 'c-2'")
    con.close()
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    page = json.loads((out / "page.json").read_text())
    assert page["A|c-2"]["row_index"] is None and page["A|c-2"]["cells"] == []
    assert json.loads((out / "tags.json").read_text())["A|c-2"]["tags"] == []


def test_non_ascii_text_survives_exactly(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    con = __import__("duckdb").connect(str(db))
    con.execute("update int_observation set issuer = 'Soci\u00e9t\u00e9 G\u00e9n\u00e9rale'")
    con.execute("update stg_filed_document_row set cells = ['Soci\u00e9t\u00e9 \u2013 A']")
    con.close()
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert _csv(out / "rows.csv")[0]["issuer"] == "Soci\u00e9t\u00e9 G\u00e9n\u00e9rale"
    raw = (out / "page.json").read_bytes()
    assert raw.isascii() and json.loads(raw)["A|c-1"]["cells"] == ["Soci\u00e9t\u00e9 \u2013 A"]


def test_non_ascii_printed_text_round_trips_byte_exact_in_the_csv_files(tmp_path):
    # ruling (fix round 1): the three CSV files are UTF-8 so printed text reaches the agent byte for byte
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    issuer = "Soci\u00e9t\u00e9 G\u00e9n\u00e9rale \u2013 Tranche\u00a0B \u20ac"
    before = "\u00e9\u2013\u00a0x"
    con = __import__("duckdb").connect(str(db))
    con.execute("update int_observation set issuer = ?", [issuer])
    con.execute("update int_position_value_before set value_before = ?", [before])
    con.close()
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert issuer.encode("utf-8") in (out / "rows.csv").read_bytes()
    assert ("A,c-1,basis_spread," + before + "\n").encode("utf-8") in (out / "value_before.csv").read_bytes()
    assert case_folder.CSV_ENCODING == "utf-8"
    readme = (out / "README.txt").read_text(encoding="ascii")
    assert "The three .csv files are UTF-8" in readme
    for name in ("finding.json", "page.json", "tags.json", "form.json", "README.txt"):
        assert (out / name).read_bytes().isascii(), name


def test_the_readme_says_why_positions_have_no_value_before(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=3)
    con = __import__("duckdb").connect(str(db))
    con.execute("delete from int_position_value_before where context_id in ('c-2', 'c-3')")
    con.execute("delete from int_observation where context_id = 'c-3'")
    con.close()
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    readme = (out / "README.txt").read_text()
    assert "2 of the 3 positions of this finding have no line in value_before.csv" in readme
    assert "1 of those are not among the fund's observation rows" in readme
    assert readme.count("\n") == 1
    full = case_folder.build(clearing_db.example_db(tmp_path / "f.duckdb"), F, tmp_path / "full", batch_id="b1",
                             settings=settings.load())
    assert "have no line in value_before.csv" not in (full / "README.txt").read_text()


# --- the draw -----------------------------------------------------------------------------------------------------------------

def test_the_draw_takes_the_ten_largest_at_the_latest_date(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=25)
    out = case_folder.build(db, F, tmp_path / "a", batch_id="b1", settings=settings.load())
    keys = {r["context_id"] for r in _csv(out / "rows_to_read.csv")}
    assert {"c-%d" % n for n in range(16, 26)} <= keys and len(keys) == 20


def test_all_rows_are_drawn_when_there_are_few(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", rows=20)
    out = case_folder.build(db, F, tmp_path / "a", batch_id="b1", settings=settings.load())
    assert len(_csv(out / "rows_to_read.csv")) == 20


def test_the_largest_are_taken_at_the_latest_date_only():
    s = settings.load()
    rows = [{"accession": "A", "context_id": f"old-{i}", "report_date": "2025-12-31"} for i in range(15)]
    rows += [{"accession": "A", "context_id": f"new-{i:02d}", "report_date": "2026-03-31"} for i in range(15)]
    fair = {("A", f"old-{i}"): 1e9 for i in range(15)}          # huge, but at the earlier date
    fair.update({("A", f"new-{i:02d}"): float(i) for i in range(15)})
    fair[("A", "new-03")] = None                                 # no fair value counts as the smallest
    got = case_folder.draw(rows, fair, "b1", F, s)
    keys = {r["context_id"] for r in got}
    assert {f"new-{i:02d}" for i in range(5, 15)} <= keys
    assert len(got) == s["c3_largest"] + s["c3_random"] and got == sorted(got, key=lambda r: (r["accession"], r["context_id"]))
    import hashlib
    import random
    seed = int(hashlib.sha256(f"b1|{F}".encode()).hexdigest()[:16], 16)
    rest = sorted([r for r in rows if r["context_id"] not in {f"new-{i:02d}" for i in range(5, 15)}],
                  key=lambda r: (r["accession"], r["context_id"]))
    expected = {r["context_id"] for r in random.Random(seed).sample(rest, s["c3_random"])}
    assert keys - {f"new-{i:02d}" for i in range(5, 15)} == expected


# --- refusals and isolation ---------------------------------------------------------------------------------------------------

def test_an_unknown_finding_is_refused(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb")
    with pytest.raises(ValueError, match="no such finding"):
        case_folder.build(db, "nope:x", tmp_path / "case", batch_id="b1", settings=settings.load())
    assert not (tmp_path / "case").exists() and not (tmp_path / "case.partial").exists()


def test_the_repository_root_itself_is_refused(tmp_path):
    with pytest.raises(ValueError, match="outside the repository"):
        case_folder.build(clearing_db.example_db(tmp_path / "b.duckdb"), F, case_folder.REPO / "case", batch_id="b1",
                          settings=settings.load())


def test_an_existing_folder_is_refused(tmp_path):
    (tmp_path / "case").mkdir()
    with pytest.raises(ValueError, match="already exists"):
        case_folder.build(clearing_db.example_db(tmp_path / "b.duckdb"), F, tmp_path / "case", batch_id="b1",
                          settings=settings.load())


def test_a_failed_build_leaves_no_folder(tmp_path, monkeypatch):
    db = clearing_db.example_db(tmp_path / "b.duckdb")

    def boom(_):
        raise RuntimeError("form failed")
    monkeypatch.setattr(case_folder, "_form", boom)
    with pytest.raises(RuntimeError):
        case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    assert list(tmp_path.iterdir()) == [db]


def test_nothing_of_another_fund_is_in_the_folder(tmp_path):
    db = clearing_db.example_db(tmp_path / "b.duckdb", other_fund=True)
    out = case_folder.build(db, F, tmp_path / "case", batch_id="b1", settings=settings.load())
    text = "".join(p.read_text(encoding="utf-8") for p in out.iterdir())
    assert "Other Fund Issuer" not in text and "0000000002" not in text


def test_the_case_folder_module_names_no_model():
    # every query lives in facts.py (plan decision 2)
    for name in ("case_folder.py", "guard.py", "requests.py"):
        text = (case_folder.WAREHOUSE / "scripts" / "clearing" / name).read_text(encoding="utf-8")
        for table in clearing_db.TABLES:
            assert table not in text, (name, table)
        assert "select " not in text.lower()
