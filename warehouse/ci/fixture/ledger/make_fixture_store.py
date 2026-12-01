"""Write the CI fixture's small decisions store (totals slice T8). Fixture data only: it writes ONLY into this folder
(ci/fixture/ledger/decisions and decision_hashes.txt), never the real store, and only when the folder holds no decision.

Usage (from the repository root): warehouse\\.venv\\Scripts\\python.exe warehouse\\ci\\fixture\\ledger\\make_fixture_store.py

Why not the record script's command line: the fixture must also hold a disposition whose numbers have changed since it
was recorded (reopened) and decisions on findings no build produces (orphans). The record script refuses both, by
design, because it copies seen from the last build and refuses an unknown id. So the decisions below state the finding
as it is assumed to have been when decided, and go through the record script's own validation and append
(record_decision.append), with its hash. The finding ids and seen texts are the fixture's (ledger_finding of a fixture
build, scripts/totals/q_t8_3_fixture_findings.sql); tests/ci_fixture_expected_ledger.sql states the state each gets.
Final fix wave (2026-12-01): the printed-total-row finding ids changed (schedule identity in place of the table
ordinal), so the three int_page_total_row_finding ids below were replaced by the new ids of the same rows (same seen)
and the store was written again.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2]))

from ledger import record_decision as rd  # noqa: E402

STORE = HERE / "decisions"
HASHES = HERE / "decision_hashes.txt"
AT = "2026-11-30"
CIK = "0000000001"

DECISIONS = [
    # proposed: an agent's proposal on a printed total row
    {"finding_id": "int_page_total_row_finding:8275739da37944c6", "check": "int_page_total_row_finding", "cik": CIK,
     "kind": "proposal", "class": "as_filed", "by": "agent:fixture-run",
     "seen": '{"printed_fair_value":"45","printed_rows":"1"}', "evidence": "fixture row c-19",
     "reason": "fixture: the agent proposes the row is the filer's own total"},
    # disposed: a disposition whose seen equals the finding's today
    {"finding_id": "int_block_finding:bfbca6f1a2111050", "check": "int_block_finding", "cik": CIK,
     "kind": "disposition", "class": "as_filed", "by": "owner",
     "seen": '{"blocks":"1","difference":"-1010","filed_value":"4000","first_report_date":"2026-03-31",'
             '"last_report_date":"2026-03-31","our_sum":"2990"}',
     "evidence": "fixture page, Total investments row", "reason": "fixture: the printed total is the filer's own sum"},
    # reopened: a disposition recorded when the group had 1 position; today it has 2
    {"finding_id": "int_text_name_finding:e2467212c2ac6876", "check": "int_text_name_finding", "cik": CIK,
     "kind": "disposition", "class": "informational", "by": "owner",
     "seen": '{"example":"label=Term Loan page=Term loan","positions":"1"}', "evidence": "q_t8_3_fixture_findings",
     "reason": "fixture: a case-only difference, recorded when one position held it"},
    # check_repair_requested: the check misfires (not a disposition)
    {"finding_id": "int_text_class_finding:aa34e61e66b4b82c", "check": "int_text_class_finding", "cik": "0000000003",
     "kind": "check_repair_request", "by": "owner",
     "seen": '{"example":"instrument_type: published=term_loan held=revolver","positions":"2"}',
     "reason": "fixture: the check should not hold a heading type under a cell type"},
    # fix_recorded: a fix recorded while the finding is still produced
    {"finding_id": "int_page_total_row_finding:94aa512dc872b6ef", "check": "int_page_total_row_finding", "cik": CIK,
     "kind": "fix_recorded", "fix_ref": "fixture-rule-1", "by": "owner",
     "seen": '{"printed_fair_value":"20","printed_rows":"1"}', "reason": "fixture: a role rule that has not taken effect"},
    # resolved, fixed: a fix on a finding no build produces any more
    {"finding_id": "int_block_finding:0000000000000000", "check": "int_block_finding", "cik": CIK,
     "kind": "fix_recorded", "fix_ref": "fixture-commit-1", "by": "owner",
     "seen": '{"blocks":"1","difference":"5","filed_value":"65","first_report_date":"2026-03-31",'
             '"last_report_date":"2026-03-31","our_sum":"60"}', "reason": "fixture: a block fixed by a layout rule"},
    # resolved, id_changed: a disposition on an id no build produces, whose seen equals a produced finding's of the
    # same check and fund (int_page_total_row_finding:76faec11d815283c)
    {"finding_id": "int_page_total_row_finding:00000000000000aa", "check": "int_page_total_row_finding", "cik": CIK,
     "kind": "disposition", "class": "not_applicable", "by": "check:fixture_check",
     "seen": '{"printed_fair_value":"460","printed_rows":"1"}', "evidence": "fixture page, entity total row",
     "reason": "fixture: recorded under the id the row had before its label was reworded"},
]


def main() -> int:
    lines, recorded = rd.read_store(STORE, HASHES)
    if lines or recorded:
        print("the fixture store is not empty; delete its decision files and hash list first (fixture data only)")
        return 1
    for d in DECISIONS:
        full = {f: d.get(f) for f in rd.FIELDS}
        full["at"] = AT
        entry = rd.append(full, STORE, HASHES)
        print("recorded %s %s %s" % (entry["decision_id"][:12], entry["kind"], entry["finding_id"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
