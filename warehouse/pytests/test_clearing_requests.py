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


@pytest.mark.parametrize("row_to, n, truncated", [(199, 200, False), (200, 200, True), (100000, 200, True), (5, 6, False)])
def test_filing_rows_are_capped_at_200_and_say_so(tmp_path, row_to, n, truncated):
    folder = tmp_path / "filed" / "cik=0000000001" / "accession=A"
    folder.mkdir(parents=True)
    import duckdb
    con = duckdb.connect()
    con.execute(f"copy (select i as row_index, 1 as table_index, ['r' || i] as cells from range(0, 300) t(i)) "
                f"to '{(folder / 'document_row.parquet').as_posix()}' (format parquet)")
    con.close()
    got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 0, "row_to": row_to},
                         **_common(tmp_path / "x", filed_dir=tmp_path / "filed"))
    assert (len(got["rows"]), got["truncated"], got["rows"][0]["row_index"]) == (n, truncated, 0)


def test_filing_text_finds_blocks_and_footnotes(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "filing_text", "accession": "A", "contains": "non-accrual"}, **common)
    assert [m["where"] for m in got["matches"]] == ["text_block", "footnote"]
    assert got["matches"][1]["label"] == 7
    assert requests.serve({"kind": "filing_text", "accession": "A", "contains": "zzz"}, **common)["matches"] == []


@pytest.mark.parametrize("blocks, notes, n, truncated", [(30, 5, 20, True), (20, 0, 20, False), (21, 0, 20, True),
                                                         (19, 1, 20, False), (19, 2, 20, True), (3, 1, 4, False)])
def test_filing_text_is_capped_at_20_and_says_so(tmp_path, blocks, notes, n, truncated):
    db = clearing_db.make(tmp_path / "t.duckdb", stg_filed_text_block=[("A", i, "see note %d" % i) for i in range(blocks)],
                          int_footnote_printed=[("A", "A|%d" % i, i, "see note") for i in range(notes)])
    got = requests.serve({"kind": "filing_text", "accession": "A", "contains": "see note"}, **_common(tmp_path, baseline_db=db))
    assert (len(got["matches"]), got["truncated"]) == (n, truncated)


def test_fund_rows_are_the_funds_own_only(tmp_path):
    common = _common(tmp_path)
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)["rows"]
    assert {r["issuer"] for r in got} == {"Acme Corp"} and {r["cik"] for r in got} == {"0000000001"}
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": "acme"}, **common)["rows"]
    assert len(got) == 1
    assert requests.serve({"kind": "fund_rows", "report_date": "2026-03-31", "issuer_contains": "other"}, **common)["rows"] == []


@pytest.mark.parametrize("rows, n, truncated", [(200, 200, False), (201, 200, True), (250, 200, True)])
def test_fund_rows_are_capped_at_200_and_say_so(tmp_path, rows, n, truncated):
    big = clearing_db.make(tmp_path / "big.duckdb")   # rows inserted in one statement: executemany of 200+ rows is slow
    import duckdb
    con = duckdb.connect(str(big))
    con.execute("insert into int_observation select 'A', 'c-' || i, '0000000001', date '2026-03-31', i, 'Acme Corp' "
                "from range(1, ? + 1) t(i)", [rows])
    con.execute("insert into int_observation values ('Z', 'z-1', '0000000002', date '2026-03-31', 1.0, 'Other')")
    con.close()
    common = _common(tmp_path, baseline_db=big)
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)
    assert (len(got["rows"]), got["truncated"]) == (n, truncated)


def test_more_than_999_traces_keep_counting(tmp_path):
    served = tmp_path / "served"
    served.mkdir()
    for n in (998, 999, 1000):
        (served / f"{n:03d}.json").write_text("{}", encoding="ascii")
    (served / "notes.json").write_text("{}", encoding="ascii")   # not a trace name: ignored
    requests.serve({"kind": "nope"}, **_common(tmp_path))
    assert (served / "1001.json").is_file()


def test_concurrent_serves_never_share_a_trace(tmp_path):
    import threading
    common = _common(tmp_path)
    errors = []

    def one(i):
        try:
            requests.serve({"kind": "nope", "i": i}, **common)
        except Exception as exc:  # noqa: BLE001
            errors.append(exc)
    threads = [threading.Thread(target=one, args=(i,)) for i in range(40)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert errors == []
    traces = sorted((tmp_path / "served").iterdir())
    assert len(traces) == 40
    assert sorted(json.loads(p.read_text())["request"]["i"] for p in traces) == list(range(40))


def test_a_trace_taken_by_another_serve_is_skipped_not_overwritten(tmp_path, monkeypatch):
    served = tmp_path / "served"
    common = _common(tmp_path)
    real_open = open
    state = {"raced": False}

    def racing_open(path, mode="r", *args, **kwargs):
        if mode == "x" and not state["raced"]:   # another serve creates this very name first
            state["raced"] = True
            with real_open(path, "x", encoding="ascii") as fh:
                fh.write('{"other": true}\n')
        return real_open(path, mode, *args, **kwargs)
    monkeypatch.setattr("builtins.open", racing_open)
    requests.serve({"kind": "nope"}, **common)
    monkeypatch.undo()
    assert json.loads((served / "001.json").read_text()) == {"other": True}
    assert "refused" in json.loads((served / "002.json").read_text())["answer"]


def test_a_trace_failure_keeps_the_original_error(tmp_path, monkeypatch):
    folder = tmp_path / "filed" / "cik=0000000001" / "accession=A"
    folder.mkdir(parents=True)
    (folder / "document_row.parquet").write_bytes(b"not parquet")
    common = _common(tmp_path / "x", filed_dir=tmp_path / "filed")

    def no_trace(*args, **kwargs):
        raise PermissionError("served folder is read-only")
    monkeypatch.setattr(requests, "_trace", no_trace)
    with pytest.raises(Exception) as info:
        requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 1, "row_to": 2}, **common)
    assert not isinstance(info.value, PermissionError)
    assert any("PermissionError" in note for note in getattr(info.value, "__notes__", []))


@pytest.mark.parametrize("cik", ["1", "000000001", "00000000011", "../000000001", "000000000a", "0000000001\n", 1, None,
                                 "\u0660" * 10])
def test_a_cik_that_is_not_ten_digits_is_refused(tmp_path, cik):
    common = _common(tmp_path, cik=cik)
    got = requests.serve({"kind": "fund_rows", "report_date": "2026-03-31"}, **common)
    assert set(got) == {"refused"}


@pytest.mark.parametrize("allowed", ["A", b"A", ["A", 3]])
def test_accessions_allowed_as_one_text_is_refused(tmp_path, allowed):
    # set("A") would be {"A"} and set("AB") {"A", "B"}: a text must never be read as a set of characters
    got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 40},
                         **_common(tmp_path, accessions_allowed=allowed))
    assert set(got) == {"refused"}


def test_accessions_allowed_may_be_any_collection(tmp_path):
    common = _common(tmp_path)
    for allowed in (["A"], ("A",), frozenset({"A"}), (a for a in ["A"])):
        got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 40},
                             **dict(common, accessions_allowed=allowed))
        assert got["rows"], allowed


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


@pytest.mark.parametrize("allowed", [None, 5])
def test_accessions_allowed_that_is_not_a_collection_is_refused(tmp_path, allowed):
    got = requests.serve({"kind": "filing_rows", "accession": "A", "row_from": 40, "row_to": 40},
                         **_common(tmp_path, accessions_allowed=allowed))
    assert set(got) == {"refused"}
