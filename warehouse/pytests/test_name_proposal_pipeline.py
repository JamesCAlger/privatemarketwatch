"""Text slice L task L6: the scripts of the name proposal chain (bundles, proposals, seeds, verdicts, wrappers), run on FIXTURE proposals.

The fixtures (pytests/fixtures/name_proposals/fixture_name_run) are hand-written, not model answers: no model or API call is made here.
Everything writes to a temporary folder; the real seeds and wrappers are not touched.
"""
import csv
import importlib.util
import json
import shutil
import subprocess
import sys
from pathlib import Path

import duckdb
import pytest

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


def _seeds(run, out, *extra):
    cmd = [sys.executable, str(SCRIPTS / "proposals_to_seeds.py"), str(run), str(out), "--kind", "name", *extra]
    return subprocess.run(cmd, capture_output=True, text=True, timeout=120)


def test_proposals_to_seeds_checks_what_the_build_would_refuse(tmp_path):
    out = tmp_path / "seeds"
    out.mkdir()
    subprocess.run([sys.executable, str(SCRIPTS / "proposals_to_seeds.py"), str(FIXTURE_RUN), str(out), "--kind", "name", "--fixture"],
                   check=True, capture_output=True, text=True, timeout=120)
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
    assert _seeds(FIXTURE_RUN, again, "--fixture").returncode == 0
    for name in ("text_name_proposed_rule.csv", "text_name_proposed_case.csv"):
        assert (out / name).read_bytes() == (again / name).read_bytes()


def test_a_fixture_run_cannot_be_loaded_as_a_real_run(tmp_path):
    out = tmp_path / "seeds"
    out.mkdir()
    # the fixture run itself is refused without the flag, and nothing is written
    r = _seeds(FIXTURE_RUN, out)
    assert r.returncode != 0 and "fixture run" in (r.stdout + r.stderr) and list(out.iterdir()) == []
    # a copy under a real-looking name is still refused: its notes start with FIXTURE:
    real_name = tmp_path / "2026-11-30_labels_run2"
    shutil.copytree(FIXTURE_RUN, real_name)
    r = _seeds(real_name, out)
    assert r.returncode != 0 and "fixture run" in (r.stdout + r.stderr) and list(out.iterdir()) == []
    # and the flag does not unlock a folder that is not named fixture*
    r = _seeds(real_name, out, "--fixture")
    assert r.returncode != 0 and "--fixture needs" in (r.stdout + r.stderr)
    # false positive: a real run (no FIXTURE: note, a real name) loads without any flag
    for f in (real_name / "proposals").glob("*.json"):
        d = json.loads(f.read_text(encoding="utf-8"))
        d["note"] = "a real note"
        f.write_text(json.dumps(d), encoding="utf-8")
    assert _seeds(real_name, out).returncode == 0


def test_every_exported_unit_gets_rows_even_if_both_replies_were_invalid(tmp_path):
    run = tmp_path / "2026-11-30_labels_run3"
    (run / "proposals").mkdir(parents=True)
    (run / "bundles").mkdir()
    (run / "bundles" / "_manifest.tsv").write_text("unit_key\tworklist_state\tbundle_chars\tsha256\naaaa1111aaaa1111\tlabel_unparsed\t10\tx\n"
                                                  "bbbb2222bbbb2222\tlabel_unparsed\t10\ty\n", encoding="utf-8")
    good = dict(_good(), pattern="(?P<issuer>[^|]+)", separators=[" "], no_match_cases=["x | y"])
    (run / "proposals" / "aaaa1111aaaa1111_fwd.json").write_text(json.dumps(good), encoding="utf-8")
    (run / "proposals" / "aaaa1111aaaa1111_rev.json").write_text(json.dumps(good), encoding="utf-8")
    out = tmp_path / "seeds"
    out.mkdir()
    assert _seeds(run, out).returncode == 0
    with open(out / "text_name_proposed_rule.csv", newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    by_unit = {}
    for r in rows:
        by_unit.setdefault(r["unit_key"], []).append((r["run_order"], r["answer"]))
    assert by_unit["bbbb2222bbbb2222"] == [("fwd", "missing"), ("rev", "missing")]  # no reply file, but a row in each order
    assert by_unit["aaaa1111aaaa1111"] == [("fwd", "rule"), ("rev", "rule")]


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


# --- verdicts, the frozen record, wrappers --------------------------------------------------------------------------------------------

CIK = "0000000009"
RUN = "r"


def _pat(word):
    return rf"(?P<issuer>.+?)\s{{2}}(?P<instrument_text>{word} lien)"


# unit -> (verdict, conflicts_with, label of the unit's one case)
UNITS = {
    "ok_unit": ("accepted_by_check", "", "Acme, LLC  First lien"),
    "bad_unit": ("page_disagrees", "", "Bad, LLC  Second lien"),
    "x1": ("conflicts_with_accepted", "x2", "Ex One, LLC  Third lien"),
    "x2": ("conflicts_with_accepted", "x1", "Ex Two, LLC  Fourth lien"),
    "y1": ("accepted_by_check", "", "Why One, LLC  Fifth lien"),
    "y2": ("accepted_by_check", "", "Why Two, LLC  Sixth lien"),
}
WORD = {"ok_unit": "First", "bad_unit": "Second", "x1": "Third", "x2": "Fourth", "y1": "Fifth", "y2": "Sixth"}


def _verdict_db(verdicts=None):
    """An in-memory stand-in for the two relations the freeze reads. y1 and y2 are two accepted units of one fund that fit disjoint labels
    (both are written); x1 and x2 conflict with each other; bad_unit is rejected."""
    con = duckdb.connect(":memory:")
    con.execute("""create table int_text_name_proposal_verdict (run_id varchar, unit_key varchar, cik varchar, verdict varchar, format_name varchar,
        valid_from date, valid_to date, pattern varchar, parts_json varchar, separators_json varchar, unit_positions bigint, unit_cores bigint,
        conflicts_with varchar)""")
    con.execute("""create table text_name_proposed_case (run_id varchar, unit_key varchar, run_order varchar, case_kind varchar,
        case_index varchar, label varchar, parts_json varchar)""")
    for unit, (verdict, conflicts, label) in UNITS.items():
        verdict = (verdicts or {}).get(unit, verdict)
        issuer = label.split("  ")[0]
        con.execute("insert into int_text_name_proposal_verdict values (?, ?, ?, ?, ?, date '2026-06-30', date '2026-06-30', ?, ?, ?, 4, 3, ?)",
                    [RUN, unit, CIK, verdict, "proposed_" + unit, _pat(WORD[unit]), '["issuer", "instrument_text"]', '[" "]', conflicts or None])
        con.execute("insert into text_name_proposed_case values (?, ?, 'fwd', 'match', '001', ?, ?)",
                    [RUN, unit, label, json.dumps({"issuer": issuer, "instrument_text": label.split("  ")[1]})])
        con.execute("insert into text_name_proposed_case values (?, ?, 'fwd', 'match', '002', ?, ?)",
                    [RUN, unit, f"Zed  {WORD[unit]} lien", json.dumps({"issuer": "Zed", "instrument_text": f"{WORD[unit]} lien"})])
        con.execute("insert into text_name_proposed_case values (?, ?, 'fwd', 'no_match', '001', 'Acme | Hotel', '')", [RUN, unit])
    return con


def _wrapper(tmp_path):
    own = {"target": "label_split", "action": "label_split", "evidence": "a hand-written rule",
           "parameter": {"pattern": "(?P<issuer>[^|]+)", "parts": ["issuer"], "separators": [" "], "format": "whole", "source_grade": "untested",
                         "cases": [{"label": "A B", "parts": {"issuer": "A B"}}]},
           "valid_from": "2023-03-31", "label_examples_match": ["A B"], "label_examples_no_match": ["A | B"]}
    path = tmp_path / f"{CIK}.json"
    path.write_text(json.dumps({"cik": CIK, "reading_rules": [own]}, indent=2) + "\n", encoding="utf-8")
    return path


def _formats(path):
    return [r["parameter"]["format"] for r in json.loads(path.read_text(encoding="utf-8"))["reading_rules"]]


def _freeze(tmp_path, con=None, **kw):
    record = tmp_path / "accepted_rules.json"
    n = accepted.freeze_record(con or _verdict_db(), RUN, str(record), **kw)[0]
    return record, n


def test_freeze_write_rebuild_then_check_reports_no_change(tmp_path):
    path = _wrapper(tmp_path)
    record, n = _freeze(tmp_path)
    assert n == 3  # ok_unit, y1 and y2: the accepted ones; not the rejected, not the two that conflict
    frozen = json.loads(record.read_text(encoding="utf-8"))
    assert [u["unit_key"] for u in frozen["units"]] == ["ok_unit", "y1", "y2"] and frozen["run_id"] == RUN
    entries = accepted.read_record(str(record))
    assert accepted.write_name_wrappers(entries, str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_ok_unit", "proposed_y1", "proposed_y2"]  # the hand-written rule stays, the two disjoint rules are both written
    new = json.loads(path.read_text(encoding="utf-8"))["reading_rules"][1]
    assert new["parameter"]["source_grade"] == "untested" and new["evidence"].startswith(accepted.AGENT_RULE_MARK)
    assert (new["valid_from"], new["valid_to"]) == ("2026-06-30", "2026-06-30") and len(new["parameter"]["cases"]) == 2
    assert new["label_examples_no_match"] == ["Acme | Hotel"]
    # REBUILD-EQUIVALENT STATE: the rules now read their labels, so the units left the worklist and the verdicts no longer name them accepted.
    after = _verdict_db({"ok_unit": "rule_unusable", "y1": "rule_unusable", "y2": "rule_unusable"})
    assert [r[0] for r in after.execute("select unit_key from int_text_name_proposal_verdict where verdict = 'accepted_by_check'").fetchall()] == []
    # the writer reads the record, not the verdicts: --check reports no change and the rules are still in the wrapper
    assert accepted.write_name_wrappers(accepted.read_record(str(record)), str(tmp_path), [CIK], check=True) == 0
    assert accepted.write_name_wrappers(accepted.read_record(str(record)), str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_ok_unit", "proposed_y1", "proposed_y2"]
    # the record cannot be rewritten from the changed verdicts by accident
    with pytest.raises(SystemExit, match="not rewritten"):
        accepted.freeze_record(after, RUN, str(record))
    # but a rule the record no longer lists is taken out (retiring a rule is a decision, made in the record)
    record2 = tmp_path / "second.json"
    accepted.freeze_record(_verdict_db(), RUN, str(record2), units=["ok_unit"])
    assert accepted.write_name_wrappers(accepted.read_record(str(record2)), str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_ok_unit"]


def test_the_owner_grade_is_part_of_the_record(tmp_path):
    record, _ = _freeze(tmp_path, owner_accepted=["ok_unit"])
    grades = {u["unit_key"]: u["entry"]["parameter"]["source_grade"] for u in json.loads(record.read_text(encoding="utf-8"))["units"]}
    assert grades == {"ok_unit": "owner", "y1": "untested", "y2": "untested"}  # only the unit the owner named


def test_the_units_filter_and_its_errors(tmp_path):
    record, n = _freeze(tmp_path, units=["y2"])
    assert n == 1 and [u["unit_key"] for u in json.loads(record.read_text(encoding="utf-8"))["units"]] == ["y2"]
    # an unknown key, a rejected unit, are errors and not ignored
    for bad in ("nope", "bad_unit"):
        with pytest.raises(SystemExit, match="not an accepted unit"):
            accepted.freeze_record(_verdict_db(), RUN, str(tmp_path / f"{bad}.json"), units=[bad])
    # naming two units that conflict is an error; naming one of them resolves the conflict
    with pytest.raises(SystemExit, match="conflicts with"):
        accepted.freeze_record(_verdict_db(), RUN, str(tmp_path / "both.json"), units=["x1", "x2"])
    record3 = tmp_path / "one.json"
    assert accepted.freeze_record(_verdict_db(), RUN, str(record3), units=["x1"])[0] == 1
    # an owner key that is not a chosen unit is an error
    with pytest.raises(SystemExit, match="not a chosen accepted unit"):
        accepted.freeze_record(_verdict_db(), RUN, str(tmp_path / "o.json"), units=["y1"], owner_accepted=["y2"])
    with pytest.raises(SystemExit, match="not a chosen accepted unit"):
        accepted.freeze_record(_verdict_db(), RUN, str(tmp_path / "o2.json"), owner_accepted=["bad_unit"])


def test_two_accepted_rules_of_one_fund_on_disjoint_labels_are_both_written(tmp_path):
    # false positive for the conflict handling: y1 and y2 are one fund, the same dates, and neither is a conflict
    path = _wrapper(tmp_path)
    record, n = _freeze(tmp_path, units=["y1", "y2"])
    assert n == 2
    assert accepted.write_name_wrappers(accepted.read_record(str(record)), str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_y1", "proposed_y2"]


def test_replace_carries_over_a_written_rule_and_retire_removes_it_by_name(tmp_path):
    path = _wrapper(tmp_path)
    record = tmp_path / "accepted_rules.json"
    assert accepted.freeze_record(_verdict_db(), RUN, str(record), units=["ok_unit"]) == (1, 0, [])
    assert accepted.write_name_wrappers(accepted.read_record(str(record)), str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_ok_unit"]
    # the written rule made its unit leave the verdicts; y1 is newly accepted. Freeze --replace carries ok_unit over and adds y1.
    later = _verdict_db({"ok_unit": "rule_unusable"})
    assert accepted.freeze_record(later, RUN, str(record), units=["y1"], replace=True) == (2, 1, [])
    assert [u["unit_key"] for u in json.loads(record.read_text(encoding="utf-8"))["units"]] == ["ok_unit", "y1"]
    assert accepted.write_name_wrappers(accepted.read_record(str(record)), str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_ok_unit", "proposed_y1"]  # both rules, in the record and in the scratch wrapper
    # the default choice under --replace (no --units) is the units accepted now; the carried ones stay
    assert accepted.freeze_record(later, RUN, str(record), replace=True)[:2] == (3, 2)  # y2 added (y1 is already in the record)
    # a unit chosen again keeps the entry it was frozen with
    assert accepted.freeze_record(later, RUN, str(record), units=["y2"], replace=True)[:2] == (3, 3)
    # retiring is by name, and says so; the next write takes the rule out of the wrapper
    assert accepted.freeze_record(later, RUN, str(record), replace=True, retire=["ok_unit"]) == (2, 2, ["ok_unit"])
    assert accepted.write_name_wrappers(accepted.read_record(str(record)), str(tmp_path), [CIK]) == 0
    assert _formats(path) == ["whole", "proposed_y1", "proposed_y2"]
    # errors: a key that is not in the record; --retire without --replace; a record that exists without --replace
    with pytest.raises(SystemExit, match="not in the record"):
        accepted.freeze_record(later, RUN, str(record), replace=True, retire=["nope"])
    with pytest.raises(SystemExit, match="needs an existing record"):
        accepted.freeze_record(later, RUN, str(tmp_path / "none.json"), retire=["y1"])
    with pytest.raises(SystemExit, match="not rewritten"):
        accepted.freeze_record(later, RUN, str(record), units=["y1"])


def _edited(tmp_path, change):
    """A frozen record with one unit (ok_unit), changed by `change(item)`, written back; returns its path."""
    record, _ = _freeze(tmp_path, units=["ok_unit"])
    data = json.loads(record.read_text(encoding="utf-8"))
    change(data["units"][0])
    record.write_text(json.dumps(data), encoding="utf-8")
    return record


def _set(path, value):
    def change(item):
        target = item
        for key in path[:-1]:
            target = target[key]
        if value is _DELETE:
            del target[path[-1]]
        else:
            target[path[-1]] = value
    return change


_DELETE = object()


@pytest.mark.parametrize("change, message", [
    (_set(["entry", "evidence"], "A hand-written rule."), "agent mark"),
    (_set(["entry", "parameter", "source_grade"], "checked"), "grade 'checked'"),
    (_set(["entry", "parameter", "source_grade"], "owner"), "owner_accepted"),   # grade owner with no recorded owner acceptance
    (_set(["owner_accepted"], True), "owner_accepted"),                          # an acceptance recorded for a rule graded untested
    (_set(["entry", "valid_from"], _DELETE), "keys of a label_split"),
    (_set(["entry", "parameter", "pattern"], "(?P<issuer>.+(?= Fund))"), "loader refuses"),
    (_set(["entry", "parameter", "format"], "proposed_other"), "format"),
    (_set(["entry", "target"], "rate_text"), "label_split"),
    (_set(["cik"], _DELETE), "needs unit_key"),
])
def test_the_reader_refuses_a_hand_edited_or_malformed_entry(tmp_path, change, message):
    record = _edited(tmp_path, change)
    with pytest.raises(SystemExit, match=message) as caught:
        accepted.read_record(str(record))
    assert "ok_unit" in str(caught.value)  # the message names the entry


def test_the_reader_accepts_an_untouched_record_and_an_owner_grade_with_its_acceptance(tmp_path):
    record, _ = _freeze(tmp_path, owner_accepted=["ok_unit"])
    entries = accepted.read_record(str(record))  # nothing raised: grade owner with owner_accepted true is valid
    assert sorted(e["parameter"]["format"] for e in entries[CIK]) == ["proposed_ok_unit", "proposed_y1", "proposed_y2"]
    data = json.loads(record.read_text(encoding="utf-8"))
    data["units"].append(data["units"][0])
    record.write_text(json.dumps(data), encoding="utf-8")
    with pytest.raises(SystemExit, match="listed twice"):
        accepted.read_record(str(record))


def test_a_missing_record_is_an_error(tmp_path):
    with pytest.raises(SystemExit, match="no frozen record"):
        accepted.read_record(str(tmp_path / "accepted_rules.json"))


def test_a_fixture_run_is_not_written_to_the_default_wrappers(tmp_path, monkeypatch):
    run = tmp_path / "fixture_x"
    run.mkdir()
    monkeypatch.setattr(sys, "argv", ["a.py", "--kind", "name", "--run-dir", str(run), "--check"])
    with pytest.raises(SystemExit, match="fixture run"):
        accepted.name_main()
    # with the flag but the default wrappers folder it is still refused; a scratch folder is what it needs
    monkeypatch.setattr(sys, "argv", ["a.py", "--kind", "name", "--run-dir", str(run), "--check", "--fixture"])
    with pytest.raises(SystemExit, match="fixture run"):
        accepted.name_main()
    monkeypatch.setattr(sys, "argv", ["a.py", "--kind", "name", "--run-dir", str(run), "--check", "--fixture", "--wrappers-dir", str(tmp_path)])
    with pytest.raises(SystemExit, match="no frozen record"):  # past the fixture guard: only the record is missing
        accepted.name_main()


def test_the_label_split_generator_keeps_an_agent_rule(tmp_path, monkeypatch):
    """The generator replaces every label_split entry of a wrapper except one that starts with the agent mark. Run on a copy of the
    real Blue Owl wrapper with an agent entry added: --check finds nothing to change, so the entry survives a regeneration."""
    real = json.loads((WAREHOUSE / "wrappers" / "0001812554.json").read_text(encoding="utf-8"))
    record, _ = _freeze(tmp_path, units=["ok_unit"])
    entries = {"0001812554": accepted.read_record(str(record))[CIK]}
    copy = tmp_path / "wrappers"
    copy.mkdir()
    for cik in split_gen.CIKS:
        (copy / f"{cik}.json").write_bytes((WAREHOUSE / "wrappers" / f"{cik}.json").read_bytes())
    before = len(real["reading_rules"])
    assert accepted.write_name_wrappers(entries, str(copy), ["0001812554"]) == 0
    after = json.loads((copy / "0001812554.json").read_text(encoding="utf-8"))["reading_rules"]
    assert len(after) == before + 1
    monkeypatch.setattr(split_gen, "WRAPPERS", str(copy))
    monkeypatch.setattr(sys, "argv", ["label_split_rules_to_wrappers.py", "--check"])
    split_gen.main()  # exits 1 (SystemExit) if a wrapper would change
    assert len(json.loads((copy / "0001812554.json").read_text(encoding="utf-8"))["reading_rules"]) == before + 1
