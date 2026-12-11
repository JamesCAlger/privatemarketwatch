"""Text slice C task C7 part 1: the class reader's bundle, contract, cost stop and evaluator. No network, no model call, no key.

The end-to-end tests of the sender put a FAKE `anthropic` package (a folder in tmp_path) first on the path of a subprocess: the fake
returns fixed replies and fixed token counts. Everything is written to tmp_path; the real run folder is only read.
"""
import csv
import json
import os
import subprocess
import sys
from pathlib import Path

import pytest
import duckdb

WAREHOUSE = Path(__file__).resolve().parent.parent
SCRIPTS = WAREHOUSE / "scripts" / "text"
RUN = WAREHOUSE / "text_runs" / "2026-11-30_class_run1"
sys.path.insert(0, str(SCRIPTS))

import class_proposal_contract as contract  # noqa: E402
import cost_guard  # noqa: E402
import evaluate_class_reader as ev  # noqa: E402
import export_class_bundles as export  # noqa: E402

GOOD = {"category": "loan", "lien": "not_stated", "instrument_type": "term_loan", "issuer_kind": "not_stated",
        "confidence": {"category": "high", "lien": "medium", "instrument_type": "high", "issuer_kind": "high"}, "reason": "Term loan."}
CELL_KEYS = {"source_kind", "text", "heading_paths", "more_paths"}
HEADING_KEYS = {"source_kind", "text", "level", "cells_under", "more_cells"}


def _vocab(cik, source, text, printed, **kw):
    row = {"cik": cik, "source": source, "text": text, "text_printed": printed, "category": "", "lien": "", "instrument_type": "",
           "issuer_kind": "", "under_category": "", "states_no_class": "false", "unsure_other": ""}
    row.update(kw)
    return row


# ---- bundle ----

def test_bundle_query_orders_headings_outermost_first():
    with duckdb.connect() as con:
        con.execute("""
            create table int_row_corrected as select '1' as cik, 'A' as accession, 'p' as context_id, true as is_published;
            create table int_name_corrected as
            select 'A' as accession, 'p' as context_id, field, value, true as is_published
            from (values ('instrument_text', 'Term Loan'), ('issuer', 'Acme Corp')) v(field, value);
            create table int_position_heading as
            select 'A' as accession, 'p' as context_id, level as heading_level, text
            from (values (3, 'Debt'), (2, 'First Lien (continued)'), (1, 'Software'), (0, 'Acme Corp')) v(level,text);
            create table page_name_mark_pattern as
            select 'footnote_digit_mark_trailing' as pattern_id, '\\([0-9]+\\)$' as pattern;
        """)
        paths = con.execute(export.SQL_PATHS).fetchall()
        under = con.execute(export.SQL_UNDER).fetchall()
    assert paths == [('1', 'term loan', 'Debt > First Lien > Software', 1)]
    assert next(r[2] for r in under if r[1] == 'debt') == 3
    assert '0 is the innermost level; larger levels are outer' in contract.class_system_prompt('fwd')


def test_bundle_has_no_forbidden_content():
    vocab = [_vocab("0000000001", "instrument_text", "term loan", "Term Loan", category="loan", lien="first_lien",
                    instrument_type="term_loan", issuer_kind="fund_vehicle"),
             _vocab("0000000001", "heading", "firstliendebt", "First Lien Debt", category="debt_unspecified", lien="first_lien")]
    paths = [("0000000001", "term loan", "First Lien Debt > Software", 5), ("0000000001", "term loan", "Second Lien Debt", 2),
             ("0000000001", "term loan", "A", 1), ("0000000001", "term loan", "B", 1), ("0000000001", "term loan", "", 9)]
    under = [("0000000001", "firstliendebt", 1, "Term Loan", 7), ("0000000001", "firstliendebt", 1, "Revolver", 3),
             ("0000000001", "firstliendebt", 1, "", 4)]
    built = export.build_bundles(vocab, paths, under, {})
    assert len(built) == 2
    by_source = {v["source"]: b for _, b, v in built}
    cell, heading = by_source["instrument_text"], by_source["heading"]
    assert set(cell) == CELL_KEYS and set(heading) == HEADING_KEYS
    # the most positions first, at most 3 paths, the rest counted, an empty path is not a path
    assert [p["path"] for p in cell["heading_paths"]] == ["First Lien Debt > Software", "Second Lien Debt", "A"]
    assert cell["more_paths"] == 1
    assert heading["cells_under"] == ["Term Loan", "Revolver"] and heading["more_cells"] == 0 and heading["level"] == 1
    # nothing of ours: no vocabulary value appears as a field or a value of a field, no CIK, no rule id
    for _, b, v in built:
        text = json.dumps(b)
        for forbidden in ("category", "lien", "instrument_type", "issuer_kind", "rule_id", "cik", "fund", "issuer", "amount",
                          "fair_value", "0000000001", "first_lien", "term_loan", "fund_vehicle", "debt_unspecified"):
            assert forbidden not in text.replace(b["text"], ""), forbidden


def test_bundle_unit_key_is_a_hash_of_fund_source_text_and_distinct():
    a = export.unit_key("0000000001", "heading", "x")
    assert a == export.unit_key("0000000001", "heading", "x") and len(a) == 16
    assert a != export.unit_key("0000000002", "heading", "x") and a != export.unit_key("0000000001", "instrument_text", "x")


def test_bundle_unknown_source_is_refused():
    with pytest.raises(ValueError):
        export.build_bundles([_vocab("1", "other", "k", "K")], [], [], {})


@pytest.mark.skipif(not (RUN / "manifest.tsv").exists(), reason="run folder not exported")
def test_exported_bundles_have_only_the_allowed_keys_and_none_of_our_values():
    # ceiling 459: one bundle per distinct (fund, source, text) of the vocabulary (measured 459)
    with open(RUN / "manifest.tsv", encoding="utf-8", newline="") as f:
        manifest = list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))
    files = sorted((RUN / "bundles").glob("*.json"))
    assert len(files) == len(manifest) == 459
    assert not list((RUN / "bundles").glob("*.tsv")), "the manifest must stay outside the bundles folder"
    by_key = {m["unit_key"]: m for m in manifest}
    for p in files:
        b = json.loads(p.read_text(encoding="utf-8"))
        m = by_key[p.stem]
        assert set(b) == (CELL_KEYS if m["source"] == "instrument_text" else HEADING_KEYS), p.stem
        raw = p.read_text(encoding="utf-8")
        assert m["cik"] not in raw
        # no vocabulary value as a field
        for fld in ("category", "lien", "instrument_type", "issuer_kind"):
            assert fld not in b


# ---- contract ----

def test_valid_class_reply_accepts_a_good_reply():
    assert contract.valid_class_reply(GOOD) is None
    ok = json.loads(json.dumps(GOOD))
    ok["category"] = "cannot_tell"
    assert contract.valid_class_reply(ok) is None


def test_valid_class_reply_rejects_bad_replies():
    bad = json.loads(json.dumps(GOOD))
    bad["category"] = "senior_loan"  # not in the list
    assert contract.valid_class_reply(bad) is not None
    bad = json.loads(json.dumps(GOOD))
    bad["issuer_kind"] = "company"  # the issuer-kind list holds fund_vehicle only
    assert contract.valid_class_reply(bad) is not None
    bad = json.loads(json.dumps(GOOD))
    del bad["lien"]
    assert contract.valid_class_reply(bad) is not None
    bad = json.loads(json.dumps(GOOD))
    bad["confidence"]["lien"] = "certain"
    assert contract.valid_class_reply(bad) is not None
    bad = json.loads(json.dumps(GOOD))
    bad["extra"] = 1
    assert contract.valid_class_reply(bad) is not None
    assert contract.valid_class_reply([GOOD]) is not None


def test_two_objects_are_rejected_one_object_and_a_fenced_one_are_accepted():
    one = json.dumps(GOOD)
    assert contract.parse_class_reply(one)[0] == GOOD
    assert contract.parse_class_reply("```json\n" + one + "\n```")[0] == GOOD
    obj, why = contract.parse_class_reply(one + "\n" + one)
    assert obj is None and why
    assert contract.parse_class_reply("no json")[0] is None


def test_prompt_orders_reverse_the_options_and_carry_the_rules():
    fwd, rev = contract.class_system_prompt("fwd"), contract.class_system_prompt("rev")
    assert fwd != rev
    assert fwd.index("- loan:") < fwd.index("- other:")
    assert rev.index("- other:") < rev.index("- loan:")
    for needle in ("answer only from the printed words", "not_stated", "cannot_tell", "No value outside the lists"):
        assert needle.lower() in fwd.lower()
    # no fund-specific hint: no CIK and no fund name in the prompt
    for hint in ("0001", "Blackstone", "Blue Owl", "Ares", "HPS", "Apollo", "BCRED"):
        assert hint not in fwd


# ---- cost stop ----

def test_cost_guard_accounting_and_stop():
    g = cost_guard.CostGuard(max_usd=1.0)
    assert not g.reached()
    g.add(250_000, 0)  # 0.50 USD
    assert not g.reached() and abs(g.spent - 0.5) < 1e-9
    g.add(0, 50_000)  # 0.50 USD
    assert g.reached()
    assert abs(cost_guard.cost_usd(1_000_000, 1_000_000) - 12.0) < 1e-9
    # earlier spend counts
    assert cost_guard.CostGuard(1.0, spent_usd=1.0).reached()


def test_spent_in_usage_csv(tmp_path):
    p = tmp_path / "usage.csv"
    assert cost_guard.spent_in_usage_csv(p) == 0.0
    p.write_text("unit_key,order,in,out,secs,stop,ok\nu,fwd,1000000,100000,1,end_turn,True\n", encoding="utf-8")
    assert abs(cost_guard.spent_in_usage_csv(p) - 3.0) < 1e-9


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
        import json
        assert kw["max_tokens"] == 2000, kw["max_tokens"]
        assert kw["system"][0]["cache_control"] == {"type": "ephemeral"}
        return _R(json.dumps(REPLY))
class Anthropic:
    def __init__(self, **kw):
        self.messages = _M()
REPLY = %s
'''


def _sender_env(tmp_path):
    fake = tmp_path / "fake"
    fake.mkdir()
    (fake / "anthropic.py").write_text(FAKE_ANTHROPIC % repr(GOOD), encoding="utf-8")
    env_file = tmp_path / "env.txt"
    env_file.write_text("ANTHROPIC_API" + "_KEY=not-a-key\n", encoding="utf-8")
    env = dict(os.environ)
    env["PYTHONPATH"] = str(fake)
    return env_file, env


def _bundles(tmp_path, n):
    d = tmp_path / "run" / "bundles"
    d.mkdir(parents=True)
    for i in range(n):
        (d / ("u%02d.json" % i)).write_text(json.dumps({"source_kind": "instrument_cell", "text": "Term Loan %d" % i,
                                                         "heading_paths": [], "more_paths": 0}), encoding="utf-8")
    return d


def _send(tmp_path, env_file, env, *extra):
    run = tmp_path / "run"
    return subprocess.run([sys.executable, str(SCRIPTS / "propose_rules.py"), str(run / "bundles"), str(run), str(env_file),
                           "--kind", "class", "--workers", "1", *extra], capture_output=True, text=True, env=env, timeout=120)


def test_sender_stops_at_the_ceiling_writes_what_it_got_and_resumes(tmp_path):
    env_file, env = _sender_env(tmp_path)
    _bundles(tmp_path, 3)  # 6 requests of 2 USD each (the fake reports 1M input tokens)
    r = _send(tmp_path, env_file, env, "--max-usd", "3")
    assert r.returncode == 3, r.stdout + r.stderr
    assert "4 requests were NOT sent" in r.stdout
    props = sorted((tmp_path / "run" / "proposals").glob("*.json"))
    assert len(props) == 2  # two sent (2 + 2 USD passes 3), written
    usage = list(csv.DictReader(open(tmp_path / "run" / "usage.csv", encoding="utf-8")))
    assert len(usage) == 2 and all(u["in"] == "1000000" for u in usage)
    # resume: the two answered requests are skipped; the earlier 4 USD count against the ceiling, so a ceiling of 5 sends one more
    r2 = _send(tmp_path, env_file, env, "--max-usd", "5")
    assert r2.returncode == 3 and "2 requests already have a file" in r2.stdout
    assert len(list((tmp_path / "run" / "proposals").glob("*.json"))) == 3
    assert len(list(csv.DictReader(open(tmp_path / "run" / "usage.csv", encoding="utf-8")))) == 3
    # a ceiling high enough sends the rest and exits 0
    r3 = _send(tmp_path, env_file, env, "--max-usd", "100")
    assert r3.returncode == 0, r3.stdout + r3.stderr
    assert len(list((tmp_path / "run" / "proposals").glob("*.json"))) == 6


def test_sender_limit_and_no_key_in_output(tmp_path):
    env_file, env = _sender_env(tmp_path)
    _bundles(tmp_path, 3)
    r = _send(tmp_path, env_file, env, "--limit", "1", "--max-usd", "100")
    assert r.returncode == 0
    assert len(list((tmp_path / "run" / "proposals").glob("*.json"))) == 2  # one unit, two orders
    assert "not-a-key" not in r.stdout + r.stderr
    assert "not-a-key" not in "".join(p.read_text(encoding="utf-8") for p in (tmp_path / "run").rglob("*") if p.is_file())


def test_sender_dry_run_needs_no_key_and_no_package(tmp_path):
    _bundles(tmp_path, 2)
    run = tmp_path / "run"
    r = subprocess.run([sys.executable, str(SCRIPTS / "propose_rules.py"), str(run / "bundles"), str(run), str(tmp_path / "missing.env"),
                        "--kind", "class", "--dry-run"], capture_output=True, text=True, timeout=120)
    assert r.returncode == 0, r.stderr
    assert "DRY RUN: 4 requests (2 bundles x 2 orders)" in r.stdout and "DRY RUN estimate: cost_usd" in r.stdout
    assert not (run / "proposals").exists() and not (run / "usage.csv").exists()


# ---- evaluator ----

def _manifest_row(uk, cik, source, text, positions, unsure="", **vals):
    row = {"unit_key": uk, "cik": cik, "source": source, "text_key": text.lower(), "text_printed": text, "positions": str(positions),
           "category": "", "lien": "", "instrument_type": "", "issuer_kind": "", "under_category": "", "states_no_class": "false",
           "unsure_other": unsure, "bundle_chars": "100"}
    row.update(vals)
    return row


def _write_run(tmp_path, manifest, replies, raws=()):
    run = tmp_path / "evalrun"
    (run / "proposals").mkdir(parents=True)
    cols = list(manifest[0])
    with open(run / "manifest.tsv", "w", encoding="utf-8", newline="") as f:
        f.write("\t".join(cols) + "\n")
        for m in manifest:
            f.write("\t".join(m[c] for c in cols) + "\n")
    for (uk, order), reply in replies.items():
        (run / "proposals" / ("%s_%s.json" % (uk, order))).write_text(json.dumps(reply), encoding="utf-8")
    for uk, order in raws:
        (run / "proposals" / ("%s_%s.raw.txt" % (uk, order))).write_text("not json", encoding="utf-8")
    return run


def _reply(**kw):
    r = json.loads(json.dumps(GOOD))
    for k, v in kw.items():
        r[k] = v
    return r


def test_evaluator_gives_the_four_measures(tmp_path):
    manifest = [
        # a: the reader says what the vocabulary says; lien and issuer kind are empty in the vocabulary and not_stated in the reply
        _manifest_row("a", "C1", "instrument_text", "Term Loan", 50, category="loan", instrument_type="term_loan"),
        # b: both orders say preferred_equity with high confidence; the vocabulary says common_equity (confident and different)
        _manifest_row("b", "C1", "instrument_text", "Series A Shares", 80, category="common_equity", instrument_type="shares"),
        # c: orders differ on category; second reply of d is invalid; e has no file (not sent)
        _manifest_row("c", "C2", "heading", "Debt", 10, unsure="category loan (a guess)", category="loan"),
        _manifest_row("d", "C2", "heading", "Equity", 5, category="equity_unspecified"),
        _manifest_row("e", "C2", "heading", "Other", 1),
    ]
    pref = _reply(category="preferred_equity", instrument_type="shares")
    replies = {("a", "fwd"): _reply(), ("a", "rev"): _reply(),
               ("b", "fwd"): pref, ("b", "rev"): pref,
               ("c", "fwd"): _reply(category="loan"), ("c", "rev"): _reply(category="debt_security"),
               ("d", "fwd"): _reply(category="equity_unspecified", instrument_type="not_stated")}
    run = _write_run(tmp_path, manifest, replies, raws=[("d", "rev")])
    assert ev.class_main(run) == 0
    text = (run / "evaluation.txt").read_text(encoding="utf-8")
    first = "\n".join(text.splitlines()[:6]).lower()
    assert "written by an agent" in first and "not correctness" in first and "not adopted on agreement alone" in first
    assert "evaluated (at least one reply file) 4; not sent 1" in text
    manifest_, evaluated, not_sent, rows, state = ev.evaluate(run)
    assert (len(evaluated), not_sent) == (4, 1)
    rows_by = {(r["unit_key"], r["field"]): r for r in rows}
    # (b) not_stated matches the empty vocabulary value
    assert rows_by[("a", "lien")]["class"] == "agrees_with_vocabulary" and rows_by[("a", "lien")]["vocabulary"] == ""
    assert rows_by[("a", "category")]["class"] == "agrees_with_vocabulary"
    # (c) confident and different, only where both orders agree, both high
    assert rows_by[("b", "category")]["class"] == "confident_and_different"
    assert rows_by[("b", "instrument_type")]["class"] == "agrees_with_vocabulary"
    assert rows_by[("c", "category")]["class"] == "orders_differ"
    # (d) a raw reply is invalid, the unit has no two replies
    assert rows_by[("d", "category")]["class"] == "not_two_replies"
    assert state[("C2", "rev", "invalid")] == 1 and state[("C2", "fwd", "ok")] == 2
    # (a) overall category: units a b c with two replies, 2 agree
    m = ev.measures([r for r in rows if r["field"] == "category"])
    assert m == {"two": 3, "agree": 2, "vagree": 1, "confdiff": 1}
    # the full list of confident-and-different rows is in the output, and the unsure split is made
    assert "Series A Shares" in text.split("(c) confident and different, in full")[1]
    assert "vocabulary line ON the unsure list" in text
    tsv = (run / "class_reader_rows.tsv").read_text(encoding="utf-8").splitlines()
    assert tsv[0].split("\t")[:3] == ["unit_key", "cik", "source"] and len(tsv) == 1 + 4 * 4


def test_evaluator_false_positives_not_confident_and_cannot_tell_are_not_listed(tmp_path):
    manifest = [_manifest_row("a", "C1", "instrument_text", "X", 3, category="loan"),
                _manifest_row("b", "C1", "instrument_text", "Y", 2, category="loan")]
    low = _reply(category="preferred_equity", confidence={"category": "medium", "lien": "high", "instrument_type": "high", "issuer_kind": "high"})
    cannot = _reply(category="cannot_tell")
    run = _write_run(tmp_path, manifest, {("a", "fwd"): low, ("a", "rev"): low, ("b", "fwd"): cannot, ("b", "rev"): cannot})
    _, _, _, rows, _ = ev.evaluate(run)
    by = {(r["unit_key"], r["field"]): r["class"] for r in rows}
    assert by[("a", "category")] == "different_not_confident"
    assert by[("b", "category")] == "cannot_tell"
    assert "confident_and_different" not in [v for (u, f), v in by.items() if f == "category"]


def test_evaluator_runs_on_a_run_with_no_replies(tmp_path):
    run = _write_run(tmp_path, [_manifest_row("a", "C1", "heading", "X", 1)], {})
    assert ev.class_main(run) == 0
    assert "evaluated (at least one reply file) 0; not sent 1" in (run / "evaluation.txt").read_text(encoding="utf-8")
