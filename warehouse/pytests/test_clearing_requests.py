import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import requests  # noqa: E402
import clearing_db  # noqa: E402


def _common(tmp_path, **over):
    tmp_path.mkdir(parents=True, exist_ok=True)
    kw = dict(cik="0000000001", accessions_allowed={"A"}, baseline_db=clearing_db.example_db(tmp_path / "b.duckdb", other_fund=True),
              filed_dir=clearing_db.example_filed(tmp_path / "filed"), served_dir=tmp_path / "served")
    kw.update(over)
    return kw


def test_filing_rows_come_from_the_funds_parquet(tmp_path):
    got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 41}, **_common(tmp_path))
    assert [(r["row_index"], r["table_index"], r["cells"][0]) for r in got["rows"]] == [(40, 3, "Acme Corp"), (41, 3, "Beta Inc")]


def test_another_funds_filing_is_refused_even_when_listed(tmp_path):
    # Z is a filing of fund 0000000002: listed by mistake in accessions_allowed, it is still not a folder of this fund
    common = _common(tmp_path, accessions_allowed={"A", "Z"})
    for kind in ({"kind": "filing_rows", "accession": "Z", "row_from": 40, "row_to": 41},
                 {"kind": "filing_text", "accession": "Z", "contains": "non-accrual"}):
        assert "refused" in requests.serve(kind, **common)


def test_a_filing_of_the_fund_not_in_the_allowed_set_is_refused(tmp_path):
    common = _common(tmp_path, accessions_allowed=set())
    assert "refused" in requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 41}, **common)


@pytest.mark.parametrize("bad", [
    {"kind": "filing_rows", "accession": "A", "row_from": 1},
    {"kind": "filing_rows", "accession": "A", "row_from": 1, "row_to": 2, "extra": 1},
    {"kind": "filing_rows", "accession": "A", "row_from": "x", "row_to": 2},
    {"kind": "filing_rows", "accession": "A", "row_from": True, "row_to": 2},
    {"kind": "filing_rows", "accession": "A", "row_from": 5, "row_to": 2},
    {"kind": "filing_rows", "accession": "../A", "row_from": 1, "row_to": 2},
    {"kind": "filing_rows", "accession": "..", "row_from": 1, "row_to": 2},
    {"kind": "filing_text", "accession": "A"},
    {"kind": "filing_text", "accession": "A", "contains": "   "},
    {"kind": "fund_rows", "report_date": "2026/03/31"},
    {"kind": "fund_rows", "report_date": "2026-02-30"},
    {"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": 3},
    {"kind": "fund_rows", "report_date": "2026-03-31", "cik": "0000000002"},
    {"kind": "run_records"},
    {"kind": "case_folder", "finding_id": "x"},
    {}, {"kind": 5}, [], "filing_rows",
])
def test_requests_refuse_missing_extra_and_odd_keys(tmp_path, bad):
    assert set(requests.serve(bad, **_common(tmp_path))) == {"refused"}


def test_filing_rows_are_capped_at_200(tmp_path):
    folder = tmp_path / "filed" / "cik=0000000001" / "accession=A"
    folder.mkdir(parents=True)
    import duckdb
    con = duckdb.connect()
    con.execute(f"copy (select i as row_index, 1 as table_index, ['r' || i] as cells from range(0, 300) t(i)) "
                f"to '{(folder / 'document_row.parquet').as_posix()}' (format parquet)")
    con.close()
    got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 0, "row_to": 100000},
                         **_common(tmp_path / "x", filed_dir=tmp_path / "filed"))
    assert len(got["rows"]) == 200 and got["rows"][0]["row_index"] == 0


def test_filing_text_finds_blocks_and_footnotes(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "filing_text", "accession": "A", "contains": "non-accrual"}, **common)
    assert [m["where"] for m in got["matches"]] == ["text_block", "footnote"]
    assert got["matches"][1]["label"] == 7
    assert requests.serve({"kind": "filing_text", "accession": "A", "contains": "zzz"}, **common)["matches"] == []


def test_filing_text_is_capped_at_20(tmp_path):
    db = clearing_db.make(tmp_path / "t.duckdb", stg_filed_text_block=[("A", i, "see note %d" % i) for i in range(30)],
                          int_footnote_printed=[("A", "A|%d" % i, i, "see note") for i in range(5)])
    got = requests.serve({"kind": "filing_text", "accession": "A", "contains": "see note"}, **_common(tmp_path, baseline_db=db))
    assert len(got["matches"]) == 20


def test_fund_rows_are_the_funds_own_only(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)["rows"]
    assert {r["issuer"] for r in got} == {"Acme Corp"} and {r["cik"] for r in got} == {"0000000001"}
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": "acme"}, **common)["rows"]
    assert len(got) == 1
    assert requests.serve({"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": "other"}, **common)["rows"] == []


def test_fund_rows_are_capped_at_200(tmp_path):
    common = _common(tmp_path, baseline_db=clearing_db.example_db(tmp_path / "big.duckdb", rows=250))
    assert len(requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)["rows"]) == 200


def test_an_answer_and_its_request_are_traced(tmp_path):
    common = _common(tmp_path)
    requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)
    requests.serve({"kind": "nope"}, **common)
    first, second = sorted((tmp_path / "served").iterdir())
    assert first.name == "001.json" and second.name == "002.json"
    rec = json.loads(first.read_text())
    assert rec["request"]["kind"] == "fund_rows" and "rows" in rec["answer"]
    assert "refused" in json.loads(second.read_text())["answer"]
    assert first.read_bytes().isascii()


def test_a_failing_answer_is_traced_and_raised(tmp_path):
    folder = tmp_path / "filed" / "cik=0000000001" / "accession=A"
    folder.mkdir(parents=True)
    (folder / "document_row.parquet").write_bytes(b"not parquet")
    common = _common(tmp_path / "x", filed_dir=tmp_path / "filed", served_dir=tmp_path / "served")
    with pytest.raises(Exception):
        requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 1, "row_to": 2}, **common)
    (trace,) = (tmp_path / "served").iterdir()
    assert "error" in json.loads(trace.read_text())["answer"]
