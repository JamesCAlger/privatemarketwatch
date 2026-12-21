"""The fix gates F1 to F9 (slice 7 Part 2, plan Task 9): for each gate a case that must pass and a case that must fail, and the
not_applicable cases. Every database, results file and input folder is written under tmp_path."""
import copy
import json
import shutil
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import events, gates, gates_fix, package, settings  # noqa: E402
import clearing_db  # noqa: E402

CIK = "0000000001"
F_ID = clearing_db.F_ID
LINE = {"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "5.0", "new": "4.5",
        "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"}, "via": None}
LOCKED = {"models/a.sql": "h1", "seeds/s.csv": "h2", "scripts/clearing/settings.json": "h3"}
TIED = [("A", CIK, "2026-03-31", 1, 50, "k", "ties")]


def _field(acc, ctx, date, field, value):
    num = None
    if value is not None:
        try:
            num = float(value)
        except ValueError:
            num = None
    return (acc, ctx, CIK, date, field, value, num, None, "normalised", None, None, None)


def base_fields(change=None):
    """The fields of the example besides the spread of c-1 and c-2: cost 100 and interest_rate 9.0 on c-1 and c-2, and the
    spread history of three earlier report dates (4.5, 4.6, 4.4). change[(context_id, field)] = value overrides one."""
    rows = {}
    for c in ("c-1", "c-2"):
        rows[(c, "cost")] = ("A", "2026-03-31", "100.0")
        rows[(c, "interest_rate")] = ("A", "2026-03-31", "9.0")
    for acc, date, v in (("H1", "2025-06-30", "4.5"), ("H2", "2025-09-30", "4.6"), ("H3", "2025-12-31", "4.4")):
        rows[(f"h-{acc}", "spread")] = (acc, date, v)
    for (c, f), v in (change or {}).items():
        acc, date, _ = rows.get((c, f), ("A", "2026-03-31", None))
        rows[(c, f)] = (acc, date, v)
    return [_field(acc, c, date, f, v) for (c, f), (acc, date, v) in sorted(rows.items())]


def _results(*tests):
    return {"results": [{"unique_id": u, "status": s, "failures": n} for u, s, n in tests]}


BASE_TESTS = (("test.w.t1", "pass", 0), ("test.w.t2", "fail", 3))
TIMING = {s: {"seconds": 0.1, "exit": 0} for s in ("load", "seed", "run", "test")}


def _work(folder, db_kw, tests, timing):
    folder.mkdir(parents=True)
    clearing_db.example_db(folder / "scratch.duckdb", **db_kw)
    (folder / "timing.json").write_text(json.dumps(timing), encoding="utf-8")
    (folder / "target_test").mkdir()
    (folder / "target_test" / "run_results.json").write_text(json.dumps(_results(*tests)), encoding="utf-8")
    return folder


def _inputs(folder):
    (folder / "corrections").mkdir(parents=True)
    (folder / "wrappers").mkdir()
    (folder / "corrections" / f"{CIK}.csv").write_text("cik,field\n", encoding="utf-8")
    (folder / "corrections" / "_copied_ids.txt").write_text("id-1\n", encoding="utf-8")
    (folder / "wrappers" / f"{CIK}.json").write_text('{"cik": "0000000001"}\n', encoding="utf-8")
    (folder / "wrappers" / "0000000002.json").write_text('{"cik": "0000000002"}\n', encoding="utf-8")
    return folder


def _pkg(lines=None):
    pkg = package.template(F_ID)
    pkg.update(outcome="fix", notes="n",
               fix={"lines": copy.deepcopy(lines if lines is not None else [LINE]), "rule_entries": [], "code_change": None})
    return pkg


def ctx(tmp_path, *, base=None, trial=None, trial_tests=BASE_TESTS, trial_timing=TIMING, built=True, lines=None,
        edit_trial_inputs=None, **over):
    """A FixContext over two small builds. base / trial: keyword arguments of clearing_db.example_db (defaults: two rows with spread
    5.0, the finding, cost, rates, spread history and one tied block; the trial with c-1's spread 4.5 and the finding gone, as the
    package's one line declares). built=False: the trial build failed (no trial database or work folder)."""
    base_kw = dict(rows=2, fields=base_fields(), blocks=TIED)
    base_kw.update(base or {})
    trial_kw = dict(rows=2, fields=base_fields(), blocks=TIED, spreads={"c-1": "4.5"}, finding=False)
    trial_kw.update(trial or {})
    base_work = _work(tmp_path / "base" / "build", base_kw, BASE_TESTS, TIMING)
    trial_work = _work(tmp_path / "trial" / "build", trial_kw, trial_tests, trial_timing) if built else None
    base_inputs = _inputs(tmp_path / "base" / "inputs")
    trial_inputs = tmp_path / "trial" / "inputs"
    shutil.copytree(base_inputs, trial_inputs)
    pkg = _pkg(lines)
    changes = {"corrections": [], "rule_entries": [], "code_change": None}
    if pkg["fix"]["lines"] and all(ln["accession"] == "A" for ln in pkg["fix"]["lines"]):
        changes = package.to_changes(pkg, cik=CIK, report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id=F_ID,
                                     today="2026-12-18")
    (trial_inputs / "corrections" / f"{CIK}.csv").write_text("cik,field\n0000000001,basis_spread\n", encoding="utf-8")
    if edit_trial_inputs:
        edit_trial_inputs(trial_inputs)
    fields = dict(finding={"finding_id": F_ID, "cik": CIK, "check": "int_rate_bound_finding", "kind": "disposable_citation"},
                  pkg=pkg, changes=changes, changed_files=[f"corrections/{CIK}.csv"], cik=CIK,
                  base_db=base_work / "scratch.duckdb", trial_db=(trial_work / "scratch.duckdb") if built else None,
                  base_work=base_work, trial_work=trial_work, base_inputs=base_inputs, trial_inputs=trial_inputs,
                  settings=settings.load(), locked_before=dict(LOCKED), locked_after=dict(LOCKED),
                  f5_scope=gates_fix.F5_ALL_CHANGES)
    fields.update(over)
    return gates_fix.FixContext(**fields)


def _r(fn, c):
    res = fn(c)
    assert res.gate == fn.gate_id
    return res


def test_the_default_context_passes_every_gate(tmp_path):
    c = ctx(tmp_path)
    assert {fn.gate_id: _r(fn, c).result for fn in gates_fix.ALL} == {g: "pass" for g in gates_fix.BY_ID}


# --- F1 -------------------------------------------------------------------------------------------------------------------------

def test_f1_passes_the_funds_own_corrections_file(tmp_path):
    assert _r(gates_fix.f1_allowed_edits, ctx(tmp_path)).result == "pass"


def test_f1_fails_another_funds_file(tmp_path):
    res = _r(gates_fix.f1_allowed_edits, ctx(tmp_path, changed_files=["corrections/0000000002.csv"]))
    assert res.result == "fail" and "corrections/0000000002.csv" in res.evidence["errors"][0]


@pytest.mark.parametrize("bad", ["other_fund_row", "store", "generator", "code_change", "no_changes", "finding_of_other_fund"])
def test_f1_fails_every_other_kind_of_edit(tmp_path, bad):
    c = ctx(tmp_path)
    changes = copy.deepcopy(c.changes)
    if bad == "other_fund_row":
        changes["corrections"][0]["cik"] = "0000000002"
    elif bad == "store":
        changes["corrections"][0]["store"] = "row_corrections"
    elif bad == "generator":
        changes["rule_entries"] = [{"action": "rate_column", "target": "spread", "evidence": "e", "valid_from": "2026-01-01"}]
    elif bad == "code_change":
        changes["code_change"] = "change macros/observation.sql"
    elif bad == "no_changes":
        changes = None
    c.changes = changes
    if bad == "finding_of_other_fund":
        c.finding = dict(c.finding, cik="0000000002")
    assert _r(gates_fix.f1_allowed_edits, c).result == "fail"


# --- F2 -------------------------------------------------------------------------------------------------------------------------

def test_f2_passes_when_nothing_locked_or_other_changed(tmp_path):
    res = _r(gates_fix.f2_locked_files, ctx(tmp_path))
    assert res.result == "pass" and res.evidence["locked_files"] == len(LOCKED)


def test_f2_fails_a_seed_file_of_the_trial_inputs_that_differs(tmp_path):
    def edit(inputs):
        (inputs / "corrections" / "_copied_ids.txt").write_text("id-1\nid-2\n", encoding="utf-8")
    res = _r(gates_fix.f2_locked_files, ctx(tmp_path, edit_trial_inputs=edit))
    assert res.result == "fail" and res.evidence["input_changes"] == ["changed: corrections/_copied_ids.txt"]


def test_f2_fails_another_funds_wrapper_added_or_removed(tmp_path):
    def edit(inputs):
        (inputs / "wrappers" / "0000000002.json").unlink()
        (inputs / "wrappers" / "0000000003.json").write_text("{}", encoding="utf-8")
    res = _r(gates_fix.f2_locked_files, ctx(tmp_path, edit_trial_inputs=edit))
    assert res.result == "fail"
    assert res.evidence["input_changes"] == ["removed: wrappers/0000000002.json", "added: wrappers/0000000003.json"]


def test_f2_fails_one_changed_locked_hash(tmp_path):
    res = _r(gates_fix.f2_locked_files, ctx(tmp_path, locked_after=dict(LOCKED, **{"models/a.sql": "h9"})))
    assert res.result == "fail" and res.evidence["locked_changes"] == ["changed: models/a.sql"]


@pytest.mark.parametrize("missing", ["locked_before", "locked_after", "both"])
def test_f2_with_a_locked_measurement_missing_is_not_applicable_never_pass(tmp_path, missing):
    over = {"locked_before": None, "locked_after": None} if missing == "both" else {missing: None}
    res = _r(gates_fix.f2_locked_files, ctx(tmp_path, **over))
    assert res.result == "not_applicable"
    for name in ("locked_before", "locked_after"):
        assert (name in res.evidence["why"]) == (missing in (name, "both"))


@pytest.mark.parametrize("before", [dict(LOCKED), None])
def test_f2_fails_an_untrusted_hash_record_whatever_locked_before_holds(tmp_path, before):
    res = _r(gates_fix.f2_locked_files, ctx(tmp_path, locked_before=before, locked_record_error="the two records differ"))
    assert res.result == "fail" and res.evidence["errors"] == ["the two records differ"]


def test_f2_fails_an_empty_measurement_or_missing_inputs(tmp_path):
    assert _r(gates_fix.f2_locked_files, ctx(tmp_path / "a", locked_before={}, locked_after={})).result == "fail"
    assert _r(gates_fix.f2_locked_files, ctx(tmp_path / "b", trial_inputs=tmp_path / "nowhere")).result == "fail"


def test_locked_hashes_cover_the_locked_files_and_skip_caches(tmp_path):
    for rel in ("models/m/a.sql", "macros/b.sql", "seeds/s.csv", "ledger/x.py", "ledger/__pycache__/x.pyc",
                "scripts/clearing/settings.json", "scripts/clearing/__pycache__/gates.pyc", "corrections/_rules.csv",
                "corrections/0000000001.csv", "dbt_project.yml", "target/run.json"):
        (tmp_path / rel).parent.mkdir(parents=True, exist_ok=True)
        (tmp_path / rel).write_text(rel, encoding="ascii")
    got = gates_fix.locked_hashes(tmp_path)
    assert sorted(got) == ["corrections/_rules.csv", "dbt_project.yml", "ledger/x.py", "macros/b.sql", "models/m/a.sql",
                           "scripts/clearing/settings.json", "seeds/s.csv"]
    (tmp_path / "models" / "m" / "a.sql").write_text("changed", encoding="ascii")
    assert gates_fix.locked_hashes(tmp_path)["models/m/a.sql"] != got["models/m/a.sql"]


# --- F3 -------------------------------------------------------------------------------------------------------------------------

def test_f3_passes_and_lists_a_test_failing_in_both_with_a_lower_count(tmp_path):
    res = _r(gates_fix.f3_build_and_tests, ctx(tmp_path, trial_tests=(("test.w.t1", "pass", 0), ("test.w.t2", "fail", 2))))
    assert res.result == "pass"
    assert res.evidence["failing_in_both_with_another_count"] == [
        {"test": "test.w.t2", "status": "fail", "baseline_failures": 3, "trial_failures": 2}]
    assert res.evidence["failing_in_both_with_a_higher_count"] == []


# final review I2: a test failing in both builds with a HIGHER count in the trial fails F3 (it was evidence only)
@pytest.mark.parametrize("status", ["fail", "warn"])
def test_f3_fails_a_test_failing_in_both_with_a_higher_count(tmp_path, status):
    base = (("test.w.t1", "pass", 0), ("test.w.t2", status, 3))
    c = ctx(tmp_path, trial_tests=(("test.w.t1", "pass", 0), ("test.w.t2", status, 43)))
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    res = _r(gates_fix.f3_build_and_tests, c)
    assert res.result == "fail" and res.evidence["regressed"] == []
    assert res.evidence["failing_in_both_with_a_higher_count"] == [
        {"test": "test.w.t2", "status": status, "baseline_failures": 3, "trial_failures": 43}]


def test_f3_passes_a_test_failing_in_both_with_the_same_count(tmp_path):
    res = _r(gates_fix.f3_build_and_tests, ctx(tmp_path))  # test.w.t2 fails 3 in both
    assert res.result == "pass" and res.evidence["failing_in_both_with_a_higher_count"] == []
    assert res.evidence["failing_in_both_with_an_unreadable_count"] == []


@pytest.mark.parametrize("base_n, trial_n", [(None, None), (3, None), (None, 3), (3, "3"), (True, True), (-1, -1)])
def test_f3_fails_a_test_failing_in_both_whose_count_cannot_be_read(tmp_path, base_n, trial_n):
    base = (("test.w.t1", "pass", 0), ("test.w.t2", "fail", base_n))
    c = ctx(tmp_path, trial_tests=(("test.w.t1", "pass", 0), ("test.w.t2", "fail", trial_n)))
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    res = _r(gates_fix.f3_build_and_tests, c)
    assert res.result == "fail"
    assert [r["test"] for r in res.evidence["failing_in_both_with_an_unreadable_count"]] == ["test.w.t2"]
    assert "cannot be read" in res.evidence["errors"][0]


def test_f3_does_not_read_the_count_of_a_test_passing_in_both(tmp_path):
    base = (("test.w.t1", "pass", None), ("test.w.t2", "fail", 3))
    c = ctx(tmp_path, trial_tests=(("test.w.t1", "pass", None), ("test.w.t2", "fail", 3)))
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    assert _r(gates_fix.f3_build_and_tests, c).result == "pass"


def test_f3_fails_a_test_that_passed_in_the_baseline(tmp_path):
    res = _r(gates_fix.f3_build_and_tests, ctx(tmp_path, trial_tests=(("test.w.t1", "fail", 1), ("test.w.t2", "fail", 3))))
    assert res.result == "fail" and [r["test"] for r in res.evidence["regressed"]] == ["test.w.t1"]


def test_f3_fails_a_passing_test_missing_from_the_trial_and_a_failed_step(tmp_path):
    assert _r(gates_fix.f3_build_and_tests, ctx(tmp_path / "a", trial_tests=(("test.w.t2", "fail", 3),))).result == "fail"
    timing = dict(TIMING, seed={"seconds": 0.1, "exit": 2})
    assert _r(gates_fix.f3_build_and_tests, ctx(tmp_path / "b", trial_timing=timing)).result == "fail"


def test_f3_fails_when_the_trial_did_not_build_or_the_baseline_has_no_results(tmp_path):
    assert _r(gates_fix.f3_build_and_tests, ctx(tmp_path / "a", built=False)).result == "fail"
    c = ctx(tmp_path / "b")
    (c.base_work / "target_test" / "run_results.json").unlink()
    assert _r(gates_fix.f3_build_and_tests, c).result == "fail"


# --- F4 -------------------------------------------------------------------------------------------------------------------------

def test_f4_passes_when_the_finding_is_gone_and_lists_new_findings(tmp_path):
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, trial={"findings": ("int_new:1",)}))
    assert res.result == "pass" and res.evidence["new_findings"] == ["int_new:1"]


def test_f4_fails_when_the_finding_is_still_in_the_trial(tmp_path):
    assert _r(gates_fix.f4_finding_gone, ctx(tmp_path, trial={"finding": True})).result == "fail"


def test_f4_fails_a_finding_the_baseline_does_not_hold(tmp_path):
    assert _r(gates_fix.f4_finding_gone, ctx(tmp_path, base={"finding": False})).result == "fail"


# --- F5 -------------------------------------------------------------------------------------------------------------------------

def test_f5_passes_the_declared_change(tmp_path):
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path))
    assert res.result == "pass" and res.evidence["declared"] == [["A", "c-1", "spread"]]


def test_f5_fails_an_undeclared_change(tmp_path):
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path, trial={"fields": base_fields({("c-1", "interest_rate"): "8.0"})}))
    assert res.result == "fail" and res.evidence["undeclared"] == [["A", "c-1", "interest_rate"]]


def test_f5_fails_a_published_value_that_is_not_the_new_value(tmp_path):
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path, trial={"spreads": {"c-1": "4.6"}}))
    assert res.result == "fail" and res.evidence["wrong_value"][0]["after"] == "4.6"


def test_f5_fails_a_declared_field_that_did_not_change(tmp_path):
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path, trial={"spreads": {}}))
    assert res.result == "fail" and res.evidence["not_changed"] == [["A", "c-1", "spread"]]


def test_f5_in_a_rebuild_judges_only_the_packages_own_keys(tmp_path):
    other = {"fields": base_fields({("c-1", "interest_rate"): "8.0"}), "spreads": {"c-1": "4.5", "c-2": "6.0"}}
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path / "a", trial=other, f5_scope=gates_fix.F5_DECLARED_KEYS))
    assert res.result == "pass" and res.evidence["other_changes_ignored"] == 2
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path / "b", trial={"spreads": {"c-2": "6.0"}},
                                                f5_scope=gates_fix.F5_DECLARED_KEYS))
    assert res.result == "fail" and res.evidence["not_changed"] == [["A", "c-1", "spread"]]
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path / "c", trial={"spreads": {"c-1": "4.6"}},
                                                f5_scope=gates_fix.F5_DECLARED_KEYS))
    assert res.result == "fail"


# --- F5 linked keys (owner ruling 2026-12-21, account item 1, option 1) -----------------------------------------------------------

def _sf(ctx_id, field, value, status, num=True):
    """An int_observation_field row of filing A with a status; num=False keeps value_num empty (a currency)."""
    n = float(value) if (num and value is not None) else None
    return ("A", ctx_id, CIK, "2026-03-31", field, value, n, None, status, None, None, None)


# (correction field of the line, its observation field, old, new, sibling observation field, sibling value, sibling is a number)
LINKS = [
    ("principal_amount", "principal_amount", "100.0", "90.0", "principal_amount_currency", "EUR", False),
    ("principal_amount_currency", "principal_amount_currency", "EUR", "GBP", "principal_amount", "100.0", True),
    ("cost", "cost", "100.0", "90.0", "cost_currency", "USD", False),
    ("cost_currency", "cost_currency", "USD", "EUR", "cost", "100.0", True),
    ("principal_amount_usd", "principal_amount_usd", "110.0", "120.0", "principal_fx_rate", "1.1", True),
    ("principal_fx_rate_to_usd", "principal_fx_rate", "1.1", "1.2", "principal_amount_usd", "110.0", True),
]


def _link_ctx(tmp_path, link, *, sibling_ctx="c-1", sibling_after=None, sibling_status="corrected", declared_status="corrected",
              extra_base=(), extra_trial=()):
    cf, obs, old, new, sib, sib_value, sib_num = link
    d_num = obs not in ("principal_amount_currency", "cost_currency")
    base = [_sf("c-1", obs, old, "normalised", num=d_num), _sf(sibling_ctx, sib, sib_value, "normalised", num=sib_num),
            *extra_base]
    trial = [_sf("c-1", obs, new or None, declared_status, num=d_num),
             _sf(sibling_ctx, sib, sib_value if sibling_after is None else sibling_after, sibling_status, num=sib_num),
             *extra_trial]
    line = dict(LINE, field=cf, old=old, new=new)
    return ctx(tmp_path, lines=[line], base={"fields": base}, trial={"fields": trial, "spreads": {}})


@pytest.mark.parametrize("link", LINKS, ids=[ln[0] for ln in LINKS])
def test_f5_passes_a_linked_siblings_status_only_move_on_the_same_row(tmp_path, link):
    res = _r(gates_fix.f5_declared_changes, _link_ctx(tmp_path, link))
    assert res.result == "pass", res.evidence
    assert res.evidence["undeclared"] == []
    assert res.evidence["linked_status_only"] == [
        {"key": ["A", "c-1", link[4]], "declared_key": ["A", "c-1", link[1]], "status_before": "normalised",
         "status_after": "corrected"}]
    assert res.evidence["linked_keys"] == {f: list(s) for f, s in sorted(gates_fix.F5_LINKED_KEYS.items())}


def test_f5_passes_a_linked_status_only_move_to_withdrawn_with_a_withdrawn_declared_key(tmp_path):
    link = ("principal_amount", "principal_amount", "100.0", "", "principal_amount_currency", "EUR", False)
    res = _r(gates_fix.f5_declared_changes, _link_ctx(tmp_path, link, sibling_status="withdrawn", declared_status="withdrawn"))
    assert res.result == "pass", res.evidence


def test_f5_fails_a_linked_sibling_on_another_row(tmp_path):
    # the currency of c-2 moves in status while the line corrects c-1's principal
    res = _r(gates_fix.f5_declared_changes, _link_ctx(tmp_path, LINKS[0], sibling_ctx="c-2"))
    assert res.result == "fail"
    assert res.evidence["undeclared"] == [["A", "c-2", "principal_amount_currency"]]
    assert res.evidence["linked_status_only"] == []


@pytest.mark.parametrize("link", LINKS, ids=[ln[0] for ln in LINKS])
def test_f5_fails_a_linked_sibling_whose_value_also_moved(tmp_path, link):
    moved = "JPY" if not link[6] else "777.0"
    res = _r(gates_fix.f5_declared_changes, _link_ctx(tmp_path, link, sibling_after=moved))
    assert res.result == "fail"
    assert res.evidence["undeclared"] == [["A", "c-1", link[4]]]


def test_f5_fails_a_linked_sibling_whose_new_status_differs_from_the_declared_keys(tmp_path):
    res = _r(gates_fix.f5_declared_changes, _link_ctx(tmp_path, LINKS[0], sibling_status="withdrawn"))
    assert res.result == "fail" and res.evidence["undeclared"] == [["A", "c-1", "principal_amount_currency"]]


def test_f5_fails_a_linked_sibling_present_on_one_side_only(tmp_path):
    cf, obs, old, new, sib, sib_value, _ = LINKS[0]
    c = ctx(tmp_path, lines=[dict(LINE, field=cf, old=old, new=new)],
            base={"fields": [_sf("c-1", obs, old, "normalised")]},
            trial={"fields": [_sf("c-1", obs, new, "corrected"), _sf("c-1", sib, sib_value, "corrected", num=False)],
                   "spreads": {}})
    res = _r(gates_fix.f5_declared_changes, c)
    assert res.result == "fail" and res.evidence["undeclared"] == [["A", "c-1", sib]]


def test_f5_fails_an_unlisted_key_with_a_status_only_move(tmp_path):
    # the shares of the principal's row move in status only, with the declared key's new status: shares is not a listed sibling
    res = _r(gates_fix.f5_declared_changes, _link_ctx(tmp_path, LINKS[0], extra_base=[_sf("c-1", "shares", "10.0", "normalised")],
                                                      extra_trial=[_sf("c-1", "shares", "10.0", "corrected")]))
    assert res.result == "fail" and res.evidence["undeclared"] == [["A", "c-1", "shares"]]
    assert [a["key"] for a in res.evidence["linked_status_only"]] == [["A", "c-1", "principal_amount_currency"]]


def test_f5_fails_a_rate_fix_whose_derived_legs_move(tmp_path):
    # not ruled: the all-in rate corrected, its cash leg derived again (a move in value) and its kind's status moving with it
    base = [_sf("c-1", "interest_rate", "9.0", "normalised"), _sf("c-1", "interest_rate_cash", "9.0", "normalised"),
            _sf("c-1", "interest_rate_kind", "all_in", "normalised", num=False)]
    trial = [_sf("c-1", "interest_rate", "11.0", "corrected"), _sf("c-1", "interest_rate_cash", "8.0", "corrected"),
             _sf("c-1", "interest_rate_kind", "all_in", "corrected", num=False)]
    line = dict(LINE, field="interest_rate", old="9.0", new="11.0")
    res = _r(gates_fix.f5_declared_changes, ctx(tmp_path, lines=[line], base={"fields": base},
                                                trial={"fields": trial, "spreads": {}}))
    assert res.result == "fail"
    assert res.evidence["undeclared"] == [["A", "c-1", "interest_rate_cash"], ["A", "c-1", "interest_rate_kind"]]
    assert res.evidence["linked_status_only"] == []


@pytest.mark.parametrize("field", ["interest_rate", "pik_rate", "interest_rate_kind", "interest_rate_cash", "spread",
                                   "maturity_date", "maturity_precision", "fair_value", "shares"])
def test_f5_lists_no_link_for_rate_maturity_or_other_fields(field):
    assert field not in gates_fix.F5_LINKED_KEYS
    assert all(field not in s for s in gates_fix.F5_LINKED_KEYS.values())


def test_f5_linked_keys_are_the_seeds_currency_and_fx_companions_both_ways():
    """F5_LINKED_KEYS is exactly the seed correction_field's companion rows whose layer field is a currency or an FX rate (the
    columns int_observation_field publishes as fields of their own, with the amount row's status), mapped to observation fields
    through package.WAREHOUSE_FIELDS, each pair both ways round."""
    import csv
    seed = Path(__file__).resolve().parents[1] / "seeds" / "correction_field.csv"
    with open(seed, encoding="utf-8", newline="") as fh:
        rows = [r for r in csv.DictReader(fh) if r["step"] == "companion" and r["layer_field"] in ("currency", "fx_rate")
                and "warehouse" in r["store_pattern"].split("|")]
    want: dict[str, set] = {}
    for r in rows:
        own, amount = package.WAREHOUSE_FIELDS[r["correction_field"]], package.WAREHOUSE_FIELDS[r["companion_of"]]
        want.setdefault(own, set()).add(amount)
        want.setdefault(amount, set()).add(own)
    assert {f: set(s) for f, s in gates_fix.F5_LINKED_KEYS.items()} == want
    assert len(rows) == 3


def test_f5_compares_numbers_as_numbers_and_an_empty_new_as_no_value(tmp_path):
    assert gates_fix._same("4.5", "4.50") and gates_fix._same("4.5", "4.5000000000001")
    assert not gates_fix._same("4.5", "4.51") and not gates_fix._same(None, "4.5")
    assert gates_fix._same(None, "") and not gates_fix._same("4.5", "")
    assert gates_fix._same("2027-01-15", "2027-01-15") and not gates_fix._same("USD", "usd")


def test_a_context_refuses_an_unknown_f5_scope(tmp_path):
    with pytest.raises(ValueError, match="f5_scope"):
        ctx(tmp_path, f5_scope="some")


# --- F6 -------------------------------------------------------------------------------------------------------------------------

def test_f6_passes_when_no_value_is_lost(tmp_path):
    assert _r(gates_fix.f6_no_value_lost, ctx(tmp_path)).result == "pass"


def test_f6_fails_an_undeclared_value_going_to_null(tmp_path):
    res = _r(gates_fix.f6_no_value_lost, ctx(tmp_path, trial={"fields": base_fields({("c-2", "cost"): None})}))
    assert res.result == "fail" and res.evidence["lost"][0]["key"] == ["A", "c-2", "cost"]


def test_f6_passes_a_declared_withdrawal_whose_quote_is_good_and_fails_one_whose_quote_is_not(tmp_path):
    line = dict(LINE, new="")
    res = _r(gates_fix.f6_no_value_lost, ctx(tmp_path / "a", lines=[line], trial={"spreads": {"c-1": None}}))
    assert res.result == "pass" and res.evidence["declared_withdrawals"] == [["A", "c-1", "spread"]]
    bad = dict(line, quote=dict(LINE["quote"], text="S+475"))
    res = _r(gates_fix.f6_no_value_lost, ctx(tmp_path / "b", lines=[bad], trial={"spreads": {"c-1": None}}))
    assert res.result == "fail"


# --- F7 -------------------------------------------------------------------------------------------------------------------------

def test_f7_passes_a_change_within_the_band(tmp_path):
    res = _r(gates_fix.f7_size, ctx(tmp_path))
    assert res.result == "pass" and res.evidence["checks"][0]["norm"] == 4.5


def test_f7_fails_an_average_ten_times_off(tmp_path):
    res = _r(gates_fix.f7_size, ctx(tmp_path, trial={"spreads": {"c-1": "895"}}))  # average (895 + 5) / 2 = 450
    assert res.result == "fail" and res.evidence["checks"][0]["trial_average"] == 450.0


def test_f7_passes_when_the_baseline_was_already_outside_the_band(tmp_path):
    res = _r(gates_fix.f7_size, ctx(tmp_path, base={"value": "500"}, trial={"value": "500", "spreads": {"c-1": "400"}}))
    assert res.result == "pass" and res.evidence["checks"][0]["ok"]


def test_f7_is_not_applicable_on_a_text_field_or_too_few_dates(tmp_path):
    text_change = {"fields": base_fields({("c-1", "interest_rate_kind"): "all_in"}), "spreads": {}}
    assert _r(gates_fix.f7_size, ctx(tmp_path / "a", trial=text_change)).result == "not_applicable"
    short = [r for r in base_fields() if r[0] not in ("H2", "H3")]
    assert _r(gates_fix.f7_size, ctx(tmp_path / "b", base={"fields": short}, trial={"fields": short})).result == "not_applicable"


def test_f7_fails_a_size_factor_that_is_not_a_number_above_one(tmp_path):
    c = ctx(tmp_path)
    c.settings = dict(c.settings, f7_size_factor="10")
    assert _r(gates_fix.f7_size, c).result == "fail"


# --- F8 -------------------------------------------------------------------------------------------------------------------------

def test_f8_passes_when_every_tied_block_still_ties(tmp_path):
    assert _r(gates_fix.f8_ties_kept, ctx(tmp_path)).result == "pass"


def test_f8_fails_a_block_that_no_longer_ties(tmp_path):
    res = _r(gates_fix.f8_ties_kept, ctx(tmp_path, trial={"blocks": [("A", CIK, "2026-03-31", 1, 50, "k", "not_tied")]}))
    assert res.result == "fail" and res.evidence["no_longer_tied"] == [["A", "1", "50", "k"]]


# --- F9 -------------------------------------------------------------------------------------------------------------------------

def test_f9_passes_a_quote_on_the_lines_own_row(tmp_path):
    assert _r(gates_fix.f9_citation, ctx(tmp_path)).result == "pass"


def test_f9_fails_a_quote_not_in_the_rows_cells(tmp_path):
    bad = dict(LINE, quote=dict(LINE["quote"], text="S+475"))
    res = _r(gates_fix.f9_citation, ctx(tmp_path, lines=[bad]))
    assert res.result == "fail" and res.evidence["lines"][0]["quote_is_real"] is False


def test_f9_fails_a_quote_on_another_row_of_the_same_filing(tmp_path):
    bad = dict(LINE, quote=dict(LINE["quote"], index="41"))  # row 41 is c-2's, and it does print S+450
    res = _r(gates_fix.f9_citation, ctx(tmp_path, lines=[bad]))
    assert res.result == "fail"
    assert res.evidence["lines"][0]["quote_is_real"] is True and res.evidence["lines"][0]["quote_is_about_rows"] is False


def test_f9_refuses_a_quote_that_names_another_funds_accession(tmp_path):
    # the line points at the other fund's row z-1 and quotes that row's own printed text: the place is real and is the line's own
    # row, but Z is not a filing of this fund
    line = dict(LINE, accession="Z", context_id="z-1", quote={"accession": "Z", "where": "row", "index": "40", "text": "S+450"})
    res = _r(gates_fix.f9_citation, ctx(tmp_path, lines=[line], base={"other_fund_page": True}))
    ev = res.evidence["lines"][0]
    assert res.result == "fail"
    assert ev["quote_is_real"] is False and ev["quote_is_about_rows"] is True
    assert "Z" not in ev["quote_is_real_evidence"]["accessions"]


def test_f9_is_not_applicable_without_lines(tmp_path):
    assert _r(gates_fix.f9_citation, ctx(tmp_path, lines=[])).result == "not_applicable"


# --- a failed trial build ---------------------------------------------------------------------------------------------------------

def test_f4_to_f8_are_not_applicable_when_the_trial_build_failed(tmp_path):
    c = ctx(tmp_path, built=False)
    for fn in (gates_fix.f4_finding_gone, gates_fix.f5_declared_changes, gates_fix.f6_no_value_lost, gates_fix.f7_size,
               gates_fix.f8_ties_kept):
        res = _r(fn, c)
        assert res.result == "not_applicable" and "trial build failed" in res.evidence["why"]
    assert _r(gates_fix.f3_build_and_tests, c).result == "fail"


def test_a_trial_database_that_is_missing_is_a_failure_not_a_pass(tmp_path):
    c = ctx(tmp_path, trial_db=tmp_path / "missing.duckdb")
    results = gates.run_gates(gates_fix.select(("F4", "F5", "F6", "F7", "F8")), c, batch_dir=tmp_path / "runs",
                              batch_id="b1", cik=CIK, finding_id=F_ID, attempt=1)
    assert {r.result for r in results} == {"fail"}


# --- fix round 1 (tightenings) ----------------------------------------------------------------------------------------------------

def test_f1_fails_changes_with_no_changed_file_recorded(tmp_path):
    res = _r(gates_fix.f1_allowed_edits, ctx(tmp_path, changed_files=[]))
    assert res.result == "fail" and "no changed file" in res.evidence["errors"][0]


def test_f1_passes_no_changed_file_when_there_are_no_changes(tmp_path):
    c = ctx(tmp_path, changed_files=[])
    c.changes = {"corrections": [], "rule_entries": [], "code_change": None}
    assert _r(gates_fix.f1_allowed_edits, c).result == "pass"


@pytest.mark.parametrize("before, after", [("warn", "fail"), ("fail", "error"), ("warn", "error"), ("pass", "warn"),
                                           ("fail", "skipped"), ("warn", "missing")])
def test_f3_fails_any_move_away_from_pass(tmp_path, before, after):
    base = tuple(BASE_TESTS) + (("test.w.t3", before, 1),)
    trial = tuple(BASE_TESTS) + (((("test.w.t3", after, 2),) if after != "missing" else ()))
    c = ctx(tmp_path, trial_tests=trial)
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    res = _r(gates_fix.f3_build_and_tests, c)
    assert res.result == "fail" and [r["test"] for r in res.evidence["regressed"]] == ["test.w.t3"]


@pytest.mark.parametrize("before, after", [("error", "fail"), ("fail", "warn"), ("warn", "pass"), ("error", "pass"),
                                           ("skipped", "pass"), ("warn", "warn")])
def test_f3_passes_a_move_towards_pass_or_no_move(tmp_path, before, after):
    base = tuple(BASE_TESTS) + (("test.w.t3", before, 1),)
    c = ctx(tmp_path, trial_tests=tuple(BASE_TESTS) + (("test.w.t3", after, 1),))
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    assert _r(gates_fix.f3_build_and_tests, c).result == "pass"


def test_f3_fails_a_node_that_is_not_a_test_going_to_error(tmp_path):
    base = tuple(BASE_TESTS) + (("model.w.m1", "success", None),)
    c = ctx(tmp_path / "a", trial_tests=tuple(BASE_TESTS) + (("model.w.m1", "error", None),))
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    assert _r(gates_fix.f3_build_and_tests, c).result == "fail"
    c = ctx(tmp_path / "b", trial_tests=tuple(BASE_TESTS) + (("model.w.m1", "success", None),))
    (c.base_work / "target_test" / "run_results.json").write_text(json.dumps(_results(*base)), encoding="utf-8")
    assert _r(gates_fix.f3_build_and_tests, c).result == "pass"


def test_f4_fails_a_new_finding_of_the_same_check_on_one_of_the_findings_rows(tmp_path):
    trial = {"findings": [("int_rate_bound_finding:bbbb", "int_rate_bound_finding")],
             "finding_rows": [("int_rate_bound_finding:bbbb", "int_rate_bound_finding", "A", "c-2")]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, trial=trial))
    assert res.result == "fail" and res.evidence["same_check_same_rows"] == ["int_rate_bound_finding:bbbb"]
    assert res.evidence["finding_id"] == F_ID
    assert res.evidence["same_check_same_rows_overlap"] == [
        {"new_finding_id": "int_rate_bound_finding:bbbb", "rows": [["A", "c-2"]], "rows_total": 1}]


def test_f4_evidence_caps_the_shared_rows_and_lists_new_findings_on_other_rows(tmp_path):
    check = "int_rate_bound_finding"
    trial = {"rows": 25, "findings": [("n:1", check), ("n:2", check)],
             "finding_rows": [("n:1", check, "A", f"c-{i}") for i in range(1, 26)] + [("n:2", check, "A", "c-99")]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, base={"rows": 25}, trial=trial))
    assert res.result == "fail" and res.evidence["same_check_same_rows"] == ["n:1"]
    (overlap,) = res.evidence["same_check_same_rows_overlap"]
    assert overlap["new_finding_id"] == "n:1" and overlap["rows_total"] == 25 and len(overlap["rows"]) == gates_fix.F4_ROWS_CAP
    assert overlap["rows"] == sorted(overlap["rows"])
    assert res.evidence["same_check_other_rows"] == ["n:2"]  # evidence only


def test_f4_still_passes_with_a_new_finding_of_the_check_on_other_rows_only(tmp_path):
    check = "int_rate_bound_finding"
    trial = {"findings": [("n:2", check)], "finding_rows": [("n:2", check, "A", "c-99")]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, trial=trial))
    assert res.result == "pass" and res.evidence["same_check_other_rows"] == ["n:2"]
    assert res.evidence["same_check_same_rows_overlap"] == []


@pytest.mark.parametrize("new", ["other_check_same_row", "same_check_other_row"])
def test_f4_passes_a_new_finding_of_another_check_or_on_other_rows(tmp_path, new):
    check, ctx_id = ("int_other_finding", "c-1") if new == "other_check_same_row" else ("int_rate_bound_finding", "c-9")
    trial = {"findings": [("x:1", check)], "finding_rows": [("x:1", check, "A", ctx_id)]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, trial=trial))
    assert res.result == "pass" and res.evidence["new_findings"] == ["x:1"] and res.evidence["same_check_same_rows"] == []


def test_f4_fails_a_new_finding_of_the_same_check_when_the_finding_has_no_rows(tmp_path, monkeypatch):
    real = clearing_db.make

    def without_finding_rows(path, **rows):
        rows["ledger_finding_row"] = [r for r in rows.get("ledger_finding_row", []) if r[0] != F_ID]
        return real(path, **rows)
    monkeypatch.setattr(clearing_db, "make", without_finding_rows)
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path / "a", trial={"findings": [("x:2", "int_rate_bound_finding")]}))
    assert res.result == "fail" and res.evidence["same_check_new"] == ["x:2"]
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path / "b", trial={"findings": [("x:2", "int_other_finding")]}))
    assert res.result == "pass" and res.evidence["same_check_new"] == []


# final review I1: the problem moved into a sibling finding of the same check that already exists in the baseline
SIB = "int_rate_bound_finding:sib1"


def test_f4_fails_when_a_baseline_finding_of_the_same_check_gains_one_of_the_findings_rows(tmp_path):
    check = "int_rate_bound_finding"
    base = {"findings": [(SIB, check)], "finding_rows": [(SIB, check, "A", "c-9")]}
    trial = {"findings": [(SIB, check)], "finding_rows": [(SIB, check, "A", "c-9"), (SIB, check, "A", "c-2")]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, base=base, trial=trial))
    assert res.result == "fail" and res.evidence["new_findings"] == [] and res.evidence["same_check_same_rows"] == []
    assert res.evidence["same_check_sibling_gained_rows"] == [
        {"sibling_finding_id": SIB, "rows": [["A", "c-2"]], "rows_total": 1}]
    assert "already in the baseline gained" in res.evidence["why"]


def test_f4_passes_a_sibling_that_already_held_the_row_in_the_baseline(tmp_path):
    check = "int_rate_bound_finding"
    held = {"findings": [(SIB, check)], "finding_rows": [(SIB, check, "A", "c-2")]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, base=held, trial=held))
    assert res.result == "pass" and res.evidence["same_check_sibling_gained_rows"] == []


def test_f4_passes_a_baseline_finding_of_another_check_gaining_one_of_the_findings_rows(tmp_path):
    base = {"findings": [("int_other_finding:o1", "int_other_finding")],
            "finding_rows": [("int_other_finding:o1", "int_other_finding", "A", "c-9")]}
    trial = {"findings": [("int_other_finding:o1", "int_other_finding")],
             "finding_rows": [("int_other_finding:o1", "int_other_finding", "A", "c-9"),
                              ("int_other_finding:o1", "int_other_finding", "A", "c-1")]}
    res = _r(gates_fix.f4_finding_gone, ctx(tmp_path, base=base, trial=trial))
    assert res.result == "pass" and res.evidence["same_check_sibling_gained_rows"] == []


def test_f6_fails_a_declared_value_whose_new_is_not_empty_going_to_null(tmp_path):
    res = _r(gates_fix.f6_no_value_lost, ctx(tmp_path, trial={"spreads": {"c-1": None}}))
    assert res.result == "fail" and res.evidence["lost"][0]["why"] == "not a declared withdrawal"


def test_f7_fails_a_field_scaled_ten_times_on_every_date(tmp_path):
    scaled = [r[:5] + ((str(float(r[5]) * 10), r[6] * 10) if r[4] == "spread" else r[5:7]) + r[7:] for r in base_fields()]
    res = _r(gates_fix.f7_size, ctx(tmp_path, trial={"value": "50.0", "spreads": {"c-1": "45.0"}, "fields": scaled}))
    assert res.result == "fail"
    (march,) = [c for c in res.evidence["checks"] if c["report_date"] == "2026-03-31"]
    assert march["norm"] == 4.5 and not march["ok"]  # the baseline's norm, not the trial's scaled one


def test_f7_fails_an_already_outside_field_made_worse(tmp_path):
    res = _r(gates_fix.f7_size, ctx(tmp_path, base={"value": "500"}, trial={"value": "500", "spreads": {"c-1": "5000"}}))
    assert res.result == "fail" and res.evidence["checks"][0]["baseline_outside"]


def test_f7_passes_an_already_outside_field_left_at_its_average(tmp_path):
    res = _r(gates_fix.f7_size, ctx(tmp_path, base={"value": "500"}, trial={"value": "500", "spreads": {"c-1": "400", "c-2": "600"}}))
    assert res.result == "pass" and res.evidence["checks"][0]["trial_average"] == 500.0


def test_f7_is_not_applicable_with_a_changed_numeric_row_without_a_report_date(tmp_path):
    # final review I3: was a pass (the spread of 2026-03-31 was checked beside it)
    fields = base_fields() + [("A", "c-9", CIK, None, "spread", "3.0", 3.0, None, "normalised", None, None, None)]
    res = _r(gates_fix.f7_size, ctx(tmp_path, trial={"fields": fields}))
    skip = {"field": "spread", "report_date": None, "why": "a changed row with no report date"}
    assert skip in res.evidence["skipped"] and res.evidence["unmeasured"] == [skip]
    assert res.result == "not_applicable" and res.evidence["checks"][0]["ok"]


def test_f7_is_not_applicable_when_a_field_with_too_few_dates_changes_beside_a_measured_one(tmp_path):
    # final review I3: cost has one report date only; the spread beside it is checked and in band. Was a pass.
    res = _r(gates_fix.f7_size, ctx(tmp_path, trial={"fields": base_fields({("c-1", "cost"): "250.0"})}))
    assert res.result == "not_applicable"
    assert res.evidence["unmeasured"] == [{"field": "cost", "report_date": "2026-03-31",
                                           "why": "fewer than 2 other report dates in the baseline"}]
    assert [c["field"] for c in res.evidence["checks"]] == ["spread"] and res.evidence["checks"][0]["ok"]


def test_f7_still_fails_a_failed_check_beside_an_unmeasured_field(tmp_path):
    res = _r(gates_fix.f7_size, ctx(tmp_path, trial={"fields": base_fields({("c-1", "cost"): "250.0"}),
                                                     "spreads": {"c-1": "895"}}))
    assert res.result == "fail" and res.evidence["unmeasured"]


def _rate_history(change=None):
    """base_fields plus an interest_rate history on three earlier dates (9.0, 9.1, 8.9), so the rate field is measurable."""
    extra = [_field(acc, f"r-{acc}", date, "interest_rate", v)
             for acc, date, v in (("H1", "2025-06-30", "9.0"), ("H2", "2025-09-30", "9.1"), ("H3", "2025-12-31", "8.9"))]
    return base_fields(change) + extra


def test_f7_passes_a_measured_change_beside_a_text_field_or_a_loss_f6_judges(tmp_path):
    text = {"fields": base_fields({("c-1", "interest_rate_kind"): "all_in"})}
    res = _r(gates_fix.f7_size, ctx(tmp_path / "a", trial=text))
    assert res.result == "pass" and res.evidence["unmeasured"] == []
    assert {"field": "interest_rate_kind", "report_date": "2026-03-31", "why": gates_fix.TEXT_FIELD} in res.evidence["skipped"]
    lost = {"fields": _rate_history({("c-1", "interest_rate"): None, ("c-2", "interest_rate"): None})}
    res = _r(gates_fix.f7_size, ctx(tmp_path / "b", base={"fields": _rate_history()}, trial=lost))
    assert res.result == "pass" and res.evidence["unmeasured"] == []
    assert {"field": "interest_rate", "report_date": "2026-03-31", "why": gates_fix.F6_LOSS} in res.evidence["skipped"]


def test_f7_is_not_applicable_when_a_date_loses_its_average_without_a_value_loss(tmp_path):
    # the rate becomes text on every row of the date: no trial average, but no value is lost, so F6 does not judge it
    texty = {"fields": _rate_history({("c-1", "interest_rate"): "n/a", ("c-2", "interest_rate"): "n/a"})}
    res = _r(gates_fix.f7_size, ctx(tmp_path, base={"fields": _rate_history()}, trial=texty))
    assert res.result == "not_applicable"
    assert [(u["field"], u["report_date"]) for u in res.evidence["unmeasured"]] == [("interest_rate", "2026-03-31")]


def test_f9_fails_a_one_character_quote(tmp_path):
    bad = dict(LINE, quote=dict(LINE["quote"], text=" 4 "))
    res = _r(gates_fix.f9_citation, ctx(tmp_path, lines=[bad]))
    assert res.result == "fail" and "fewer than 2" in res.evidence["lines"][0]["quote_is_real_evidence"]["why"]


# --- the runner ---------------------------------------------------------------------------------------------------------------------

def test_run_gates_runs_all_nine_when_f1_fails_and_writes_nine_rows(tmp_path):
    c = ctx(tmp_path, changed_files=["corrections/0000000002.csv"])
    results = gates.run_gates(gates_fix.ALL, c, batch_dir=tmp_path / "runs", batch_id="b1", cik=CIK, finding_id=F_ID, attempt=1)
    assert [r.gate for r in results] == ["F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9"]
    assert results[0].result == "fail" and all(r.result == "pass" for r in results[1:])
    rows = events.read_events(tmp_path / "runs")
    assert [(r["segment"], r["name"], r["finding_id"], r["attempt"], r["outcome"]) for r in rows] == [
        ("gate", r.gate, F_ID, 1, r.result) for r in results]


def test_a_gate_that_raises_is_a_failure_with_an_error_row_and_the_next_gate_runs(tmp_path):
    @gates.gate("X1")
    def boom(c):
        raise RuntimeError("no database")

    @gates.gate("X2")
    def wrong_type(c):
        return "pass"

    results = gates.run_gates((boom, wrong_type, gates_fix.f1_allowed_edits), ctx(tmp_path), batch_dir=tmp_path / "runs",
                              batch_id="b1", cik=CIK, finding_id=None, attempt=None, name_prefix="rebuild_2:")
    assert [(r.gate, r.result) for r in results] == [("X1", "fail"), ("X2", "fail"), ("F1", "pass")]
    assert results[0].evidence == {"error": "RuntimeError: no database"}
    rows = events.read_events(tmp_path / "runs")
    assert [(r["name"], r["outcome"], r["error_class"]) for r in rows] == [
        ("rebuild_2:X1", "error", "exception"), ("rebuild_2:X2", "error", "exception"), ("rebuild_2:F1", "pass", None)]
    assert rows[0]["error_detail"] == "RuntimeError: no database"


def test_a_gate_result_must_be_one_of_three():
    with pytest.raises(ValueError):
        gates.GateResult("F1", "passed", {})


def test_gates_are_picked_by_id_in_order():
    assert [fn.gate_id for fn in gates_fix.select(("F5", "F3", "F4"))] == ["F3", "F4", "F5"]
    assert gates_fix.select() == gates_fix.ALL and list(gates_fix.BY_ID) == [f"F{i}" for i in range(1, 10)]
    with pytest.raises(ValueError, match="F10"):
        gates_fix.select(("F10",))
