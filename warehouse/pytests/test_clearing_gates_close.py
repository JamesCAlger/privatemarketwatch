"""The closure gates (slice 7 Part 2, plan Task 10). Started in Task 9 with the two quote checks gate F9 uses."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import facts, gates_close  # noqa: E402
import clearing_db  # noqa: E402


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
