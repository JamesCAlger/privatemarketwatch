"""The SQL of the ledger structural tests that judge rules live in, run on planted rows in an in-memory DuckDB. The SQL files
themselves are read (the ref() calls become the planted tables), so the SQL cannot drift from this test."""
import re
from pathlib import Path

import duckdb

TESTS = Path(__file__).resolve().parent.parent / "tests"
KEYS = "['at', 'by', 'check', 'cik', 'class', 'decision_id', 'evidence', 'finding_id', 'fix_ref', 'kind', 'reason', 'seen']"


def _sql(name):
    text = (TESTS / name).read_text(encoding="utf-8")
    assert "{{ ref('" in text
    return re.sub(r"\{\{ ref\('(\w+)'\) \}\}", r"\1", text)


def _db(finding_kinds=None):
    con = duckdb.connect()
    con.execute('create table ledger_judge_check("check" varchar, outcome varchar, switched_on date, switched_off date, evidence varchar)')
    con.execute("insert into ledger_judge_check values ('c_on', 'close', '2026-12-20', null, 'q'), ('c_on', 'fix', '2026-12-20', null, 'q'), ('c_off', 'close', '2026-12-20', '2027-01-10', 'q')")
    con.execute("""create table stg_ledger_decision(decision_id varchar, line_keys varchar[], decided_by varchar, kind varchar,
        decided_at_text varchar, decided_at date, finding_id varchar, "check" varchar, cik varchar, seen varchar, reason varchar,
        fix_ref varchar)""")
    con.execute("create table ledger_finding(finding_id varchar)")
    con.execute("create table ledger_finding_attribute(finding_id varchar, kind varchar)")
    return con


def _plant(con, did, by, kind, check, at, fix_ref=None, finding=None):
    con.execute("insert into stg_ledger_decision values (?, " + KEYS + ", ?, ?, ?, ?, ?, ?, '1', 's', 'r', ?)",
                [did, by, kind, at, at, finding or check + ":x", check, fix_ref])


def test_fields_valid_sql_flags_judges_that_are_not_allowed():
    con = _db()
    _plant(con, "ok_disp", "judges:r1", "disposition", "c_on", "2026-12-21")
    _plant(con, "ok_fix", "judges:r1", "fix_recorded", "c_on", "2026-12-21", "abc")
    _plant(con, "ok_day_before_off", "judges:r1", "disposition", "c_off", "2027-01-09")
    _plant(con, "ok_owner", "owner", "disposition", "c_unlisted", "2026-12-21")
    _plant(con, "bad_kind", "judges:r1", "proposal", "c_on", "2026-12-21")
    _plant(con, "bad_repair", "judges:r1", "check_repair_request", "c_on", "2026-12-21")
    _plant(con, "bad_unlisted", "judges:r1", "disposition", "c_unlisted", "2026-12-21")
    _plant(con, "bad_early", "judges:r1", "disposition", "c_on", "2026-12-19")
    _plant(con, "bad_outcome", "judges:r1", "fix_recorded", "c_off", "2027-01-09", "abc")
    _plant(con, "bad_on_off_day", "judges:r1", "disposition", "c_off", "2027-01-10")
    flagged = {r[0] for r in con.execute(_sql("ledger_decision_fields_valid.sql")).fetchall()}
    assert flagged == {"bad_kind", "bad_repair", "bad_unlisted", "bad_early", "bad_on_off_day", "bad_outcome"}


def test_judge_disposition_kind_sql_flags_only_judges_closing_other_kinds_of_a_produced_finding():
    con = _db()
    for finding, kind in (("c:f_disposable", "disposable"), ("c:f_citation", "disposable_citation"), ("c:f_owner", "owner"),
                          ("c:f_fix", "fix_only"), ("c:f_nokind", None)):
        con.execute("insert into ledger_finding values (?)", [finding])
        con.execute("insert into ledger_finding_attribute values (?, ?)", [finding, kind])
    _plant(con, "ok_disposable", "judges:r1", "disposition", "c", "2026-12-21", finding="c:f_disposable")
    _plant(con, "ok_citation", "judges:r1", "disposition", "c", "2026-12-21", finding="c:f_citation")
    _plant(con, "ok_gone", "judges:r1", "disposition", "c", "2026-12-21", finding="c:f_not_produced")
    _plant(con, "ok_owner_closes_owner", "owner", "disposition", "c", "2026-12-21", finding="c:f_owner")
    _plant(con, "ok_judge_fix", "judges:r1", "fix_recorded", "c", "2026-12-21", "abc", finding="c:f_fix")
    _plant(con, "bad_owner", "judges:r1", "disposition", "c", "2026-12-21", finding="c:f_owner")
    _plant(con, "bad_fix_only", "judges:r1", "disposition", "c", "2026-12-21", finding="c:f_fix")
    _plant(con, "bad_nokind", "judges:r1", "disposition", "c", "2026-12-21", finding="c:f_nokind")
    con.execute("insert into ledger_finding values ('c:f_disposable_fix')")
    con.execute("insert into ledger_finding_attribute values ('c:f_disposable_fix', 'disposable')")
    _plant(con, "bad_fix_on_disposable", "judges:r1", "fix_recorded", "c", "2026-12-21", "abc", finding="c:f_disposable_fix")
    con.execute("insert into ledger_finding values ('c:f_citation_fix')")
    con.execute("insert into ledger_finding_attribute values ('c:f_citation_fix', 'disposable_citation')")
    _plant(con, "ok_fix_on_citation", "judges:r1", "fix_recorded", "c", "2026-12-21", "abc", finding="c:f_citation_fix")
    flagged = {r[0] for r in con.execute(_sql("ledger_judge_disposition_kind.sql")).fetchall()}
    assert flagged == {"bad_owner", "bad_fix_only", "bad_nokind", "bad_fix_on_disposable"}


def test_judge_check_dates_sql_flags_a_switch_off_that_is_not_after_the_switch_on():
    con = _db()
    con.execute("insert into ledger_judge_check values ('c_same', 'close', '2026-12-20', '2026-12-20', 'q'), "
                "('c_before', 'close', '2026-12-20', '2026-12-19', 'q'), ('c_dup', 'fix', '2026-12-20', null, 'q'), ('c_dup', 'fix', '2026-12-20', null, 'q')")
    flagged = {r[0] for r in con.execute(_sql("ledger_judge_check_dates_ordered.sql")).fetchall()}
    assert flagged == {"c_same", "c_before", "c_dup fix 2026-12-20"}