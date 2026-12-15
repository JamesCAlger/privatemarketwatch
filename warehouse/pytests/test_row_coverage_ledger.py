"""Exercise coverage findings through the real ledger SQL on in-memory fixtures."""
import ast
from pathlib import Path

import duckdb
from jinja2 import Environment, StrictUndefined
from jinja2.nativetypes import NativeEnvironment
import pytest


WAREHOUSE = Path(__file__).resolve().parent.parent


@pytest.fixture
def ledger():
    env = Environment(undefined=StrictUndefined, extensions=["jinja2.ext.do"])
    env.globals.update(ref=lambda name: name, **{"return": lambda value: value})
    macros = env.from_string((WAREHOUSE / "macros/ledger.sql").read_text(encoding="utf-8")).module
    sources = ast.literal_eval(macros.ledger_finding_sources().strip())
    coverage = next(source for source in sources if source["check"] == "int_row_coverage_finding")
    env.globals.update(ledger_seen=macros.ledger_seen, ledger_finding_sources=lambda: [coverage])
    con = duckdb.connect()
    try:
        con.execute("""create table int_row_coverage (
            cik varchar, report_date date, accession varchar, context_id varchar,
            fair_value decimal(38,10), is_placed boolean, coverage varchar)""")
        con.execute("""create table stg_ledger_decision (
            finding_id varchar, "check" varchar, cik varchar, decision_id varchar, kind varchar,
            disposition_class varchar, fix_ref varchar, decided_by varchar, decided_at date,
            seen varchar, reason varchar, seq integer)""")
        con.execute("""create table ledger_decision_kind as
            select * from (values ('disposition', true), ('proposal', false)) t(kind, decides)""")
        # Exercise both eligibility paths independently of the current coverage seed.
        con.execute("create table fixture_kind as select 'disposable' as kind")
        for folder, name in [
            ("intermediate/findings", "int_row_coverage_finding"),
            ("ledger", "ledger_finding"),
            ("ledger", "ledger_orphan_decision"),
            ("ledger", "ledger_state"),
        ]:
            if name == "ledger_state":
                con.execute("""create view ledger_finding_attribute as
                               select finding_id, kind from ledger_finding cross join fixture_kind""")
            template = (WAREHOUSE / "models" / folder / f"{name}.sql").read_text(encoding="utf-8")
            con.execute(f"create view {name} as " + env.from_string(template).render())
        yield con
    finally:
        con.close()


def position(con, value=0, placed=True, period="2026-03-31", accession="A"):
    con.execute("delete from int_row_coverage")
    con.execute("insert into int_row_coverage values ('1', ?, ?, 'p1', ?, ?, 'no_block')",
                [period, accession, value, placed])


def decide(con, kind="disposition", seq=1):
    con.execute("""insert into stg_ledger_decision
        select finding_id, "check", cik, 'd1', ?, 'as_filed', null,
               case when ? = 'proposal' then 'agent:test' else 'owner' end,
               date '2026-12-08', seen, 'synthetic fixture', ? from ledger_finding""", [kind, kind, seq])


def state(con):
    return con.execute("select state, closed from ledger_state").fetchone()


@pytest.mark.parametrize("value,placed", [(None, True), (0, False)], ids=["missing_value", "lost_placement"])
def test_changed_coverage_evidence_reopens_disposition(ledger, value, placed):
    position(ledger)
    decide(ledger)
    position(ledger, value=value, placed=placed)
    assert state(ledger) == ("reopened", False)


def test_fix_only_disposition_cannot_close_even_with_matching_evidence(ledger):
    position(ledger)
    decide(ledger)
    ledger.execute("update fixture_kind set kind = 'fix_only'")
    assert state(ledger) == ("reopened", False)


def test_only_current_proposals_after_the_decision_wait_for_review(ledger):
    def pending():
        return ledger.execute("select proposals, proposal_pending from ledger_state").fetchone()

    position(ledger, value=100)
    decide(ledger, "proposal")
    assert pending() == (1, True)
    position(ledger, value=200)
    assert state(ledger) == ("open", False)
    assert pending() == (1, False)
    decide(ledger, seq=2)
    position(ledger, value=100)
    assert state(ledger) == ("reopened", False)
    assert pending() == (1, False)
    decide(ledger, "proposal", seq=3)
    assert pending() == (2, True)


@pytest.mark.parametrize("donor,industry", [("B", "Tech"), ("A", "Banking")])
def test_industry_disposition_tracks_donor_and_value(ledger, donor, industry):
    # Exercise the actual grouped finding and ledger seen expression with one recipient.
    env = Environment(undefined=StrictUndefined, extensions=["jinja2.ext.do"])
    env.globals.update(ref=lambda name: name, **{"return": lambda value: value})
    macros = env.from_string((WAREHOUSE / "macros/ledger.sql").read_text(encoding="utf-8")).module
    check = "int_industry_fill_other_filing_finding"
    source = next(s for s in ast.literal_eval(macros.ledger_finding_sources()) if s["check"] == check)
    env.globals.update(ledger_seen=macros.ledger_seen, ledger_finding_sources=lambda: [source])
    # Native Jinja preserves the dict returned by check_draft_entry.
    native = NativeEnvironment(undefined=StrictUndefined, extensions=["jinja2.ext.do"])
    native.globals.update(env.globals)
    draft = (WAREHOUSE / "macros/check_draft.sql").read_text(encoding="utf-8")
    env.globals["check_draft_finding"] = native.from_string(draft).module.check_draft_finding
    ledger.execute("""create table int_industry_fill_other_filing_detail as
        select '1' cik, 'g' group_id, date '2026-03-31' report_date, 'F' accession, 'p1' context_id,
               10 fair_value, 'example' as example, 'A' fill_from_accession, 'Tech' industry_filled""")
    ledger.execute("""create table check_group as select 'industry_fill_other_filing' check_id,
                      'g' group_id, 1 as version, 'disposable_citation' kind""")
    for folder, model in [("intermediate/findings", check), ("ledger", "ledger_finding")]:
        template = (WAREHOUSE / "models" / folder / f"{model}.sql").read_text(encoding="utf-8")
        ledger.execute(f"create or replace view {model} as " + env.from_string(template).render())
    decide(ledger)
    ledger.execute("update int_industry_fill_other_filing_detail set fair_value = 11")
    assert state(ledger) == ("disposed", True)
    ledger.execute("update int_industry_fill_other_filing_detail set fill_from_accession=?, industry_filled=?",
                   [donor, industry])
    assert state(ledger) == ("reopened", False)


def test_same_evidence_in_refiled_quarter_keeps_disposition(ledger):
    position(ledger, value=100)
    decide(ledger)
    position(ledger, value=100, accession="AMENDED")
    assert state(ledger) == ("disposed", True)


def test_changed_fair_value_still_reopens(ledger):
    position(ledger, value=100)
    decide(ledger)
    position(ledger, value=101)
    assert state(ledger) == ("reopened", False)


def test_legacy_seen_requires_new_review(ledger):
    position(ledger)
    decide(ledger)
    ledger.execute('update stg_ledger_decision set seen = ?', ['{"fair_value":"0","rows":"1"}'])
    assert state(ledger) == ("reopened", False)


@pytest.mark.parametrize("kind", ["proposal", "disposition"])
def test_other_quarter_cannot_resolve_missing_finding(ledger, kind):
    position(ledger, value=100)
    decide(ledger, kind=kind)
    position(ledger, value=100, period="2026-06-30")
    assert ledger.execute("""select state, resolved_reason, closed
        from ledger_state where not produced""").fetchone() == ("not_produced", "not_produced", False)
    assert ledger.execute("select candidate_finding_ids from ledger_orphan_decision").fetchone() == (None,)
    assert ledger.execute("select state, closed from ledger_state where produced").fetchone() == ("open", False)


def test_same_period_equal_evidence_still_matches_changed_id(ledger):
    position(ledger, value=100)
    decide(ledger)
    # Control for the generic orphan matcher: a changed ID within the same period can still match. Since the PR 26
    # review fix the match is a candidate only (equal numbers cannot prove identity): not_produced, not closed.
    ledger.execute("update stg_ledger_decision set finding_id = 'int_row_coverage_finding:old-id'")
    assert ledger.execute("""select state, resolved_reason, closed
        from ledger_state where not produced""").fetchone() == ("not_produced", "id_changed", False)
