"""The closure gates (slice 7 Part 2, plan Task 10). Started in Task 9 with the two quote checks gate F9 uses. For each gate C1 to
C6: a case that must pass, the cases that must fail, the not_applicable case of a finding with no rows, and input that was not
measured (no database, a finding the database does not hold, no draw). Every database is written under tmp_path."""
import copy
import sys
from pathlib import Path

import duckdb
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import case_folder, events, facts, gates, gates_close, package, settings  # noqa: E402
import clearing_db  # noqa: E402

F_ID = clearing_db.F_ID
ALL_IDS = ("C1", "C2", "C3", "C4", "C5", "C6")
ROW_GATES = ("C1", "C2", "C3", "C4", "C6")  # not_applicable on a finding with no rows


def _con(tmp_path):
    return facts.open_db(clearing_db.example_db(tmp_path / "b.duckdb", rows=2, other_fund_page=True))


def _quote(accession="A", where="row", index="40", text="S+450"):
    return {"accession": accession, "where": where, "index": index, "text": text}


def test_quote_is_real(tmp_path):
    con = _con(tmp_path)
    assert gates_close.quote_is_real(con, _quote(), ["A"])[0]
    assert gates_close.quote_is_real(con, _quote(text="First   lien |\n S+450"), ["A"])[0]  # white space runs made one space
    assert gates_close.quote_is_real(con, _quote(where="footnote", index="A|7", text="Non-accrual"), ["A"])[0]
    ok, ev = gates_close.quote_is_real(con, _quote(text="S+475"), ["A"])
    assert not ok and "not in the text" in ev["why"]
    ok, ev = gates_close.quote_is_real(con, _quote(accession="Z"), ["A"])  # a filing not among the finding's (another fund's)
    assert not ok and "not among" in ev["why"]
    assert not gates_close.quote_is_real(con, _quote(index="99"), ["A"])[0]  # no such row
    assert not gates_close.quote_is_real(con, _quote(where="page"), ["A"])[0]
    assert not gates_close.quote_is_real(con, _quote(text="   "), ["A"])[0]
    con.close()


def test_a_quote_needs_two_characters_that_are_not_white_space(tmp_path):
    path = clearing_db.example_db(tmp_path / "b.duckdb")
    con = clearing_db.duckdb.connect(str(path))
    con.execute("insert into stg_filed_text_block values ('A', 2, 'The rate is 5% fixed.')")
    con.close()
    con = facts.open_db(path)
    assert gates_close.QUOTE_MIN_CHARS == 2
    assert gates_close.quote_is_real(con, _quote(where="text_block", index="2", text="5%"), ["A"])[0]
    assert gates_close.quote_is_real(con, _quote(text="S+"), ["A"])[0]
    for short in ("5", " 4 ", "S\n"):
        ok, ev = gates_close.quote_is_real(con, _quote(text=short), ["A"])
        assert not ok and "fewer than 2" in ev["why"]
    con.close()


def test_quote_is_about_rows(tmp_path):
    con = _con(tmp_path)
    assert gates_close.quote_is_about_rows(con, _quote(), [("A", "c-1")])[0]
    assert gates_close.quote_is_about_rows(con, _quote(where="footnote", index="A|7"), [{"accession": "A", "context_id": "c-1"}])[0]
    ok, ev = gates_close.quote_is_about_rows(con, _quote(index="41"), [("A", "c-1")])  # another row of the same filing
    assert not ok and ["A", "row", "40"] in ev["locations"]
    assert not gates_close.quote_is_about_rows(con, _quote(accession="Z"), [("A", "c-1")])[0]  # a filing not among the rows'
    assert not gates_close.quote_is_about_rows(con, _quote(), [])[0]
    con.close()


# --- the closure gates ----------------------------------------------------------------------------------------------------------

def _sql(path, *statements):
    con = duckdb.connect(str(path))
    for s in statements:
        con.execute(s)
    con.close()


def _db(tmp_path, rows=2, sql=(), **kw):
    """The example database: finding F_ID (kind disposable_citation) with rows A/c-1..c-<rows> printed on rows 40.., footnote A|7,
    text block 1, and the other fund's filing Z with z-1 printed on its row 40 as 'S+450' too."""
    Path(tmp_path).mkdir(parents=True, exist_ok=True)
    path = clearing_db.example_db(tmp_path / "base.duckdb", rows=rows, other_fund_page=True, **kw)
    if sql:
        _sql(path, *sql)
    return path


def _row(ctx_id, fits=True, accession="A", note=""):
    return {"accession": accession, "context_id": ctx_id, "fits": fits, "note": note}


def _pkg(rows=2, quote=None, rows_read=None, cls="as_filed"):
    pkg = package.template(F_ID)
    pkg.update(outcome="close", notes="n", close={
        "class": cls, "quote": quote if quote is not None else _quote(),
        "rows_read": rows_read if rows_read is not None else [_row(f"c-{i}") for i in range(1, rows + 1)]})
    return pkg


def cctx(tmp_path, rows=2, *, db=None, drawn="all", pkg=None, batch_id="b1", finding=None, **pkg_kw):
    """A CloseContext over the example database. drawn='all' draws every finding row (what the case folder draws for at most 20,
    whatever the batch_id)."""
    db = db if db is not None else _db(tmp_path, rows=rows)
    if drawn == "all":
        drawn = [("A", f"c-{i}") for i in range(1, rows + 1)]
    return gates_close.CloseContext(finding=finding or {"finding_id": F_ID}, pkg=pkg or _pkg(rows, **pkg_kw), base_db=db,
                                    drawn=drawn, settings=settings.load(), batch_id=batch_id)


def _r(fn, c):
    res = fn(c)
    assert res.gate == fn.gate_id and res.result in gates.RESULTS
    return res


def _no_rows_ctx(tmp_path, **kw):
    return cctx(tmp_path, rows=0, drawn=[], pkg=_pkg(rows_read=[_row("c-1")], **kw))


def test_the_good_closure_passes_every_gate(tmp_path):
    c = cctx(tmp_path)
    results = [_r(fn, c) for fn in gates_close.ALL]
    assert [r.gate for r in results] == list(ALL_IDS)
    assert [r.result for r in results] == ["pass"] * 6, [(r.gate, r.evidence) for r in results if r.result != "pass"]
    assert gates.all_passed(results)


# --- amendment 1: nothing reads as passed on input that was not measured ---------------------------------------------------------

@pytest.mark.parametrize("gid", ALL_IDS)
def test_every_gate_fails_without_a_database(tmp_path, gid):
    c = cctx(tmp_path, db=tmp_path / "missing.duckdb")
    res = _r(gates_close.BY_ID[gid], c)
    assert res.result == "fail" and "not measured" in res.evidence["why"]


@pytest.mark.parametrize("gid", ALL_IDS)
def test_every_gate_fails_a_finding_the_database_does_not_hold(tmp_path, gid):
    c = cctx(tmp_path, finding={"finding_id": "int_rate_bound_finding:zzzz"})
    res = _r(gates_close.BY_ID[gid], c)
    assert res.result == "fail" and "not in the baseline database" in res.evidence["why"]


@pytest.mark.parametrize("gid", ALL_IDS)
def test_every_gate_fails_an_unreadable_database(tmp_path, gid):
    bad = tmp_path / "bad.duckdb"
    bad.write_text("not a database", encoding="ascii")
    c = cctx(tmp_path, db=bad)
    with pytest.raises(Exception):  # facts.open_db raises; gates.run_gates turns that into a fail (tested below)
        gates_close.BY_ID[gid](c)
    (res,) = gates.run_gates([gates_close.BY_ID[gid]], c, batch_dir=tmp_path / "runs", batch_id="b1", cik="0000000001",
                             finding_id=F_ID, attempt=1)
    assert res.result == "fail"


@pytest.mark.parametrize("gid", ROW_GATES)
def test_the_row_gates_are_not_applicable_on_a_finding_with_no_rows(tmp_path, gid):
    res = _r(gates_close.BY_ID[gid], _no_rows_ctx(tmp_path))
    assert res.result == "not_applicable" and "no position rows" in res.evidence["why"]


def test_c5_runs_on_a_finding_with_no_rows_and_the_closure_still_does_not_pass(tmp_path):
    c = _no_rows_ctx(tmp_path)
    assert _r(gates_close.c5_kind_and_class, c).result == "pass"
    results = [_r(fn, c) for fn in gates_close.ALL]
    assert not gates.all_passed(results)  # five not_applicable gates: a finding with no rows is never closed by the gates


def test_a_missing_draw_fails_c3(tmp_path):
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, drawn=None))
    assert res.result == "fail" and "rows_to_read.csv" in res.evidence["why"]


@pytest.mark.parametrize("gid", ("C1", "C2", "C3", "C4", "C5", "C6"))
def test_a_package_with_no_close_part_fails(tmp_path, gid):
    pkg = _pkg()
    pkg["close"] = None
    assert _r(gates_close.BY_ID[gid], cctx(tmp_path, pkg=pkg)).result == "fail"


# --- C1 -------------------------------------------------------------------------------------------------------------------------

def test_c1_passes_a_quote_of_the_findings_row_and_of_its_footnote(tmp_path):
    assert _r(gates_close.c1_quote_is_real, cctx(tmp_path / "a")).result == "pass"
    c = cctx(tmp_path / "b", quote=_quote(where="footnote", index="A|7", text="Non-accrual"))
    assert _r(gates_close.c1_quote_is_real, c).result == "pass"


def test_c1_fails_a_quote_not_in_the_rows_text(tmp_path):
    res = _r(gates_close.c1_quote_is_real, cctx(tmp_path, quote=_quote(text="S+475")))
    assert res.result == "fail" and "not in the text" in res.evidence["why"]


def test_c1_fails_a_quote_from_another_funds_filing(tmp_path):
    # Z's row 40 prints 'S+450' too: the text is real, but it is another fund's filing
    res = _r(gates_close.c1_quote_is_real, cctx(tmp_path, quote=_quote(accession="Z")))
    assert res.result == "fail" and "not among" in res.evidence["why"] and res.evidence["accessions"] == ["A"]


def test_c1_fails_another_funds_accession_even_when_it_is_a_finding_rows(tmp_path):
    db = _db(tmp_path, sql=[f"insert into ledger_finding_row values ('{F_ID}', 'int_rate_bound_finding', '0000000001', 'Z', "
                            "'z-1', date '2026-03-31')"])
    res = _r(gates_close.c1_quote_is_real, cctx(tmp_path, db=db, drawn=[("A", "c-1"), ("A", "c-2"), ("Z", "z-1")],
                                               quote=_quote(accession="Z")))
    assert res.result == "fail" and res.evidence["accessions"] == ["A"]


@pytest.mark.parametrize("text", ["5", " 4 ", ""])
def test_c1_fails_a_quote_shorter_than_the_minimum(tmp_path, text):
    _sql(_db(tmp_path), "insert into stg_filed_text_block values ('A', 2, 'Rate 5 and 4 percent')")
    res = _r(gates_close.c1_quote_is_real, cctx(tmp_path, db=tmp_path / "base.duckdb",
                                               quote=_quote(where="text_block", index="2", text=text)))
    assert res.result == "fail" and "fewer than" in res.evidence["why"]


# --- C2 -------------------------------------------------------------------------------------------------------------------------

def test_c2_passes_a_finding_rows_printed_row_and_footnote(tmp_path):
    assert _r(gates_close.c2_quote_is_about, cctx(tmp_path / "a")).result == "pass"
    c = cctx(tmp_path / "b", quote=_quote(where="footnote", index="A|7", text="Non-accrual"))
    assert _r(gates_close.c2_quote_is_about, c).result == "pass"


def test_c2_fails_a_row_of_the_same_filing_that_is_not_a_finding_row(tmp_path):
    # c-2 stays printed on row 41 of filing A but is no longer a row of the finding
    db = _db(tmp_path, sql=[f"delete from ledger_finding_row where finding_id = '{F_ID}' and context_id = 'c-2'"])
    c = cctx(tmp_path, db=db, drawn=[("A", "c-1")], quote=_quote(index="41"), rows_read=[_row("c-1")])
    assert _r(gates_close.c1_quote_is_real, c).result == "pass"  # the text is real ...
    res = _r(gates_close.c2_quote_is_about, c)  # ... but not about the finding's rows
    assert res.result == "fail" and ["A", "row", "40"] in res.evidence["locations"]


def test_c2_fails_a_text_block_and_another_funds_row(tmp_path):
    c = cctx(tmp_path / "a", quote=_quote(where="text_block", index="1", text="non-accrual status"))
    assert _r(gates_close.c1_quote_is_real, c).result == "pass"
    assert _r(gates_close.c2_quote_is_about, c).result == "fail"
    assert _r(gates_close.c2_quote_is_about, cctx(tmp_path / "b", quote=_quote(accession="Z"))).result == "fail"


HEADING = ["insert into int_position_heading values ('A', 'c-1', 39, 'Senior secured loans')",
           "insert into int_position_heading values ('A', 'c-2', 39, 'Senior secured loans')",
           "insert into stg_filed_document_row values ('A', 39, 3, ['Senior secured loans'])"]
NOT_A_FINDING_ROW = f"delete from ledger_finding_row where finding_id = '{F_ID}' and context_id = 'c-2'"


def test_c2_fails_a_quote_on_a_finding_row_the_agent_did_not_read(tmp_path):
    # row 41 is c-2's printed row, c-2 is a finding row, but rows_read lists only c-1
    c = cctx(tmp_path, drawn=[("A", "c-1")], quote=_quote(index="41"), rows_read=[_row("c-1")])
    res = _r(gates_close.c2_quote_is_about, c)
    assert res.result == "fail" and res.evidence["why"] == "quote_not_on_a_row_read"
    assert res.evidence["rows_of_place"] == [["A", "c-2"]] and res.evidence["kind"] == ["printed_row"]


def test_c2_fails_a_quote_on_a_row_read_that_does_not_fit(tmp_path):
    c = cctx(tmp_path, quote=_quote(index="41"), rows_read=[_row("c-1"), _row("c-2", fits=False)])
    res = _r(gates_close.c2_quote_is_about, c)
    assert res.result == "fail" and res.evidence["why"] == "quote_not_on_a_row_read"


def test_c2_passes_a_quote_on_the_printed_row_of_a_row_read(tmp_path):
    c = cctx(tmp_path, drawn=[("A", "c-1")], quote=_quote(index="40"), rows_read=[_row("c-1")])
    res = _r(gates_close.c2_quote_is_about, c)
    assert res.result == "pass" and res.evidence["kind"] == ["printed_row"]
    assert res.evidence["rows_read_of_place"] == [["A", "c-1"]] and res.evidence["shared_with_outside"] == 0


def test_c2_passes_a_heading_and_a_footnote_of_a_row_read_and_names_their_kind(tmp_path):
    db = _db(tmp_path, sql=HEADING)
    for quote, kind in ((_quote(index="39", text="Senior secured"), "heading"),
                        (_quote(where="footnote", index="A|7", text="Non-accrual"), "footnote")):
        c = cctx(tmp_path, db=db, quote=quote, rows_read=[_row("c-1"), _row("c-2")])
        res = _r(gates_close.c2_quote_is_about, c)
        assert res.result == "pass" and res.evidence["kind"] == [kind]
        assert res.evidence["rows_of_place"] == [["A", "c-1"], ["A", "c-2"]] and res.evidence["rows_of_place_total"] == 2


def test_c2_counts_the_positions_outside_the_finding_that_share_the_place(tmp_path):
    # c-2 is no longer a finding row: the heading and the footnote are shared with one position outside the finding
    db = _db(tmp_path, sql=HEADING + [NOT_A_FINDING_ROW])
    for quote in (_quote(index="39", text="Senior secured"), _quote(where="footnote", index="A|7", text="Non-accrual")):
        res = _r(gates_close.c2_quote_is_about, cctx(tmp_path, db=db, drawn=[("A", "c-1")], quote=quote,
                                                     rows_read=[_row("c-1")]))
        assert res.result == "pass" and res.evidence["shared_with_outside"] == 1
        assert res.evidence["rows_of_place"] == [["A", "c-1"]]


def test_c2_caps_the_rows_of_a_place_and_gives_the_total(tmp_path):
    c = cctx(tmp_path, rows=25, drawn=None, quote=_quote(where="footnote", index="A|7", text="Non-accrual"))
    res = _r(gates_close.c2_quote_is_about, c)
    assert res.result == "pass" and res.evidence["rows_of_place_total"] == 25
    assert len(res.evidence["rows_of_place"]) == gates_close.LOCATION_ROWS_CAP


def test_c2_names_a_text_block_as_such(tmp_path):
    res = _r(gates_close.c2_quote_is_about, cctx(tmp_path, quote=_quote(where="text_block", index="1", text="non-accrual")))
    assert res.result == "fail" and res.evidence["kind"] == ["text_block"]


def test_the_quote_check_of_f9_gives_the_place_evidence_and_keeps_its_answer(tmp_path):
    db = _db(tmp_path, sql=HEADING)
    con = facts.open_db(db)
    try:
        ok, ev = gates_close.quote_is_about_rows(con, _quote(index="39", text="Senior"), [("A", "c-1")])
        assert ok and ev["kind"] == ["heading"] and ev["shared_with_outside"] == 1  # c-2 shares the heading
        ok, ev = gates_close.quote_is_about_rows(con, _quote(where="footnote", index="A|7"), [("A", "c-1")])
        assert ok and ev["kind"] == ["footnote"] and ev["shared_with_outside"] == 1
        ok, ev = gates_close.quote_is_about_rows(con, _quote(index="41"), [("A", "c-1")])  # c-2's row: still not about c-1
        assert not ok and ev["kind"] == ["none"] and ev["shared_with_outside"] == 1
    finally:
        con.close()


# --- C3 -------------------------------------------------------------------------------------------------------------------------

def test_c3_passes_when_every_drawn_row_is_read(tmp_path):
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path))
    assert res.result == "pass" and res.evidence["drawn"] == 2 and res.evidence["drawn_not_read"] == []


def test_c3_fails_when_one_drawn_row_is_not_read(tmp_path):
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows_read=[_row("c-1")]))
    assert res.result == "fail" and res.evidence["drawn_not_read"] == [["A", "c-2"]]


@pytest.mark.parametrize("key", [{"context_id": " c-2"}, {"context_id": "C-2"}, {"accession": "a"}, {"context_id": "c-2 "}])
def test_c3_compares_rows_read_exactly(tmp_path, key):
    rows_read = [_row("c-1"), dict(_row("c-2"), **key)]
    assert _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows_read=rows_read)).result == "fail"


def test_c3_fails_a_drawn_row_listed_twice_with_conflicting_fits(tmp_path):
    rows_read = [_row("c-1"), _row("c-2"), _row("c-2", fits=False)]
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows_read=rows_read))
    assert res.result == "fail" and res.evidence["conflicting_fits"] == [["A", "c-2"]]
    rows_read = [_row("c-1"), _row("c-2"), _row("c-2", note="again")]  # the same fits twice is no conflict
    assert _r(gates_close.c3_drawn_rows_read, cctx(tmp_path / "b", rows_read=rows_read)).result == "pass"


def test_c3_fails_an_empty_draw_for_a_finding_with_rows(tmp_path):
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, drawn=[]))
    assert res.result == "fail" and any("empty" in e for e in res.evidence["errors"])


def test_c3_fails_a_draw_holding_a_row_that_is_not_the_findings(tmp_path):
    drawn = [("A", "c-1"), ("A", "c-2"), ("Z", "z-1")]
    rows_read = [_row("c-1"), _row("c-2"), _row("z-1", accession="Z")]
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, drawn=drawn, rows_read=rows_read))
    assert res.result == "fail" and res.evidence["drawn_not_finding_rows"] == [["Z", "z-1"]]


# final review M2: C3 never trusts a draw it was handed without drawing it again: batch_id is required
@pytest.mark.parametrize("batch_id", [None, ""])
def test_c3_fails_without_a_batch_id_even_on_the_case_folders_own_draw(tmp_path, batch_id):
    db = _db(tmp_path, rows=25)
    drawn = _big_draw(db, "b1", 25)  # the true draw of batch b1, every drawn row read
    rows_read = [_row(c) for _, c in drawn]
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows=25, db=db, drawn=drawn, rows_read=rows_read,
                                                  batch_id=batch_id))
    assert res.result == "fail" and "no batch_id" in res.evidence["why"]


def test_a_close_context_needs_a_batch_id_argument(tmp_path):
    with pytest.raises(TypeError, match="batch_id"):
        gates_close.CloseContext(finding={"finding_id": F_ID}, pkg=_pkg(), base_db=tmp_path / "x.duckdb", drawn=[])


def test_c3_fails_a_draw_of_fewer_than_every_row_when_all_must_be_read(tmp_path):
    # two rows (at most c3_read_all_up_to): a draw of one row is a stale or edited draw, even when that row is read
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, drawn=[("A", "c-1")], rows_read=[_row("c-1")]))
    assert res.result == "fail" and any("every row" in e for e in res.evidence["errors"])


def _big_draw(db, batch_id, rows):
    con = facts.open_db(db)
    try:
        dated = facts.finding_rows(con, F_ID)
        fair = {(o["accession"], o["context_id"]): o["fair_value"]
                for o in facts.observation_rows(con, "0000000001", [(r["accession"], r["context_id"]) for r in dated])}
    finally:
        con.close()
    drawn = case_folder.draw(dated, fair, batch_id, F_ID, settings.load())
    assert len(dated) == rows and len(drawn) == 20
    return [(r["accession"], r["context_id"]) for r in drawn]


def test_c3_draws_again_with_the_batch_and_passes_the_case_folders_draw(tmp_path):
    db = _db(tmp_path, rows=25)
    drawn = _big_draw(db, "b1", 25)
    rows_read = [_row(c) for _, c in drawn]  # only the drawn rows: enough for C3
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows=25, db=db, drawn=drawn, rows_read=rows_read, batch_id="b1"))
    assert res.result == "pass", res.evidence


def test_c3_fails_a_draw_the_case_folder_would_not_make(tmp_path):
    db = _db(tmp_path, rows=25)
    drawn = _big_draw(db, "b1", 25)
    left_out = sorted({("A", f"c-{i}") for i in range(1, 26)} - set(drawn))
    swapped = sorted(drawn[1:] + [left_out[0]])  # a convenient row in place of a drawn one, still 20 finding rows
    rows_read = [_row(c) for _, c in swapped]
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows=25, db=db, drawn=swapped, rows_read=rows_read, batch_id="b1"))
    assert res.result == "fail" and any("case folder makes" in e for e in res.evidence["errors"])


def test_c3_redraw_agrees_with_a_real_case_folders_rows_to_read(tmp_path):
    from clearing import trial
    db = _db(tmp_path, rows=30)
    case = case_folder.build(db, F_ID, tmp_path / "case", batch_id="b7", settings=settings.load())
    drawn = trial._drawn(case)  # the file the case folder wrote, read as the trial reads it
    assert len(drawn) == 20
    rows_read = [_row(c, accession=a) for a, c in drawn]
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows=30, db=db, drawn=drawn, rows_read=rows_read, batch_id="b7"))
    assert res.result == "pass", res.evidence
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows=30, db=db, drawn=drawn, rows_read=rows_read[1:], batch_id="b7"))
    assert res.result == "fail" and res.evidence["drawn_not_read"] == [list(drawn[0])]
    # the draw of another batch is another draw: the redraw notices
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, rows=30, db=db, drawn=drawn, rows_read=rows_read, batch_id="b8"))
    assert res.result == "fail" and any("case folder makes" in e for e in res.evidence["errors"])


# --- C4 -------------------------------------------------------------------------------------------------------------------------

def test_c4_passes_when_every_row_fits(tmp_path):
    assert _r(gates_close.c4_rows_fit, cctx(tmp_path)).result == "pass"


@pytest.mark.parametrize("fits", [False, "true", 1, None, "missing"])
def test_c4_fails_one_row_that_does_not_fit_exactly_true(tmp_path, fits):
    second = _row("c-2", fits=fits)
    if fits == "missing":
        del second["fits"]
    res = _r(gates_close.c4_rows_fit, cctx(tmp_path, rows_read=[_row("c-1"), second]))
    assert res.result == "fail" and res.evidence["not_fitting_total"] == 1 and res.evidence["not_fitting"][0]["index"] == 1


def test_c4_fails_an_empty_rows_read(tmp_path):
    assert _r(gates_close.c4_rows_fit, cctx(tmp_path, rows_read=[])).result == "fail"


# --- C5 -------------------------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("kind", ["disposable", "disposable_citation"])
def test_c5_passes_a_disposable_kind_and_a_seed_class(tmp_path, kind):
    db = _db(tmp_path, sql=[f"update ledger_finding_attribute set kind = '{kind}'"])
    for cls in sorted(package.DISPOSITION_CLASSES):
        assert _r(gates_close.c5_kind_and_class, cctx(tmp_path, db=db, cls=cls)).result == "pass"


@pytest.mark.parametrize("kind", ["fix_only", "owner", "to_confirm", None])
def test_c5_fails_a_kind_that_cannot_be_disposed(tmp_path, kind):
    value = "null" if kind is None else f"'{kind}'"
    db = _db(tmp_path, sql=[f"update ledger_finding_attribute set kind = {value}"])
    res = _r(gates_close.c5_kind_and_class, cctx(tmp_path, db=db))
    assert res.result == "fail" and res.evidence["kind"] == kind


@pytest.mark.parametrize("cls", ["wrong_class", "As_Filed", "as_filed ", None, ["as_filed"]])
def test_c5_fails_a_class_that_is_not_in_the_seed(tmp_path, cls):
    assert _r(gates_close.c5_kind_and_class, cctx(tmp_path, cls=cls)).result == "fail"


def test_c5_reads_the_kind_from_the_baseline_database_only(tmp_path):
    db = _db(tmp_path, sql=["update ledger_finding_attribute set kind = 'owner'"])
    finding = {"finding_id": F_ID, "kind": "disposable"}  # what a caller or a case folder might say: never read
    pkg = _pkg()
    pkg["kind"] = "disposable"
    assert _r(gates_close.c5_kind_and_class, cctx(tmp_path, db=db, finding=finding, pkg=pkg)).result == "fail"
    db2 = _db(tmp_path / "b")
    finding = {"finding_id": F_ID, "kind": "owner"}
    assert _r(gates_close.c5_kind_and_class, cctx(tmp_path, db=db2, finding=finding)).result == "pass"


def test_c5_fails_a_package_for_another_finding(tmp_path):
    pkg = _pkg()
    pkg["finding_id"] = "int_rate_bound_finding:bbbb"
    assert _r(gates_close.c5_kind_and_class, cctx(tmp_path, pkg=pkg)).result == "fail"


# --- C6 -------------------------------------------------------------------------------------------------------------------------

def test_c6_passes_and_lists_the_rows_read_and_not_read_with_counts(tmp_path):
    res = _r(gates_close.c6_coverage_stated, cctx(tmp_path, rows=3, rows_read=[_row("c-3"), _row("c-1"), _row("c-1")]))
    assert res.result == "pass"
    ev = res.evidence
    assert ev["rows_read"] == [["A", "c-1"], ["A", "c-3"]] and ev["rows_not_read"] == [["A", "c-2"]]
    assert (ev["finding_rows"], ev["rows_read_count"], ev["rows_not_read_count"]) == (3, 2, 1)


def test_c6_fails_a_row_read_that_is_not_a_finding_row(tmp_path):
    rows_read = [_row("c-1"), _row("c-2"), _row("z-1", accession="Z")]
    res = _r(gates_close.c6_coverage_stated, cctx(tmp_path, rows_read=rows_read))
    assert res.result == "fail" and res.evidence["rows_read_not_finding_rows"] == [["Z", "z-1"]]


@pytest.mark.parametrize("rows_read", [[], "c-1", [["A", "c-1"]]])
def test_c6_fails_an_empty_or_malformed_rows_read(tmp_path, rows_read):
    assert _r(gates_close.c6_coverage_stated, cctx(tmp_path, rows_read=rows_read)).result == "fail"


# --- the runner and all_passed --------------------------------------------------------------------------------------------------

def test_run_gates_writes_six_event_rows(tmp_path):
    bdir = tmp_path / "runs" / "b1"
    results = gates.run_gates(gates_close.ALL, cctx(tmp_path), batch_dir=bdir, batch_id="b1", cik="0000000001", finding_id=F_ID,
                              attempt=1)
    rows = [r for r in events.read_events(bdir) if r["segment"] == "gate"]
    assert [r["name"] for r in rows] == list(ALL_IDS) and [r["outcome"] for r in rows] == ["pass"] * 6
    assert gates.all_passed(results)


def test_all_passed_needs_every_gate_to_pass():
    p = gates.GateResult("C1", "pass")
    assert gates.all_passed([p, gates.GateResult("C2", "pass")])
    assert not gates.all_passed([p, gates.GateResult("C2", "not_applicable")])
    assert not gates.all_passed([p, gates.GateResult("C2", "fail")])
    assert not gates.all_passed([])
    assert not gates.all_passed(None)
    assert gates.all_passed([gates.as_dict(p)])
    assert not gates.all_passed([gates.as_dict(p), {"gate": "C2", "result": "not_applicable"}])
    assert not gates.all_passed([{"gate": "C2"}])


def test_the_gates_never_read_the_package_for_the_draw(tmp_path):
    # a package that names its own draw is not an input to C3: only ctx.drawn (the case folder's file) is
    pkg = _pkg(rows_read=[_row("c-1")])
    pkg["rows_to_read"] = [["A", "c-1"]]
    res = _r(gates_close.c3_drawn_rows_read, cctx(tmp_path, pkg=copy.deepcopy(pkg)))
    assert res.result == "fail" and res.evidence["drawn_not_read"] == [["A", "c-2"]]
