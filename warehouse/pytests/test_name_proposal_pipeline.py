"""Text slice L task L6: the scripts of the name proposal chain (bundles, proposals, seeds, verdicts, wrappers), run on FIXTURE proposals.

The fixtures (pytests/fixtures/name_proposals/fixture_name_run) are hand-written, not model answers: no model or API call is made here.
Everything writes to a temporary folder; the real seeds and wrappers are not touched.
"""
import csv
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

import duckdb

WAREHOUSE = Path(__file__).resolve().parent.parent
SCRIPTS = WAREHOUSE / "scripts" / "text"
FIXTURE_RUN = WAREHOUSE / "pytests" / "fixtures" / "name_proposals" / "fixture_name_run"
sys.path.insert(0, str(SCRIPTS))


def _load(name):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


contract = _load("name_proposal_contract")
accepted = _load("accepted_rules_to_wrappers")
split_gen = _load("label_split_rules_to_wrappers")
export = _load("export_bundles")


def _good():
    return {"answer": "rule", "confidence": 0.8, "pattern": "(?P<issuer>.+)", "parts": ["issuer"], "separators": [" "],
            "match_cases": [{"label": "A B", "parts": {"issuer": "A B"}}], "no_match_cases": ["x|y"], "note": ""}


def test_the_reply_check_accepts_a_rule_and_a_cannot_tell():
    assert contract.valid_name_reply(_good()) is None
    nothing = {"answer": "cannot_tell", "confidence": 0.1, "pattern": "", "parts": [], "separators": [], "match_cases": [],
               "no_match_cases": [], "note": "why"}
    assert contract.valid_name_reply(nothing) is None


def test_the_reply_check_refuses_what_the_schema_does_not_allow():
    # each case changes one thing of a good reply; the error text names what is wrong
    def change(**kw):
        return dict(_good(), **kw)
    assert contract.valid_name_reply({k: v for k, v in _good().items() if k != "note"}) == "keys differ from the schema"
    assert contract.valid_name_reply(dict(_good(), extra=1)) == "keys differ from the schema"
    assert contract.valid_name_reply(change(answer="maybe")) == "answer"
    assert contract.valid_name_reply(change(confidence=1.5)) == "confidence"
    assert contract.valid_name_reply(change(confidence=True)) == "confidence"
    assert contract.valid_name_reply(change(parts=["borrower"])) == "parts"
    assert contract.valid_name_reply(change(separators=[""])) == "separators"
    assert contract.valid_name_reply(change(match_cases=[{"label": "A", "parts": {"head": "A"}}])) == "match_cases"
    assert contract.valid_name_reply(change(no_match_cases=[1])) == "no_match_cases"
    # a rule with no case of one kind is not a rule
    assert contract.valid_name_reply(change(match_cases=[])) == "a rule needs a pattern, parts and both kinds of case"
    assert contract.valid_name_reply(change(no_match_cases=[])) == "a rule needs a pattern, parts and both kinds of case"
    assert contract.valid_name_reply(change(pattern="  ")) == "a rule needs a pattern, parts and both kinds of case"


def test_the_two_runs_list_the_options_in_opposite_orders():
    fwd, rev = contract.listing(contract.NAME_PART_OPTIONS, "fwd").splitlines(), contract.listing(contract.NAME_PART_OPTIONS, "rev").splitlines()
    assert fwd == rev[::-1]
    assert [line.split(":")[0] for line in fwd] == ["- issuer", "- instrument_text", "- rate_text", "- maturity_text"]
    # the prompts differ in the order of the listings and in nothing else
    a, b = contract.name_system_prompt("fwd"), contract.name_system_prompt("rev")
    assert a != b and sorted(a.splitlines()) == sorted(b.splitlines())
    # the prompt asks for a rule and never for a row's answer, and says the page is not shown
    assert "never answer for a single label" in a and "which you do not see" in a


def test_proposals_to_seeds_checks_what_the_build_would_refuse(tmp_path):
    out = tmp_path / "seeds"
    out.mkdir()
    cmd = [sys.executable, str(SCRIPTS / "proposals_to_seeds.py"), str(FIXTURE_RUN), str(out), "--kind", "name"]
    subprocess.run(cmd, check=True, capture_output=True, text=True, timeout=120)
    with open(out / "text_name_proposed_rule.csv", newline="", encoding="utf-8") as fh:
        rules = list(csv.DictReader(fh))
    with open(out / "text_name_proposed_case.csv", newline="", encoding="utf-8") as fh:
        cases = list(csv.DictReader(fh))
    assert len(rules) == 12 and len(cases) == 27
    assert {r["run_id"] for r in rules} == {"fixture_name_run"}
    refused = [r for r in rules if r["loader_ok"] == "false"]
    # the look-ahead rule (RE2 has none) is refused in both orders, its pattern is emptied so no check runs it
    assert sorted((r["unit_key"], r["run_order"]) for r in refused) == [("e8d14d3747e63917", "fwd"), ("e8d14d3747e63917", "rev")]
    assert all(r["pattern"] == "" and "invalid perl operator" in r["loader_message"] for r in refused)
    # every other rule passed both the regular expression engine and the readings loader
    ok = [r for r in rules if r["answer"] == "rule" and r["loader_ok"] == "true"]
    assert len(ok) == 7 and all(r["pattern"] for r in ok)  # 3 units in both orders and one unit in the forward order only
    cannot = [r for r in rules if r["answer"] == "cannot_tell"]
    assert len(cannot) == 3 and all(r["pattern"] == "" for r in cannot)
    # cases: match cases carry the parts as JSON, no_match cases an empty text
    assert all(json.loads(c["parts_json"]) for c in cases if c["case_kind"] == "match")
    assert all(c["parts_json"] == "" for c in cases if c["case_kind"] == "no_match")
    # deterministic: a second run gives the same bytes
    again = tmp_path / "again"
    again.mkdir()
    subprocess.run(cmd[:3] + [str(again)] + cmd[4:], check=True, capture_output=True, text=True, timeout=120)
    for name in ("text_name_proposed_rule.csv", "text_name_proposed_case.csv"):
        assert (out / name).read_bytes() == (again / name).read_bytes()


def test_a_dry_run_sends_nothing_and_needs_no_key_and_no_package(tmp_path):
    bundles = tmp_path / "bundles"
    bundles.mkdir()
    for key in ("aaaa", "bbbb"):
        (bundles / f"{key}.json").write_text(json.dumps({"unit_key": key, "labels": []}), encoding="utf-8")
    out = tmp_path / "run"
    cmd = [sys.executable, str(SCRIPTS / "propose_rules.py"), str(bundles), str(out), str(tmp_path / "no.env"),
           "--kind", "name", "--model", "claude-sonnet-5-5", "--dry-run"]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    assert r.returncode == 0, r.stderr
    assert "DRY RUN: 4 requests (2 bundles x 2 orders), nothing sent" in r.stdout
    assert r.stdout.count("would send: kind name") == 4 and "model claude-sonnet-5-5" in r.stdout
    assert not out.exists()  # nothing is written either
    # false positive: an unknown kind is refused, not run
    bad = subprocess.run([c if c != "name" else "other" for c in cmd], capture_output=True, text=True, timeout=120)
    assert bad.returncode != 0 and "--kind is rate or name" in (bad.stderr + bad.stdout)


def test_the_export_knows_the_name_bundle():
    assert export.KINDS["name"] == ("int_text_name_bundle", "unit_kind")
    assert export.KINDS["rate"] == ("int_text_bundle", "worklist_state")  # the rate chain is unchanged


def test_the_agent_mark_is_one_definition_in_two_scripts():
    assert accepted.AGENT_RULE_MARK == split_gen.AGENT_RULE_MARK
    assert split_gen.is_agent_rule({"evidence": accepted.AGENT_RULE_MARK + " Run x."})
    assert not split_gen.is_agent_rule({"evidence": "A hand-written rule."})  # false positive: another rule is not kept by the mark


# --- verdicts to wrappers -------------------------------------------------------------------------------------------------------------

CIK = "0000000009"
PATTERN = r"(?P<issuer>.+?)\s{2}(?P<instrument_text>First lien senior secured(?: revolving)? loan)"


def _verdict_db():
    """An in-memory stand-in for the two relations name_rules reads: one accepted unit and one rejected unit."""
    con = duckdb.connect(":memory:")
    con.execute("""create table int_text_name_proposal_verdict (run_id varchar, unit_key varchar, cik varchar, verdict varchar, format_name varchar,
        valid_from date, valid_to date, pattern varchar, parts_json varchar, separators_json varchar, unit_positions bigint, unit_cores bigint)""")
    con.execute("""create table text_name_proposed_case (run_id varchar, unit_key varchar, run_order varchar, case_kind varchar,
        case_index varchar, label varchar, parts_json varchar)""")
    for unit, verdict in (("ok_unit", "accepted_by_check"), ("bad_unit", "page_disagrees")):
        con.execute("insert into int_text_name_proposal_verdict values ('r', ?, ?, ?, ?, date '2026-06-30', date '2026-06-30', ?, ?, ?, 4, 3)",
                    [unit, CIK, verdict, "proposed_" + unit, PATTERN, '["issuer", "instrument_text"]', '[" "]'])
        for kind, i, label, parts in (
                ("match", "001", "W.A. Kendall and Company, LLC  First lien senior secured loan",
                 '{"issuer": "W.A. Kendall and Company, LLC", "instrument_text": "First lien senior secured loan"}'),
                ("match", "002", "Vessco Midco Holdings, LLC  First lien senior secured revolving loan",
                 '{"issuer": "Vessco Midco Holdings, LLC", "instrument_text": "First lien senior secured revolving loan"}'),
                ("no_match", "001", "Acme, LLC | Hotel", "")):
            con.execute("insert into text_name_proposed_case values ('r', ?, 'fwd', ?, ?, ?, ?)", [unit, kind, i, label, parts])
    return con


def _wrapper(tmp_path, extra=()):
    own = {"target": "label_split", "action": "label_split", "evidence": "a hand-written rule",
           "parameter": {"pattern": "(?P<issuer>[^|]+)", "parts": ["issuer"], "separators": [" "], "format": "whole", "source_grade": "untested",
                         "cases": [{"label": "A B", "parts": {"issuer": "A B"}}]},
           "valid_from": "2023-03-31", "label_examples_match": ["A B"], "label_examples_no_match": ["A | B"]}
    path = tmp_path / f"{CIK}.json"
    path.write_text(json.dumps({"cik": CIK, "reading_rules": [own, *extra]}, indent=2) + "\n", encoding="utf-8")
    return path


def test_an_accepted_rule_is_written_to_a_copy_and_a_rejected_one_is_not(tmp_path):
    path = _wrapper(tmp_path)
    entries = {}
    for cik, e in accepted.name_rules(_verdict_db(), "r"):
        entries.setdefault(cik, []).append(e)
    assert [e["parameter"]["format"] for e in entries[CIK]] == ["proposed_ok_unit"]  # only the accepted unit
    assert accepted.write_name_wrappers(entries, str(tmp_path), [CIK]) == 0
    rules = json.loads(path.read_text(encoding="utf-8"))["reading_rules"]
    assert [r["parameter"]["format"] for r in rules] == ["whole", "proposed_ok_unit"]  # after the existing label_split rule, which is kept
    new = rules[1]
    assert new["parameter"]["source_grade"] == "untested" and new["evidence"].startswith(accepted.AGENT_RULE_MARK)
    assert (new["valid_from"], new["valid_to"]) == ("2026-06-30", "2026-06-30")
    assert len(new["parameter"]["cases"]) == 2 and new["label_examples_no_match"] == ["Acme, LLC | Hotel"]
    # the same verdicts again change nothing (--check style), and the owner's acceptance changes only the grade
    assert accepted.write_name_wrappers(entries, str(tmp_path), [CIK], check=True) == 0
    owned = {}
    for cik, e in accepted.name_rules(_verdict_db(), "r", owner_accepted=["ok_unit"]):
        owned.setdefault(cik, []).append(e)
    assert accepted.write_name_wrappers(owned, str(tmp_path), [CIK], check=True) == 1  # the grade would change
    assert owned[CIK][0]["parameter"]["source_grade"] == "owner"
    # a run with nothing accepted takes the agent rule out again and leaves the hand-written one
    assert accepted.write_name_wrappers({}, str(tmp_path), [CIK]) == 0
    assert [r["parameter"]["format"] for r in json.loads(path.read_text(encoding="utf-8"))["reading_rules"]] == ["whole"]


def test_a_wrong_run_id_writes_nothing(tmp_path):
    assert list(accepted.name_rules(_verdict_db(), "another_run")) == []


def test_the_label_split_generator_keeps_an_agent_rule(tmp_path, monkeypatch):
    """The generator replaces every label_split entry of a wrapper except one that starts with the agent mark. Run on a copy of the
    real Blue Owl wrapper with an agent entry added: --check finds nothing to change, so the entry survives a regeneration."""
    real = json.loads((WAREHOUSE / "wrappers" / "0001812554.json").read_text(encoding="utf-8"))
    entries = {}
    for cik, e in accepted.name_rules(_verdict_db(), "r"):
        entries.setdefault("0001812554", []).append(e)
    copy = tmp_path / "wrappers"
    copy.mkdir()
    for cik in split_gen.CIKS:
        text = (WAREHOUSE / "wrappers" / f"{cik}.json").read_bytes()
        (copy / f"{cik}.json").write_bytes(text)
    before = len(real["reading_rules"])
    assert accepted.write_name_wrappers(entries, str(copy), ["0001812554"]) == 0
    after = json.loads((copy / "0001812554.json").read_text(encoding="utf-8"))["reading_rules"]
    assert len(after) == before + 1
    monkeypatch.setattr(split_gen, "WRAPPERS", str(copy))
    monkeypatch.setattr(sys, "argv", ["label_split_rules_to_wrappers.py", "--check"])
    split_gen.main()  # exits 1 (SystemExit) if a wrapper would change
    assert len(json.loads((copy / "0001812554.json").read_text(encoding="utf-8"))["reading_rules"]) == before + 1
