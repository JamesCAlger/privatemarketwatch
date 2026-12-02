"""Totals slice T9 part 1: the block-remediation agent's bundles, contract, sender (kind block), evaluator and recorder. No network, no
model call, no key.

The sender tests put a FAKE `anthropic` package (a folder in tmp_path) first on the path of a subprocess: the fake returns fixed replies
and fixed token counts. The recorder tests write to a store in tmp_path only. The real run folder is only read.
"""
import csv
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import pytest

WAREHOUSE = Path(__file__).resolve().parent.parent
TEXT = WAREHOUSE / "scripts" / "text"
TOTALS = WAREHOUSE / "scripts" / "totals"
RUN = WAREHOUSE / "text_runs" / "2026-11-30_block_run1"
sys.path.insert(0, str(TEXT))
sys.path.insert(0, str(TOTALS))

import block_proposal_contract as contract  # noqa: E402
import evaluate_block_proposals as ev  # noqa: E402
import export_block_bundles as export  # noqa: E402
import record_block_proposals as rbp  # noqa: E402

GOOD = {"cause": "row_counted_twice", "rows": [12], "fix_kind": "correction", "confidence": "high", "reason": "Row 12 counted twice."}
BUNDLE_KEYS = {"block", "rows", "rows_omitted"}
BLOCK_KEYS = {"level", "printed_total", "our_sum", "difference", "printing_unit", "difference_units", "member_count", "hints",
              "hint_rows", "layout_rule_needed"}
ROW_KEYS = {"i", "k", "cells", "fv", "counted"}
ROW_KINDS = {"member", "this_total", "total", "neither"}
CASE_KINDS = ("drop", "duplicate", "change", "move")


def _manifest():
    with open(RUN / "manifest.tsv", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


def _walk(obj, keys, strings, skip=("cells",)):
    """Every key and every string value of a JSON object, except the values under the keys in skip (the printed cells)."""
    if isinstance(obj, dict):
        for k, v in obj.items():
            keys.append(k)
            if k not in skip:
                _walk(v, keys, strings, skip)
    elif isinstance(obj, list):
        for v in obj:
            _walk(v, keys, strings, skip)
    elif isinstance(obj, str):
        strings.append(obj)


# ---- the exported bundles ----

@pytest.mark.skipif(not (RUN / "manifest.tsv").exists(), reason="run folder not exported")
def test_exported_bundle_counts_and_shape():
    # ceilings: 69 real bundles (the not_tied block findings of int_block_finding at 386754bc, measured 69), 40 seeded bundles (the
    # not_tied blocks of the resolved T7 seeded cases, measured 40) and 1 seeded block not bundled (the T7 blind spot, measured 1)
    manifest = _manifest()
    by_set = {}
    for m in manifest:
        by_set.setdefault(m["set"], []).append(m)
    real, seeded = sorted((RUN / "bundles" / "real").glob("*.json")), sorted((RUN / "bundles" / "seeded").glob("*.json"))
    assert (len(real), len(seeded), len(by_set["seeded_not_bundled"])) == (69, 40, 1)
    assert {p.stem for p in real} == {m["unit_key"] for m in by_set["real"]}
    assert {p.stem for p in seeded} == {m["unit_key"] for m in by_set["seeded"]}
    assert not list((RUN / "bundles").rglob("*.tsv")), "the manifest must stay outside the bundles folder"
    sizes = []
    for p in real + seeded:
        raw = p.read_text(encoding="utf-8")
        sizes.append(len(raw))
        b = json.loads(raw)
        assert set(b) == BUNDLE_KEYS and set(b["block"]) == BLOCK_KEYS, p.stem
        assert b["rows"] and all(set(r) <= ROW_KEYS and r["k"] in ROW_KINDS for r in b["rows"]), p.stem
        assert sum(r["k"] == "this_total" for r in b["rows"]) == 1, p.stem
        assert [r["i"] for r in b["rows"]] == sorted(r["i"] for r in b["rows"]), "page order"
    # ceiling 89,031 characters: the largest bundle measured (a seeded fund-total span); a larger one would change the cost estimate
    assert max(sizes) <= 89031


@pytest.mark.skipif(not (RUN / "manifest.tsv").exists(), reason="run folder not exported")
def test_no_forbidden_content_in_any_bundle():
    names, ciks = export.forbidden_terms()
    manifest = _manifest()
    contexts = {m["block_context_id"] for m in manifest if m["block_context_id"]}
    accessions = {m["accession"] for m in manifest}
    for p in sorted((RUN / "bundles").rglob("*.json")):
        raw = p.read_text(encoding="utf-8")
        assert export.forbidden_hits(raw, names, ciks) == [], p.stem
        assert not re.search(r"\d{10}-\d{2}-\d{6}", raw), "an accession number in %s" % p.stem
        assert not any(a in raw for a in accessions), p.stem
        keys, strings = [], []
        _walk(json.loads(raw), keys, strings, skip=())
        assert not any(s in contexts for s in strings), "a context id in %s" % p.stem
        assert not any(re.search(r"\b(cik|accession|context|fund|expected|case|kind|cause)", k, re.I) for k in keys), p.stem
        # no answer option of the agent appears: no string value is a cause, and no compound cause key appears anywhere (the
        # one-word cause 'rounding' is also part of the computed hint rounding_1_2_units, which is allowed)
        for cause in contract.CAUSES:
            assert cause not in strings, (cause, p.stem)
            if "_" in cause:
                assert cause not in raw, (cause, p.stem)


@pytest.mark.skipif(not (RUN / "manifest.tsv").exists(), reason="run folder not exported")
def test_seeded_bundle_holds_no_case_kind_and_no_expected_value():
    for m in _manifest():
        if m["set"] != "seeded":
            continue
        b = json.loads((RUN / "bundles" / "seeded" / (m["unit_key"] + ".json")).read_text(encoding="utf-8"))
        keys, strings = [], []
        _walk(b, keys, strings)  # the printed cells are the filing's own words and are skipped
        for kind in CASE_KINDS:
            assert not any(kind in s.lower() for s in strings), (kind, m["unit_key"])
            assert not any(kind in k.lower() for k in keys), (kind, m["unit_key"])
        raw = json.dumps(b)
        assert m["expected_cause"] not in raw and m["source_id"] not in raw
        assert "expected" not in raw.lower()


def test_forbidden_hits_finds_a_cik_and_a_name_and_not_a_longer_number():
    names, ciks = ["Example Lending Fund"], ["0001287750", "1287750"]
    assert export.forbidden_hits('{"cells":"held by EXAMPLE LENDING FUND"}', names, ciks) == ["Example Lending Fund"]
    assert export.forbidden_hits('{"fv":1287750}', names, ciks) == ["1287750"]
    # false positives: the CIK's digits inside a longer number, a name's first word alone
    assert export.forbidden_hits('{"fv":112877500,"cells":"Example Corp"}', names, ciks) == []


def test_clean_cells_redacts_a_fund_name_and_keeps_other_words():
    assert export.clean_cells(["Example Lending Fund LLC", "$", "", "12.5" + chr(0xA0)], ["Example Lending Fund"]) == "[fund] LLC | 12.5"
    # false positive: a company whose name shares a word with the fund is kept
    assert export.clean_cells(["Example Software Inc."], ["Example Lending Fund"]) == "Example Software Inc."


def test_hint_text_hides_context_ids_and_names_rows():
    shown, named = export.hint_text(["member c-12", "scale member c-13", "member c-99", "block row 304", "inside total row 667",
                                     "inside position c-875 row 1166"], {"c-12": 5, "c-13": 7})
    assert shown == ["member row 5", "scale member row 7", "member", "block row 304", "inside total row 667",
                     "inside position row 1166"]
    assert named == {5, 7, 667, 1166}  # 'block row N' names another block: not kept full
    assert export.hint_text(None, {}) == ([], set())


def test_apply_case_builds_the_scenario_membership():
    a, b = {"kind": "position", "ctx": "x", "row": 1, "sched": 1}, {"kind": "position", "ctx": "y", "row": 2, "sched": 1}
    case = {"kind": "drop", "member_context_id": "x"}
    assert export.apply_case([a, b], case, a, "case_block") == [b]
    assert export.apply_case([a, b], case, a, "enclosing") == [a, b]
    assert len(export.apply_case([a, b], dict(case, kind="duplicate"), a, "case_block")) == 3
    assert export.apply_case([a, b], dict(case, kind="move"), a, "case_block") == [b]
    assert export.apply_case([b], dict(case, kind="move"), a, "target") == [b, a]
    assert export.apply_case([a, b], dict(case, kind="change"), a, "case_block") == [a, b]  # a change alters a value, not membership


# ---- contract ----

def test_valid_block_reply_accepts_good_replies():
    assert contract.valid_block_reply(GOOD) is None
    assert contract.valid_block_reply(dict(GOOD, cause="cannot_tell", rows=[], fix_kind="none", confidence="low")) is None


def test_valid_block_reply_rejects_bad_replies():
    for bad, why in ((dict(GOOD, cause="typo_in_filing"), "value of cause"), (dict(GOOD, fix_kind="plug"), "value of fix_kind"),
                     (dict(GOOD, confidence="certain"), "confidence"), (dict(GOOD, rows=[True]), "rows"),
                     (dict(GOOD, rows=["12"]), "rows"), (dict(GOOD, rows=list(range(contract.MAX_ROWS + 1))), "rows"),
                     (dict(GOOD, reason="x" * (contract.MAX_REASON + 1)), "reason"),
                     (dict(GOOD, extra=1), "keys differ from the schema")):
        assert contract.valid_block_reply(bad) == why, bad
    missing = dict(GOOD)
    del missing["rows"]
    assert contract.valid_block_reply(missing) == "keys differ from the schema"
    assert contract.valid_block_reply([GOOD]) == "keys differ from the schema"


def test_two_objects_are_rejected_one_object_and_a_fenced_one_are_accepted():
    one = json.dumps(GOOD)
    assert contract.parse_block_reply(one) == (GOOD, None)
    assert contract.parse_block_reply("```json\n" + one + "\n```") == (GOOD, None)
    assert contract.parse_block_reply(one + one) == (None, "two objects")
    assert contract.parse_block_reply("no json") == (None, "not JSON")
    # pilot 2026-12-01: working text before one final object is accepted; text after it, or a second object, is not
    assert contract.parse_block_reply("Row 12 prints 4,751.\n\n" + one) == (GOOD, None)
    assert contract.parse_block_reply("Row 12 prints 4,751.\n\n" + one + "\nmore text") == (None, "text after the last object")
    assert contract.parse_block_reply("working\n" + one + "\n" + one) == (None, "two objects")
    assert contract.parse_block_reply('working\n{"fix_kind":"none"}\n' + one) == (None, "two objects")
    reordered = dict(reversed(list(GOOD.items())))
    assert contract.parse_block_reply("working\n" + json.dumps(reordered)) == (GOOD, None)


def test_duplicate_key_and_malformed_final_object_are_rejected():
    """Review 2 minor 6 (2026-12-01): a repeated key is refused on both paths (bare object, and working text then the object);
    a final object that is malformed or cut off is refused as not JSON."""
    dup = '{"cause": "rounding", "rows": [], "fix_kind": "none", "confidence": "low", "reason": "r", "cause": "cannot_tell"}'
    assert contract.parse_block_reply(dup) == (None, "duplicate key")
    assert contract.parse_block_reply("working first\n" + dup) == (None, "duplicate key")
    assert contract.parse_block_reply("```json\n" + dup + "\n```") == (None, "duplicate key")
    one = json.dumps(GOOD)
    assert contract.parse_block_reply("working\n" + one[:-10]) == (None, "not JSON")  # truncated
    assert contract.parse_block_reply("working\n" + one.replace('"rows": [12]', '"rows": [12,]')) == (None, "not JSON")
    # FALSE POSITIVE: a key name inside a string value is not a repeated key
    nested = dict(GOOD, reason='says "cause": twice')
    assert contract.parse_block_reply("working\n" + json.dumps(nested)) == (nested, None)


def _snapshot(folder):
    return {str(p.relative_to(folder)): p.read_bytes() for p in folder.rglob("*") if p.is_file()}


def test_export_refuses_to_overwrite_prior_run(tmp_path, monkeypatch):
    run = tmp_path / "run"
    run.mkdir()
    export.reserve_run_folder(run)
    original = run / "bundles" / "existing.json"
    original.write_text("old evidence", encoding="ascii")
    before = _snapshot(run)
    monkeypatch.setattr(sys, "argv", ["export_block_bundles.py", str(run), "--db", "unused"])
    assert export.main() == 1
    assert _snapshot(run) == before


def test_reparse_block_raw_on_a_temporary_folder(tmp_path):
    """Review 2 minor 6 (2026-12-01): reparse_block_raw.py on a temp run folder. --check writes nothing; the default mode writes
    the accepted reply as .json, renames its raw file, leaves the rejected raw as it was, and touches nothing else. It runs as a
    subprocess with the temp folder as working directory, so a stray relative write would land in tmp_path and be seen."""
    run = tmp_path / "run"
    proposals = run / "proposals"
    proposals.mkdir(parents=True)
    other = tmp_path / "other.txt"
    other.write_text("untouched", encoding="utf-8")
    (proposals / "u1_fwd.raw.txt").write_text("Row 12 prints 4,751.\n\n" + json.dumps(GOOD), encoding="utf-8")
    (proposals / "u2_fwd.raw.txt").write_text("working\n" + json.dumps(GOOD) + "\n" + json.dumps(GOOD), encoding="utf-8")
    script = str(TEXT / "reparse_block_raw.py")
    before = _snapshot(tmp_path)
    r = subprocess.run([sys.executable, script, str(run), "--check"], capture_output=True, text=True, cwd=tmp_path, timeout=120)
    # the accepted-now reply was saved as rejected: --check reports it as different and changes nothing
    assert r.returncode == 1 and "raw replies same 1, different 1" in r.stdout, r.stdout + r.stderr
    assert _snapshot(tmp_path) == before
    r = subprocess.run([sys.executable, script, str(run)], capture_output=True, text=True, cwd=tmp_path, timeout=120)
    assert r.returncode == 0 and "accepted 1, still rejected 1" in r.stdout, r.stdout + r.stderr
    after = _snapshot(tmp_path)
    assert set(after) - set(before) == {os.path.join("run", "proposals", "u1_fwd.json"),
                                        os.path.join("run", "proposals", "u1_fwd.raw.accepted.txt")}
    assert set(before) - set(after) == {os.path.join("run", "proposals", "u1_fwd.raw.txt")}
    assert json.loads(after[os.path.join("run", "proposals", "u1_fwd.json")]) == GOOD
    for name in ("other.txt", os.path.join("run", "proposals", "u2_fwd.raw.txt")):
        assert after[name] == before[name]
    # after the rewrite, --check finds every saved reply the same
    r = subprocess.run([sys.executable, script, str(run), "--check"], capture_output=True, text=True, cwd=tmp_path, timeout=120)
    assert r.returncode == 0 and "raw replies same 2, different 0" in r.stdout, r.stdout + r.stderr


def test_prompt_orders_reverse_the_options_and_carry_the_rules():
    fwd, rev = contract.block_system_prompt("fwd"), contract.block_system_prompt("rev")
    assert fwd != rev
    assert fwd.index("- row_missing_from_data:") < fwd.index("- cannot_tell:")
    assert rev.index("- cannot_tell:") < rev.index("- row_missing_from_data:")
    assert rev.index("- none:") < rev.index("- extractor:")
    for needle in ("Use only the rows given", "may be chance matches", "Do not assume the printed total is right",
                   "cannot_tell is a valid answer"):
        assert needle.lower() in fwd.lower(), needle
    for hint in ("0001", "Blackstone", "Blue Owl", "Ares", "HPS", "Apollo", "BCRED"):
        assert hint not in fwd
    assert all(ord(ch) < 128 for ch in fwd)


# ---- sender (kind block) ----

FAKE_ANTHROPIC = '''
class APIStatusError(Exception):
    pass
class APIConnectionError(Exception):
    pass
class _T:
    type = "text"
    def __init__(self, text):
        self.text = text
class _R:
    stop_reason = "end_turn"
    def __init__(self, text):
        self.content = [_T(text)]
        class U:
            input_tokens = 1000000
            output_tokens = 0
            cache_read_input_tokens = 0
            cache_creation_input_tokens = 0
        self.usage = U()
class _M:
    def create(self, **kw):
        assert kw["max_tokens"] == 2000, kw["max_tokens"]
        assert kw["model"] == "claude-sonnet-5-5", kw["model"]
        assert kw["system"][0]["cache_control"] == {"type": "ephemeral"}
        assert "block of the schedule of investments" in kw["system"][0]["text"]
        return _R(REPLY)
class Anthropic:
    def __init__(self, **kw):
        self.messages = _M()
REPLY = %s
'''


def _sender_env(tmp_path, reply_text):
    fake = tmp_path / "fake"
    fake.mkdir()
    (fake / "anthropic.py").write_text(FAKE_ANTHROPIC % repr(reply_text), encoding="utf-8")
    env_file = tmp_path / "env.txt"
    env_file.write_text("ANTHROPIC_API" + "_KEY=not-a-key\n", encoding="utf-8")
    env = dict(os.environ)
    env["PYTHONPATH"] = str(fake)
    return env_file, env


def _bundles(tmp_path, n):
    d = tmp_path / "run" / "bundles" / "seeded"
    d.mkdir(parents=True)
    for i in range(n):
        (d / ("u%02d.json" % i)).write_text(json.dumps({"block": {"level": "subtotal"}, "rows": [], "rows_omitted": 0}), encoding="utf-8")
    return d


def _send(tmp_path, env_file, env, *extra):
    run = tmp_path / "run"
    return subprocess.run([sys.executable, str(TEXT / "propose_rules.py"), str(run / "bundles" / "seeded"), str(run), str(env_file),
                           "--kind", "block", "--workers", "1", *extra], capture_output=True, text=True, env=env, timeout=120)


def test_sender_block_default_ceiling_is_20_usd_and_resume_skips_answers(tmp_path):
    env_file, env = _sender_env(tmp_path, json.dumps(GOOD))
    _bundles(tmp_path, 6)  # 12 requests of 2 USD each (the fake reports 1M uncached input tokens)
    r = _send(tmp_path, env_file, env)
    assert r.returncode == 3, r.stdout + r.stderr
    assert "ceiling 20 USD reached" in r.stdout and "2 requests were NOT sent" in r.stdout
    assert len(list((tmp_path / "run" / "proposals").glob("*.json"))) == 10
    r2 = _send(tmp_path, env_file, env, "--max-usd", "100")
    assert r2.returncode == 0 and "10 requests already have a file" in r2.stdout
    assert len(list((tmp_path / "run" / "proposals").glob("*.json"))) == 12
    assert len(list(csv.DictReader(open(tmp_path / "run" / "usage.csv", encoding="utf-8")))) == 12
    assert "not-a-key" not in r.stdout + r.stderr + r2.stdout + r2.stderr


def test_sender_block_keeps_an_invalid_reply_raw(tmp_path):
    env_file, env = _sender_env(tmp_path, json.dumps(dict(GOOD, cause="plugged")))
    _bundles(tmp_path, 1)
    r = _send(tmp_path, env_file, env, "--max-usd", "100")
    assert r.returncode == 0, r.stdout + r.stderr
    assert not list((tmp_path / "run" / "proposals").glob("*.json"))
    assert len(list((tmp_path / "run" / "proposals").glob("*.raw.txt"))) == 2


def test_sender_block_dry_run_needs_no_key_and_no_package(tmp_path):
    _bundles(tmp_path, 2)
    run = tmp_path / "run"
    r = subprocess.run([sys.executable, str(TEXT / "propose_rules.py"), str(run / "bundles" / "seeded"), str(run),
                        str(tmp_path / "missing.env"), "--kind", "block", "--dry-run"], capture_output=True, text=True, timeout=120)
    assert r.returncode == 0, r.stderr
    assert "DRY RUN: 4 requests (2 bundles x 2 orders)" in r.stdout and "ceiling --max-usd 20" in r.stdout
    assert "DRY RUN estimate with caching (characters per token 2.06)" in r.stdout
    assert "output allowed per request: 2000" in r.stdout
    assert not (run / "proposals").exists() and not (run / "usage.csv").exists()


# ---- evaluator ----

MCOLS = export.MANIFEST_COLUMNS


def _m(uk, set_, **kw):
    row = {c: "" for c in MCOLS}
    row.update({"unit_key": uk, "set": set_, "source_id": "f_" + uk, "level": "subtotal", "status": "not_tied", "difference": "0"})
    row.update(kw)
    return row


def _write_run(tmp_path, manifest, replies, raws=()):
    run = tmp_path / "2026-11-30_block_test"
    (run / "proposals").mkdir(parents=True)
    with open(run / "manifest.tsv", "w", encoding="utf-8", newline="") as f:
        f.write("\t".join(MCOLS) + "\n")
        for m in manifest:
            f.write("\t".join(m[c] for c in MCOLS) + "\n")
    for (uk, order), reply in replies.items():
        (run / "proposals" / ("%s_%s.json" % (uk, order))).write_text(json.dumps(reply), encoding="utf-8")
    for uk, order in raws:
        (run / "proposals" / ("%s_%s.raw.txt" % (uk, order))).write_text("not json", encoding="utf-8")
    return run


def _evaluated_run(tmp_path):
    manifest = [
        _m("s1", "seeded", case_kind="duplicate", role="case_block", expected_cause="row_counted_twice", expected_rows="12"),
        _m("s2", "seeded", case_kind="drop", role="case_block", expected_cause="row_missing_from_data", expected_rows="40"),
        _m("s3", "seeded", case_kind="change", role="enclosing", expected_cause="value_wrong_scale", expected_rows="7"),
        _m("s4", "seeded", case_kind="move", role="target", expected_cause="row_in_wrong_block", expected_rows="9"),
        _m("", "seeded_not_bundled", source_id="case_b", case_kind="drop", status="tied", expected_cause="cannot_tell"),
        _m("r1", "real", difference="-5000", difference_units="-5"),
        _m("r2", "real", difference="900000", difference_units="900"),
        _m("r3", "real", difference="100"),
    ]
    wrong_high = dict(GOOD, cause="printed_total_wrong", rows=[3], fix_kind="disposition_as_filed")
    replies = {("s1", "fwd"): GOOD, ("s1", "rev"): GOOD,
               ("s2", "fwd"): wrong_high, ("s2", "rev"): dict(GOOD, cause="row_missing_from_data", rows=[40], fix_kind="layout_rule"),
               ("s3", "fwd"): dict(GOOD, cause="cannot_tell", rows=[], fix_kind="none"),  # high and cannot_tell: not confident-and-wrong
               ("s3", "rev"): dict(GOOD, cause="value_wrong_other", confidence="low"),  # wrong but low: not confident-and-wrong
               ("r1", "fwd"): wrong_high, ("r1", "rev"): dict(wrong_high, confidence="medium", rows=[3, 4]),
               ("r2", "fwd"): GOOD, ("r2", "rev"): dict(GOOD, fix_kind="extractor")}
    return _write_run(tmp_path, manifest, replies, raws=[("r3", "fwd")])


def test_evaluator_seeded_measures(tmp_path):
    run = _evaluated_run(tmp_path)
    seeded, blind, real = ev.evaluate(run)
    by = {u["m"]["unit_key"]: u for u in seeded}
    assert by["s1"]["fwd_right"] and by["s1"]["rev_right"] and by["s1"]["fwd_row"] and by["s1"]["agree"]
    assert not by["s2"]["fwd_right"] and by["s2"]["rev_right"] and by["s2"]["rev_row"] and not by["s2"]["fwd_row"]
    assert by["s2"]["fwd_conf_wrong"] and not by["s2"]["rev_conf_wrong"]
    assert not by["s3"]["fwd_conf_wrong"] and not by["s3"]["rev_conf_wrong"]
    assert not by["s4"]["sent"]
    assert len(blind) == 1 and len(real) == 3
    assert ev.block_main(run) == 0
    text = (run / "evaluation.txt").read_text(encoding="ascii")
    first = text.splitlines()[0].lower()
    assert "errors we planted, not on real ones" in first and "a lead, not a verdict" in first
    assert "bundles 4, sent (at least one reply file) 3, not sent 1" in text
    assert "blind spot" in text and "case case_b" in text
    all_line = [l for l in text.splitlines() if l.startswith("all\t")][0].split("\t")
    # units 3 sent; cause right fwd 1 of 3 (s1), rev 2 of 3 (s1, s2); both agree and right 1 of 3; confident and wrong 1 reply
    assert all_line[1:4] == ["3", "1 of 3 (33%)", "2 of 3 (67%)"] and all_line[4] == "1 of 3 (33%)" and all_line[-1] == "1"


def test_evaluator_real_list_most_dollars_first_and_proposals_file(tmp_path):
    run = _evaluated_run(tmp_path)
    ev.block_main(run)
    text = (run / "evaluation.txt").read_text(encoding="ascii")
    listing = text.split("most dollars first")[1]
    assert listing.index("int_block_finding:f_r2") < listing.index("int_block_finding:f_r1") < listing.index("int_block_finding:f_r3")
    with open(run / "block_proposals.tsv", encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE, escapechar="\\"))
    by = {r["unit_key"]: r for r in rows}
    assert [r["unit_key"] for r in rows] == ["r2", "r1", "r3"]
    assert by["r1"]["agree"] == "yes" and by["r1"]["confidence"] == "medium" and by["r1"]["rows"] == "3"
    assert by["r2"]["agree"] == "no" and by["r2"]["cause"] == ""  # same cause, different fix kind: not agreeing
    assert by["r3"]["agree"] == "no" and by["r3"]["fwd_state"] == "invalid"


# ---- recorder (writes a store in tmp_path only) ----

SEEN = '{"difference":"-5000","filed_value":"10000","our_sum":"5000"}'


def _lookup(fid):
    return None if fid.endswith("unknown") else {"check": "int_block_finding", "cik": "0000000001", "seen": SEEN}


def _tmp_store(tmp_path):
    return tmp_path / "decisions", tmp_path / "hashes.txt"


def _write_bundle(run, unit, compact, *, total=10000, total_members=5000, difference=-5000):
    """A real bundle with one member row and one total row."""
    member = {"i": 3, "k": "member", "fv": 100, "counted": 1}
    if not compact:
        member["cells"] = "Acme | 100"
    folder = run / "bundles" / "real"
    folder.mkdir(parents=True, exist_ok=True)
    block = {"printed_total": total, "our_sum": total_members, "difference": difference}
    rows = [member, {"i": 4, "k": "this_total", "fv": total, "cells": "Total"}]
    (folder / (unit + ".json")).write_text(json.dumps({"block": block, "rows": rows, "rows_omitted": 0}), encoding="utf-8")


def test_recorder_records_agreeing_proposals_only_as_the_run_agent(tmp_path):
    run = _evaluated_run(tmp_path)
    ev.block_main(run)
    tsv = run / "block_proposals.tsv"
    key = export.unit_key("f_r1")
    tsv.write_text(tsv.read_text(encoding="utf-8").replace("r1\t", key + "\t", 1), encoding="utf-8")
    _write_bundle(run, key, compact=False)
    store, hashes = _tmp_store(tmp_path)
    counts = rbp.record(run, store, hashes, _lookup, at="2026-12-01")
    assert counts == {"lines": 3, "not_agreeing": 2, "held_compact": 0, "recorded": 1, "already": 0, "refused": 0}
    lines = [json.loads(l) for p in store.glob("*.jsonl") for l in p.read_text(encoding="utf-8").splitlines()]
    assert len(lines) == 1
    d = lines[0]
    assert d["kind"] == "proposal" and d["by"] == "agent:2026-11-30_block_test" and d["finding_id"] == "int_block_finding:f_r1"
    assert d["class"] == "as_filed" and d["seen"] == SEEN and "printed_total_wrong" in d["reason"] and "rows 3 " in d["evidence"]
    assert rbp.rd.verify(store, hashes) == []
    # a second invocation (another day) records nothing new
    again = rbp.record(run, store, hashes, _lookup, at="2026-12-02")
    assert again["recorded"] == 0 and again["already"] == 1


def test_recorder_refuses_other_kinds_disagreement_and_unknown_findings(tmp_path):
    row = {"finding_id": "int_block_finding:f", "unit_key": "u", "agree": "yes", "cause": "rounding", "fix_kind": "none",
           "confidence": "low", "rows": "", "fwd_reason": "within a unit", "difference": "-5000"}
    with pytest.raises(ValueError, match="only proposals"):
        rbp.make_decision(row, "run1", _lookup(row["finding_id"]), kind="disposition")
    with pytest.raises(ValueError, match="do not agree"):
        rbp.make_decision(dict(row, agree="no"), "run1", _lookup(row["finding_id"]))
    with pytest.raises(ValueError, match="not in the last build"):
        rbp.make_decision(dict(row, finding_id="int_block_finding:unknown"), "run1", None)
    ok = rbp.make_decision(row, "run1", _lookup(row["finding_id"]))
    assert ok["kind"] == "proposal" and ok["by"] == "agent:run1" and ok["class"] is None
    # final fix wave (review minor 6): the difference the agent saw must be the finding's difference today
    with pytest.raises(ValueError, match="not the finding's difference today"):
        rbp.make_decision(dict(row, difference="-4000"), "run1", _lookup(row["finding_id"]))
    with pytest.raises(ValueError, match="cannot be compared"):
        rbp.make_decision(dict(row, difference=""), "run1", _lookup(row["finding_id"]))
    # the same number written another way is the same difference (FALSE POSITIVE)
    assert rbp.make_decision(dict(row, difference="-5000.00"), "run1", _lookup(row["finding_id"]))["kind"] == "proposal"


def test_recorder_holds_every_cause_on_compact_bundles(tmp_path):
    """Ruling 24, widened by review 2 important I1 (2026-12-01): an agreeing line whose bundle compacted a member row is held,
    not recorded, whatever its cause (`rounding` and `row_missing_from_data` here). A line of each of those causes on a full
    bundle is recorded (FALSE POSITIVES). A line with no bundle file and a line whose difference changed are refused."""
    run = tmp_path / "2026-11-30_block_hold"
    run.mkdir()
    cols = ["unit_key", "finding_id", "difference", "agree", "cause", "fix_kind", "confidence", "rows", "fwd_reason"]
    lines = [("full", "rounding", "-5000"), ("compact", "rounding", "-5000"), ("other", "row_missing_from_data", "-5000"),
             ("otherfull", "row_missing_from_data", "-5000"), ("nobundle", "rounding", "-5000"), ("moved", "rounding", "-4000")]
    with open(run / "block_proposals.tsv", "w", encoding="utf-8", newline="") as f:
        f.write("\t".join(cols) + "\n")
        for uk, cause, diff in lines:
            f.write("\t".join([export.unit_key("f_" + uk), "int_block_finding:f_" + uk, diff, "yes", cause, "disposition_as_filed", "medium", "",
                               "reason " + uk]) + "\n")
    for name, compact in (("full", False), ("compact", True), ("other", True), ("otherfull", False), ("moved", False)):
        _write_bundle(run, export.unit_key("f_" + name), compact=compact)
    store, hashes = _tmp_store(tmp_path)
    counts = rbp.record(run, store, hashes, _lookup, at="2026-12-01")
    assert counts == {"lines": 6, "not_agreeing": 0, "held_compact": 2, "recorded": 2, "already": 0, "refused": 2}
    recorded = sorted(json.loads(l)["finding_id"] for p in store.glob("*.jsonl") for l in p.read_text(encoding="utf-8").splitlines())
    assert recorded == ["int_block_finding:f_full", "int_block_finding:f_otherfull"]


def test_recorder_has_no_by_option():
    with pytest.raises(SystemExit):
        rbp.main(["somewhere", "--by", "owner"])


@pytest.mark.parametrize(("case", "error"), [
    ("stale", "printed_total"),
    ("wrong_key", "unit key does not match"),
    ("bad_row", "absent from the bundle"),
])
def test_recorder_refuses_stale_mismatched_or_missing_bundle_evidence(tmp_path, capsys, case, error):
    run = tmp_path / "run"
    key = export.unit_key("f")
    _write_bundle(run, key, compact=False, total=10001 if case == "stale" else 10000,
                  total_members=5001 if case == "stale" else 5000)
    row = {"finding_id": "int_block_finding:g" if case == "wrong_key" else "int_block_finding:f",
           "unit_key": key, "difference": "-5000", "agree": "yes", "cause": "rounding",
           "fix_kind": "none", "confidence": "low", "rows": "3", "rev_rows": "3,999" if case == "bad_row" else "3"}
    (run / "block_proposals.tsv").write_text("\t".join(row) + "\n" + "\t".join(row.values()) + "\n", encoding="ascii")
    store, hashes = _tmp_store(tmp_path)
    counts = rbp.record(run, store, hashes, _lookup, dry_run=True)
    assert counts["refused"] == 1 and counts["recorded"] == 0
    assert error in capsys.readouterr().out
