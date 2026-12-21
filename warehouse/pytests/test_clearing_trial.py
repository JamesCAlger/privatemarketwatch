import copy
import csv
import json
import os
import subprocess
import sys
from pathlib import Path

import duckdb
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import events, package, trial  # noqa: E402
import clearing_db  # noqa: E402

WAREHOUSE = Path(__file__).resolve().parents[1]
FIXTURE = WAREHOUSE / "ci" / "fixture"
CIK = "0000000001"
FINDINGS = ("c:x", "c:a", "c:b", "c:c")  # the findings fake_build's database holds
LINE = {"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "5.0", "new": "4.5",
        "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"}, "via": None}


@pytest.fixture(autouse=True)
def _fixture_inputs(tmp_path, monkeypatch):
    """Every test copies the CI fixture's corrections and wrappers, and writes its run record under tmp_path/runs."""
    monkeypatch.setattr(trial, "SOURCE_CORRECTIONS", FIXTURE / "corrections")
    monkeypatch.setattr(trial, "SOURCE_WRAPPERS", FIXTURE / "wrappers")
    monkeypatch.setattr(trial, "RUNS_ROOT", tmp_path / "runs")
    monkeypatch.setattr(trial, "SCRATCH_ROOT", tmp_path / "scratch_default")


def _fix(**over):
    pkg = package.template("c:x")
    pkg.update(outcome="fix", fix={"lines": [copy.deepcopy(LINE)], "rule_entries": [], "code_change": None}, notes="n")
    pkg.update(over)
    return pkg


def _clearing_rows(corrections_dir):
    with open(Path(corrections_dir) / f"{CIK}.csv", encoding="utf-8", newline="") as fh:
        return [r for r in csv.DictReader(fh) if r["store"] == "warehouse" and r["author"].startswith("clearing:")]


def fake_build(cik, work, corrections_dir, wrappers_dir):
    """Writes the example database (spread 5.0; 4.5 when the corrections hold a row a clearing package wrote), timing.json and a
    run_results.json with one passing test, as scripts/one_fund_build.py would."""
    work = Path(work)
    work.mkdir(parents=True)
    value = "4.5" if _clearing_rows(corrections_dir) else "5.0"
    clearing_db.example_db(work / "scratch.duckdb", value=value)
    con = duckdb.connect(str(work / "scratch.duckdb"))
    for fid in FINDINGS:
        con.execute("insert into ledger_finding values (?, 'c', ?, date '2026-03-31', 's', 'seen')", [fid, CIK])
    con.close()
    timing = {s: {"seconds": 0.1, "exit": 0} for s in ("load", "seed", "run", "test")}
    (work / "timing.json").write_text(json.dumps(timing), encoding="utf-8")
    (work / "target_test").mkdir()
    (work / "target_test" / "run_results.json").write_text(
        json.dumps({"results": [{"unique_id": "test.w.t1", "status": "pass", "failures": 0}]}), encoding="utf-8")
    return timing


def failing_build(cik, work, corrections_dir, wrappers_dir):
    Path(work).mkdir(parents=True)
    (Path(work) / "timing.json").write_text(json.dumps({"load": {"seconds": 0.1, "exit": 0},
                                                         "seed": {"seconds": 0.1, "exit": 2}}), encoding="utf-8")
    raise events.ClearingError("build_failed", "seed failed with exit 2")


def test_prepare_inputs_copies_every_file(tmp_path):
    dest = trial.prepare_inputs(tmp_path / "inputs")
    assert dest == tmp_path / "inputs"
    for name in ("corrections", "wrappers"):
        source = sorted(p.name for p in (FIXTURE / name).iterdir())
        assert sorted(p.name for p in (dest / name).iterdir()) == source
    assert (dest / "wrappers" / "_source.json").read_bytes() == (FIXTURE / "wrappers" / "_source.json").read_bytes()
    assert (dest / "corrections" / "_copied_ids.txt").exists()


def test_a_second_baseline_is_refused(tmp_path):
    trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    with pytest.raises(ValueError, match="exists"):
        trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")


def _snapshot(*folders):
    return {p: p.read_bytes() for f in folders for p in sorted(Path(f).rglob("*")) if p.is_file()}


def test_a_trial_never_touches_the_repositorys_files(tmp_path, monkeypatch):
    sources = (WAREHOUSE / "corrections", WAREHOUSE / "wrappers", FIXTURE / "corrections", FIXTURE / "wrappers")
    before = _snapshot(*sources)
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    base_inputs = _snapshot(base["inputs"])
    assert len(base_inputs) == len(_snapshot(FIXTURE / "corrections", FIXTURE / "wrappers"))
    out = trial.run_trial("b1", CIK, "c:x", 1, _fix(), base, build=fake_build, root=tmp_path / "scratch",
                          today="2026-12-18")
    assert out["changed_files"] == ["corrections/0000000001.csv"]
    assert _snapshot(*sources) == before
    assert _snapshot(base["inputs"]) == base_inputs  # the trial copies the baseline's inputs and never writes them
    assert "warehouse.duckdb" not in str(out["db"])
    # the trial built from its own copy, with the line applied; the baseline's copy is unchanged
    assert out["inputs"] == tmp_path / "scratch" / "b1" / CIK / "trial" / "c__x" / "attempt_1" / "inputs"
    assert len(_clearing_rows(out["inputs"] / "corrections")) == 1
    assert _clearing_rows(base["inputs"] / "corrections") == []
    con = trial.facts.open_db(out["db"])
    assert con.execute("select value from int_observation_field").fetchone()[0] == "4.5"
    con.close()


def test_every_segment_of_a_fix_attempt_has_an_event_row(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix()), encoding="utf-8")
    trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                          runs_root=tmp_path / "runs", today="2026-12-18")
    rows = events.read_events(tmp_path / "runs" / "b1")
    expected = [("baseline_build", None, None, None), ("trial_build", None, "c:x", 1), ("signature", None, "c:x", 1)]
    expected += [("gate", g, "c:x", 1) for g in ("F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9")]
    assert events.missing(rows, expected) == []


def test_a_fix_attempt_writes_its_record_and_its_build_rows(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix()), encoding="utf-8")
    out = trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                                runs_root=tmp_path / "runs", today="2026-12-18")
    rows = events.read_events(tmp_path / "runs" / "b1")
    expected = [("baseline_build", None, None, None), ("trial_build", None, "c:x", 1), ("signature", None, "c:x", 1)]
    assert events.missing(rows, expected) == []
    record = tmp_path / "runs" / "b1" / "c__x" / "attempt_1"
    assert json.loads((record / "package.json").read_text(encoding="utf-8")) == _fix()
    gates_record = json.loads((record / "gates.json").read_text(encoding="utf-8"))
    assert gates_record["form_errors"] == [] and gates_record["gates"] == out["gates"]
    assert json.loads((record / "signature.json").read_text(encoding="utf-8")) == out["signature"]
    # the nine fix gates ran, in order; fake_build's ledger still holds c:x, so F4 fails and nothing reads as cleared
    assert [g["gate"] for g in out["gates"]] == ["F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9"]
    assert {g["gate"]: g["result"] for g in out["gates"]}["F4"] == "fail"
    # the signature test (Task 11) ran its eight questions; fake_build publishes nothing (no published table rows), so question 6
    # is unmeasured and answers yes: the owner is needed
    sig = out["signature"]
    assert len(sig["answers"]) == 8 and sig["needs_owner"] is True
    assert {a["question"].split()[0]: a["answer"] for a in sig["answers"]}["Q6"] is True
    (row,) = [r for r in rows if r["segment"] == "signature"]
    assert row["outcome"] == "needs_owner"


def test_a_failed_trial_build_is_an_error_row_and_no_gate_passes(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix()), encoding="utf-8")
    out = trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=failing_build, root=tmp_path / "scratch",
                                runs_root=tmp_path / "runs", today="2026-12-18")
    rows = events.read_events(tmp_path / "runs" / "b1")
    (row,) = [r for r in rows if r["segment"] == "trial_build"]
    assert (row["outcome"], row["error_class"]) == ("error", "build_failed")
    results = {g["gate"]: g["result"] for g in out["gates"]}
    assert results["F3"] == "fail"
    assert all(results[g] == "not_applicable" for g in ("F4", "F5", "F6", "F7", "F8"))
    assert "pass" not in {results[g] for g in ("F3", "F4", "F5", "F6", "F7", "F8")}
    # no trial database: every question that needs it answers yes (unmeasured), never no
    answers = {a["question"].split()[0]: a for a in out["signature"]["answers"]}
    assert out["signature"]["needs_owner"] is True
    for q in ("Q3", "Q4", "Q5", "Q6", "Q7", "Q8"):
        assert answers[q]["answer"] is True and "unmeasured" in answers[q]["evidence"], q


def test_a_failed_trial_build_is_an_error_row_and_the_attempt_is_recorded(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix()), encoding="utf-8")
    out = trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=failing_build, root=tmp_path / "scratch",
                                runs_root=tmp_path / "runs", today="2026-12-18")
    rows = events.read_events(tmp_path / "runs" / "b1")
    (row,) = [r for r in rows if r["segment"] == "trial_build"]
    assert (row["outcome"], row["error_class"]) == ("error", "build_failed")
    gates = json.loads((tmp_path / "runs" / "b1" / "c__x" / "attempt_1" / "gates.json").read_text(encoding="utf-8"))
    assert "build_failed" in gates["trial_error"]
    assert gates["gates"] == out["gates"] and len(out["gates"]) == 9
    # no gate that reads the trial's build passes (F1, F2 and F9 read the package, the inputs and the baseline: they may)
    assert "pass" not in {g["result"] for g in out["gates"] if g["gate"] in ("F3", "F4", "F5", "F6", "F7", "F8")}


def test_an_invalid_form_is_recorded_and_not_built(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix(outcome="maybe")), encoding="utf-8")
    out = trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                                runs_root=tmp_path / "runs", today="2026-12-18")
    gates = json.loads((tmp_path / "runs" / "b1" / "c__x" / "attempt_1" / "gates.json").read_text(encoding="utf-8"))
    assert any("outcome" in e for e in gates["form_errors"])
    assert out["gates"] == []
    assert not (tmp_path / "scratch" / "b1" / CIK / "trial").exists()
    assert [r["segment"] for r in events.read_events(tmp_path / "runs" / "b1")] == ["baseline_build"]


def test_a_package_that_is_not_json_is_recorded_and_not_built(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text("{not json", encoding="utf-8")
    trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                          runs_root=tmp_path / "runs", today="2026-12-18")
    record = tmp_path / "runs" / "b1" / "c__x" / "attempt_1"
    assert (record / "package.json").read_text(encoding="utf-8") == "{not json"
    assert any("not JSON" in e for e in json.loads((record / "gates.json").read_text(encoding="utf-8"))["form_errors"])
    assert not (tmp_path / "scratch" / "b1" / CIK / "trial").exists()


def test_a_code_change_is_not_applied_and_not_built(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    pkg = _fix()
    pkg["fix"]["code_change"] = "change macros/observation.sql"
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg), encoding="utf-8")
    trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                          runs_root=tmp_path / "runs", today="2026-12-18")
    (row,) = [r for r in events.read_events(tmp_path / "runs" / "b1") if r["segment"] == "trial_build"]
    assert (row["outcome"], row["error_class"]) == ("error", "exception")
    assert "code_change" in json.loads((tmp_path / "runs" / "b1" / "c__x" / "attempt_1" / "gates.json")
                                       .read_text(encoding="utf-8"))["trial_error"]
    assert not (tmp_path / "scratch" / "b1" / CIK / "trial" / "c__x" / "attempt_1" / "build").exists()


def test_a_second_trial_of_one_attempt_is_refused(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    trial.run_trial("b1", CIK, "c:x", 1, _fix(), base, build=fake_build, root=tmp_path / "scratch", today="2026-12-18")
    with pytest.raises(ValueError, match="exists"):
        trial.run_trial("b1", CIK, "c:x", 1, _fix(), base, build=fake_build, root=tmp_path / "scratch",
                        today="2026-12-18")


def test_a_close_attempt_builds_nothing_and_records_its_gates(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    pkg = package.template("c:x")
    pkg.update(outcome="close", close={"class": sorted(package.DISPOSITION_CLASSES)[0],
                                       "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"},
                                       "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True, "note": ""}]})
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg), encoding="utf-8")
    case = tmp_path / "case"
    case.mkdir()
    (case / "rows_to_read.csv").write_text("accession,context_id\nA,c-1\n", encoding="utf-8")
    out = trial.run_close_attempt("b1", CIK, "c:x", 1, path, base, runs_root=tmp_path / "runs", case_dir=case)
    record = tmp_path / "runs" / "b1" / "c__x" / "attempt_1"
    written = json.loads((record / "gates.json").read_text(encoding="utf-8"))
    assert written == {"form_errors": [], "gates": out["gates"], "all_passed": False}
    # c:x has no position rows and no kind in fake_build's database: C1 to C4 and C6 do not apply, C5 fails; nothing passes
    assert {g["gate"]: g["result"] for g in out["gates"]} == {
        "C1": "not_applicable", "C2": "not_applicable", "C3": "not_applicable", "C4": "not_applicable", "C5": "fail",
        "C6": "not_applicable"}
    assert out["all_passed"] is False
    assert not (tmp_path / "scratch" / "b1" / CIK / "trial").exists()


def _accepted(tmp_path, ids):
    out = []
    for n, fid in enumerate(ids):
        pkg = _fix(finding_id=fid)
        pkg["fix"]["lines"][0]["context_id"] = f"c-{n + 1}"
        path = tmp_path / f"pkg_{n}.json"
        path.write_text(json.dumps(pkg), encoding="utf-8")
        out.append({"finding_id": fid, "package_path": path, "attempt": 1})
    return out


def _verdicts(table):
    """A stand-in for the rebuild's gate reading: table[call number] = (F3, {finding_id: (F4, F5)})."""
    calls = []

    def read(batch_id, cik, n, items, baseline, out, runs_root):
        calls.append([i["finding_id"] for i in items])
        f3, own = table[len(calls)]
        return {"F3": f3, "own": {fid: {"F4": own.get(fid, ("pass", "pass"))[0], "F5": own.get(fid, ("pass", "pass"))[1]}
                                  for fid in (i["finding_id"] for i in items)}}
    return read, calls


def _rebuild(tmp_path, ids, **kw):
    base = kw.pop("base", None) or trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    kw.setdefault("build", fake_build)
    accepted = kw.pop("accepted", None) or _accepted(tmp_path, ids)
    return trial.run_fund_rebuild("b1", CIK, accepted, base, root=tmp_path / "scratch", today="2026-12-18", **kw)


def _rebuild_rows(tmp_path):
    return [r for r in events.read_events(tmp_path / "runs" / "b1") if r["segment"] == "fund_rebuild"]


def test_a_fund_rebuild_keeps_every_package_when_all_pass(tmp_path, monkeypatch):
    read, calls = _verdicts({1: ("pass", {})})
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = _rebuild(tmp_path, ["c:a", "c:b"])
    assert out == {"kept": ["c:a", "c:b"], "taken_out": [], "builds": 1}
    inputs = tmp_path / "scratch" / "b1" / CIK / "rebuild" / "1" / "inputs"
    assert len(_clearing_rows(inputs / "corrections")) == 2
    assert [r["name"] for r in _rebuild_rows(tmp_path)] == ["rebuild_1"]


def test_a_fund_rebuild_takes_out_a_package_whose_own_gate_fails(tmp_path, monkeypatch):
    read, calls = _verdicts({1: ("fail", {"c:a": ("pass", "fail")}), 2: ("pass", {})})
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = _rebuild(tmp_path, ["c:a", "c:b", "c:c"])
    assert out["kept"] == ["c:b", "c:c"] and out["builds"] == 2
    assert out["taken_out"] == [{"finding_id": "c:a", "why": "F5 fail in rebuild 1"}]
    assert calls == [["c:a", "c:b", "c:c"], ["c:b", "c:c"]]


def test_a_fund_rebuild_failing_only_f3_takes_out_the_last_accepted(tmp_path, monkeypatch):
    read, calls = _verdicts({1: ("fail", {}), 2: ("fail", {}), 3: ("pass", {})})
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = _rebuild(tmp_path, ["c:a", "c:b", "c:c"])
    assert out["kept"] == ["c:a"] and out["builds"] == 3
    assert [t["finding_id"] for t in out["taken_out"]] == ["c:c", "c:b"]
    assert all(t["why"].startswith("F3") for t in out["taken_out"])
    assert [r["name"] for r in _rebuild_rows(tmp_path)] == ["rebuild_1", "rebuild_2", "rebuild_3"]


def test_a_failed_rebuild_counts_as_f3_failing(tmp_path, monkeypatch):
    builds = iter([failing_build, fake_build])
    seen = []

    def read(batch_id, cik, n, items, baseline, out, runs_root):
        seen.append(out["db"])
        return {"F3": "pass", "own": {i["finding_id"]: {"F4": "pass", "F5": "pass"} for i in items}}
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    out = _rebuild(tmp_path, ["c:a", "c:b"], base=base, build=lambda *a: next(builds)(*a))
    assert out["kept"] == ["c:a"] and out["builds"] == 2
    assert out["taken_out"][0]["finding_id"] == "c:b" and "build_failed" in out["taken_out"][0]["why"]
    assert len(seen) == 1  # a failed build is not read
    assert [(r["name"], r["outcome"]) for r in _rebuild_rows(tmp_path)] == [("rebuild_1", "error"), ("rebuild_2", "built")]


def test_with_the_real_gates_a_rebuild_whose_finding_stays_keeps_nothing(tmp_path):
    # fake_build's ledger still holds c:a after its package: F4 fails, and the package is taken out
    out = _rebuild(tmp_path, ["c:a"])
    assert out["kept"] == [] and out["taken_out"] == [{"finding_id": "c:a", "why": "F4 fail in rebuild 1"}]


def test_a_rebuild_verdict_of_a_gate_that_did_not_run_is_not_a_pass(tmp_path, monkeypatch):
    # a gate with no result reads 'not run', which takes the package out
    monkeypatch.setattr(trial, "_run_gates", lambda *a, **kw: [])
    out = _rebuild(tmp_path, ["c:a"])
    assert out["kept"] == [] and out["taken_out"][0]["why"].startswith("F4 not run")


def two_row_build(cik, work, corrections_dir, wrappers_dir):
    """Positions c-1 and c-2 with spread 5.0; each clearing correction sets its row's spread to its value. The ledger holds c:x,
    c:b and c:c always (c:b's fix never clears it), and c:a only while no correction sets c-1."""
    work = Path(work)
    work.mkdir(parents=True)
    spreads = {r["context_id"]: r["value"] for r in _clearing_rows(corrections_dir)}
    findings = ["c:x", "c:b", "c:c"] + ([] if "c-1" in spreads else ["c:a"])
    clearing_db.example_db(work / "scratch.duckdb", rows=2, spreads=spreads, findings=findings)
    timing = {s: {"seconds": 0.1, "exit": 0} for s in ("load", "seed", "run", "test")}
    (work / "timing.json").write_text(json.dumps(timing), encoding="utf-8")
    (work / "target_test").mkdir()
    (work / "target_test" / "run_results.json").write_text(
        json.dumps({"results": [{"unique_id": "test.w.t1", "status": "pass", "failures": 0}]}), encoding="utf-8")
    return timing


def test_a_two_package_rebuild_with_the_real_gates(tmp_path):
    # c:a sets c-1, c:b sets c-2; both builds hold both changes. Each package's F5 passes on its own key while the other's change
    # is present; c:b's own F4 fails (its finding stays), so c:b alone is taken out and c:a is kept after a second build.
    base = trial.run_baseline("b1", CIK, build=two_row_build, root=tmp_path / "scratch")
    out = _rebuild(tmp_path, ["c:a", "c:b"], base=base, build=two_row_build)
    assert out == {"kept": ["c:a"], "taken_out": [{"finding_id": "c:b", "why": "F4 fail in rebuild 1"}], "builds": 2}
    rows = {(r["name"], r["finding_id"]): r["outcome"] for r in events.read_events(tmp_path / "runs" / "b1")
            if r["segment"] == "gate"}
    assert rows == {("rebuild_1:F3", None): "pass", ("rebuild_1:F4", "c:a"): "pass", ("rebuild_1:F5", "c:a"): "pass",
                    ("rebuild_1:F4", "c:b"): "fail", ("rebuild_1:F5", "c:b"): "pass",
                    ("rebuild_2:F3", None): "pass", ("rebuild_2:F4", "c:a"): "pass", ("rebuild_2:F5", "c:a"): "pass"}
    con = trial.facts.open_db(tmp_path / "scratch" / "b1" / CIK / "rebuild" / "1" / "build" / "scratch.duckdb")
    assert sorted(con.execute("select context_id, value from int_observation_field").fetchall()) == [("c-1", "4.5"),
                                                                                                    ("c-2", "4.5")]
    con.close()


# --- fix round 1, item 2: conflicts, apply failures, restart, the log check on every path ---------------------------------------

def test_a_package_conflicting_with_an_earlier_one_is_taken_out_before_the_build(tmp_path, monkeypatch):
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({1: ("pass", {})})[0])
    accepted = _accepted(tmp_path, ["c:a", "c:b", "c:c"])
    pkg = json.loads(Path(accepted[1]["package_path"]).read_text(encoding="utf-8"))
    pkg["fix"]["lines"][0]["context_id"] = "c-1"  # the key c:a sets
    Path(accepted[1]["package_path"]).write_text(json.dumps(pkg), encoding="utf-8")
    out = _rebuild(tmp_path, None, accepted=accepted)
    assert out == {"kept": ["c:a", "c:c"], "taken_out": [{"finding_id": "c:b", "why": "conflicts_with c:a"}], "builds": 1}
    inputs = tmp_path / "scratch" / "b1" / CIK / "rebuild" / "1" / "inputs"
    assert sorted(r["context_id"] for r in _clearing_rows(inputs / "corrections")) == ["c-1", "c-3"]


def test_a_package_that_does_not_apply_is_taken_out_and_never_escapes(tmp_path, monkeypatch):
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({1: ("pass", {})})[0])
    accepted = _accepted(tmp_path, ["c:a", "c:b"])
    pkg = json.loads(Path(accepted[0]["package_path"]).read_text(encoding="utf-8"))
    pkg["fix"]["code_change"] = "change macros/observation.sql"
    Path(accepted[0]["package_path"]).write_text(json.dumps(pkg), encoding="utf-8")
    out = _rebuild(tmp_path, None, accepted=accepted)
    assert out["kept"] == ["c:b"] and out["builds"] == 1
    (gone,) = out["taken_out"]
    assert gone["finding_id"] == "c:a" and gone["why"].startswith("apply_failed: code_change")


def test_a_rebuild_where_every_package_is_taken_out_before_building_builds_nothing(tmp_path, monkeypatch):
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({})[0])
    accepted = _accepted(tmp_path, ["c:a"])
    pkg = json.loads(Path(accepted[0]["package_path"]).read_text(encoding="utf-8"))
    pkg["fix"]["code_change"] = "x"
    Path(accepted[0]["package_path"]).write_text(json.dumps(pkg), encoding="utf-8")
    out = _rebuild(tmp_path, None, accepted=accepted)
    assert out["kept"] == [] and out["builds"] == 0
    assert [(r["name"], r["outcome"]) for r in _rebuild_rows(tmp_path)] == [("rebuild_1", "nothing_to_build")]


def test_a_crashed_rebuild_restarts_after_the_highest_folder(tmp_path, monkeypatch):
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({1: ("pass", {})})[0])
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    (tmp_path / "scratch" / "b1" / CIK / "rebuild" / "1" / "inputs").mkdir(parents=True)  # left by a crash
    (tmp_path / "scratch" / "b1" / CIK / "rebuild" / "3").mkdir()
    out = _rebuild(tmp_path, ["c:a"], base=base)
    assert out["kept"] == ["c:a"] and out["builds"] == 1
    assert [r["name"] for r in _rebuild_rows(tmp_path)] == ["rebuild_4"]
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({1: ("pass", {})})[0])
    _rebuild(tmp_path, ["c:a"], base=base)  # a repeated rebuild goes on too
    assert [r["name"] for r in _rebuild_rows(tmp_path)] == ["rebuild_4", "rebuild_5"]


def test_the_event_log_is_checked_when_the_rebuild_fails(tmp_path, monkeypatch):
    checked = []
    monkeypatch.setattr(trial, "assert_event_log_clean", lambda batch_id, runs_root=None: checked.append(batch_id))

    def boom(*a):
        raise RuntimeError("gate reading crashed")
    monkeypatch.setattr(trial, "_rebuild_verdicts", boom)
    with pytest.raises(RuntimeError, match="gate reading crashed"):
        _rebuild(tmp_path, ["c:a"])
    assert checked == ["b1"]


def test_a_broken_log_is_reported_on_the_exception_of_a_failed_rebuild(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    with open(tmp_path / "runs" / "b1" / "events.jsonl", "ab") as fh:
        fh.write(b'{"broken\n')

    def boom(*a):
        raise RuntimeError("gate reading crashed")
    monkeypatch.setattr(trial, "_rebuild_verdicts", boom)
    with pytest.raises(RuntimeError) as info:
        _rebuild(tmp_path, ["c:a"], base=base)
    assert any("event_log_broken" in n for n in getattr(info.value, "__notes__", []))


# --- fix round 1, item 3: the rebuild's gates -----------------------------------------------------------------------------------

def _fake_gates(monkeypatch, log):
    """Stand-ins for gates_fix.ALL and gates.run_gates that behave as Task 9's will: one event row per gate, named
    name_prefix + gate id, every result pass."""
    monkeypatch.setattr(trial, "_fix_gates", lambda only=None: tuple(
        g for g in ("F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9") if only is None or g in only))

    def run(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt, name_prefix=""):
        log.append({"gates": tuple(gate_functions), "ctx": ctx, "finding_id": finding_id, "attempt": attempt})
        for g in gate_functions:
            events.write_event(batch_dir, batch_id=batch_id, segment="gate", name=name_prefix + g, cik=cik,
                               finding_id=finding_id, attempt=attempt, outcome="pass", started_at="2026-12-18T00:00:00.000Z",
                               ended_at="2026-12-18T00:00:00.000Z")
        return [{"gate": g, "result": "pass", "evidence": {}} for g in gate_functions]
    monkeypatch.setattr(trial, "_run_gates", run)


def test_a_rebuild_runs_only_f3_f4_f5_and_scopes_f5_to_the_packages_own_keys(tmp_path, monkeypatch):
    log = []
    _fake_gates(monkeypatch, log)
    out = _rebuild(tmp_path, ["c:a", "c:b"])
    assert out["kept"] == ["c:a", "c:b"]
    assert [(c["gates"], c["finding_id"], c["attempt"]) for c in log] == [
        (("F3",), None, None), (("F4", "F5"), "c:a", None), (("F4", "F5"), "c:b", None)]
    for c in log:
        assert c["ctx"].f5_scope == trial.F5_DECLARED_KEYS
        assert c["ctx"].locked_before is None and c["ctx"].locked_after is None  # F2 does not run: nothing to compare


def test_a_trial_scopes_f5_to_every_change_and_measures_the_locked_files(tmp_path, monkeypatch):
    log = []
    _fake_gates(monkeypatch, log)
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix()), encoding="utf-8")
    trial.run_fix_attempt("b1", CIK, "c:x", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                          runs_root=tmp_path / "runs", today="2026-12-18")
    (call,) = log
    assert call["ctx"].f5_scope == trial.F5_ALL_CHANGES
    assert call["ctx"].locked_before and call["ctx"].locked_before == call["ctx"].locked_after  # measured, twice
    assert len(call["gates"]) == 9


def _f2_of_attempt(tmp_path, base, finding_id="c:x"):
    path = tmp_path / f"package_{finding_id.replace(':', '_')}.json"
    path.write_text(json.dumps(_fix(finding_id=finding_id)), encoding="utf-8")
    out = trial.run_fix_attempt("b1", CIK, finding_id, 1, path, base, build=fake_build, root=tmp_path / "scratch",
                                runs_root=tmp_path / "runs", today="2026-12-18")
    (f2,) = [g for g in out["gates"] if g["gate"] == "F2"]
    return f2


def test_the_baseline_records_the_locked_hashes_on_disk_and_f2_passes_when_nothing_changed(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    record = tmp_path / "scratch" / "b1" / CIK / "baseline" / trial.LOCKED_RECORD
    assert json.loads(record.read_text(encoding="ascii")) == base["locked"] and base["locked"]
    assert trial.locked_record({k: v for k, v in base.items() if k != "locked"}) == (base["locked"], None)  # read from disk
    assert _f2_of_attempt(tmp_path, base)["result"] == "pass"


def test_a_locked_file_changed_between_the_baseline_and_the_trial_fails_f2(tmp_path, monkeypatch):
    real = trial._locked_hashes
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")

    def after_an_edit():
        got = real()
        got["models/edited_after_the_baseline.sql"] = "0" * 64
        return got
    monkeypatch.setattr(trial, "_locked_hashes", after_an_edit)  # every measurement from now on sees the edit
    f2 = _f2_of_attempt(tmp_path, base)
    assert f2["result"] == "fail" and f2["evidence"]["locked_changes"] == ["added: models/edited_after_the_baseline.sql"]


def test_a_baseline_without_a_hash_record_gives_f2_not_applicable(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    (tmp_path / "scratch" / "b1" / CIK / "baseline" / trial.LOCKED_RECORD).unlink()
    base = {k: v for k, v in base.items() if k != "locked"}
    assert trial.locked_record(base) == (None, None)
    f2 = _f2_of_attempt(tmp_path, base)
    assert f2["result"] == "not_applicable" and "locked_before" in f2["evidence"]["why"]


def test_the_f5_scopes_are_the_gates_own():
    from clearing import gates_fix
    assert (trial.F5_ALL_CHANGES, trial.F5_DECLARED_KEYS) == (gates_fix.F5_ALL_CHANGES, gates_fix.F5_DECLARED_KEYS)
    assert trial.BUILD_STEPS is gates_fix.BUILD_STEPS


def test_rebuild_gate_rows_are_told_apart_from_the_trials(tmp_path, monkeypatch):
    log = []
    _fake_gates(monkeypatch, log)
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(_fix(finding_id="c:a")), encoding="utf-8")
    trial.run_fix_attempt("b1", CIK, "c:a", 1, path, base, build=fake_build, root=tmp_path / "scratch",
                          runs_root=tmp_path / "runs", today="2026-12-18")
    rows = events.read_events(tmp_path / "runs" / "b1")
    rebuild_rows = [("gate", "rebuild_1:F3", None, None), ("gate", "rebuild_1:F4", "c:a", None),
                    ("gate", "rebuild_1:F5", "c:a", None)]
    assert events.missing(rows, rebuild_rows) == rebuild_rows  # the trial's rows do not count as the rebuild's
    _rebuild(tmp_path, ["c:a"], base=base)
    rows = events.read_events(tmp_path / "runs" / "b1")
    assert events.missing(rows, rebuild_rows) == []
    trial_rows = [("gate", g, "c:a", 1) for g in ("F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9")]
    assert events.missing(rows, trial_rows) == []
    assert sum(1 for r in rows if r["segment"] == "gate" and r["name"] == "F4") == 1  # the rebuild added none of these


# --- fix round 1, items 7 and 8 -------------------------------------------------------------------------------------------------

def test_a_finding_given_twice_is_refused(tmp_path):
    accepted = _accepted(tmp_path, ["c:a", "c:b"])
    accepted.append(dict(accepted[0]))
    with pytest.raises(ValueError, match="twice"):
        _rebuild(tmp_path, None, accepted=accepted)
    assert not (tmp_path / "scratch" / "b1" / CIK / "rebuild").exists()


def test_a_rebuild_needs_the_batch_date(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    with pytest.raises(TypeError, match="today"):
        trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a"]), base, build=fake_build, root=tmp_path / "scratch")


def test_a_rebuild_of_a_finding_the_baseline_does_not_hold_is_refused(tmp_path):
    with pytest.raises(ValueError, match="not in the baseline"):
        _rebuild(tmp_path, ["c:zz"])
    assert not (tmp_path / "scratch" / "b1" / CIK / "rebuild").exists()


# --- event log check ------------------------------------------------------------------------------------------------------------

def test_a_clean_event_log_passes(tmp_path):
    trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    trial.assert_event_log_clean("b1", runs_root=tmp_path / "runs")
    trial.assert_event_log_clean("b-none", runs_root=tmp_path / "runs")  # no log yet: nothing broken


def test_a_broken_event_line_is_raised_outside_any_segment(tmp_path):
    # assert_event_log_clean is never called inside events.segment: its class is not one of events.ERROR_CLASSES, so a segment
    # would write it as 'exception'. Called on its own it raises its own class.
    assert "event_log_broken" not in events.ERROR_CLASSES
    trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    with open(tmp_path / "runs" / "b1" / "events.jsonl", "ab") as fh:
        fh.write(b'{"segment": "trial_bu')
    with pytest.raises(events.ClearingError, match="line 2") as info:
        trial.assert_event_log_clean("b1", runs_root=tmp_path / "runs")
    assert info.value.error_class == "event_log_broken"


def test_a_rebuild_checks_the_event_log_last(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    with open(tmp_path / "runs" / "b1" / "events.jsonl", "ab") as fh:
        fh.write(b'{"broken\n')
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({1: ("pass", {})})[0])
    with pytest.raises(events.ClearingError, match="event_log_broken"):
        _rebuild(tmp_path, ["c:a"], base=base)


# --- fix round 1, item 4: every check before anything is written ----------------------------------------------------------------

def _files(folder):
    return sorted(p for p in Path(folder).rglob("*") if p.is_file()) if Path(folder).exists() else []


def _attempt_files(tmp_path):
    return _files(tmp_path / "runs" / "b1" / "c__x") + _files(tmp_path / "scratch" / "b1" / CIK / "trial")


def _package(tmp_path, pkg=None):
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg or _fix()), encoding="utf-8")
    return path


def _fix_attempt(tmp_path, base, **kw):
    return trial.run_fix_attempt("b1", CIK, "c:x", 1, _package(tmp_path), base, build=fake_build, root=tmp_path / "scratch",
                                 runs_root=tmp_path / "runs", today="2026-12-18", **kw)


def test_a_used_scratch_attempt_folder_refuses_before_writing_and_a_retry_succeeds(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    used = tmp_path / "scratch" / "b1" / CIK / "trial" / "c__x" / "attempt_1"
    used.mkdir(parents=True)
    with pytest.raises(ValueError, match="exists"):
        _fix_attempt(tmp_path, base)
    assert not (tmp_path / "runs" / "b1" / "c__x").exists()
    assert [r["segment"] for r in events.read_events(tmp_path / "runs" / "b1")] == ["baseline_build"]
    used.rmdir()
    _fix_attempt(tmp_path, base)
    assert (tmp_path / "runs" / "b1" / "c__x" / "attempt_1" / "signature.json").exists()


def test_an_unreadable_baseline_refuses_before_writing_and_a_retry_succeeds(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    broken = dict(base, db=tmp_path / "not_a_database.duckdb")
    broken["db"].write_text("not a database", encoding="ascii")
    with pytest.raises(Exception):
        _fix_attempt(tmp_path, broken)
    assert _attempt_files(tmp_path) == []
    _fix_attempt(tmp_path, base)
    assert (tmp_path / "runs" / "b1" / "c__x" / "attempt_1" / "gates.json").exists()


def test_a_finding_the_baseline_does_not_hold_refuses_before_writing(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    with pytest.raises(ValueError, match="not in the baseline"):
        trial.run_fix_attempt("b1", CIK, "c:zz", 1, _package(tmp_path, _fix(finding_id="c:zz")), base, build=fake_build,
                              root=tmp_path / "scratch", runs_root=tmp_path / "runs", today="2026-12-18")
    assert _files(tmp_path / "runs" / "b1" / "c__zz") == [] and _attempt_files(tmp_path) == []


def test_a_used_record_folder_refuses_before_building(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    (tmp_path / "runs" / "b1" / "c__x" / "attempt_1").mkdir(parents=True)
    with pytest.raises(ValueError, match="exists"):
        _fix_attempt(tmp_path, base)
    assert _attempt_files(tmp_path) == []


def _close_package(tmp_path):
    pkg = package.template("c:x")
    pkg.update(outcome="close", close={"class": sorted(package.DISPOSITION_CLASSES)[0],
                                       "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"},
                                       "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True, "note": ""}]})
    return _package(tmp_path, pkg)


def test_a_close_attempt_checks_before_writing_and_a_retry_succeeds(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    case = tmp_path / "case"
    case.mkdir()
    with pytest.raises(OSError):  # no rows_to_read.csv yet
        trial.run_close_attempt("b1", CIK, "c:x", 1, _close_package(tmp_path), base, runs_root=tmp_path / "runs",
                                case_dir=case)
    broken = dict(base, db=tmp_path / "not_a_database.duckdb")
    broken["db"].write_text("not a database", encoding="ascii")
    (case / "rows_to_read.csv").write_text("accession,context_id,report_date\nA,c-1,2026-03-31\n", encoding="utf-8")
    with pytest.raises(Exception):
        trial.run_close_attempt("b1", CIK, "c:x", 1, _close_package(tmp_path), broken, runs_root=tmp_path / "runs",
                                case_dir=case)
    assert _attempt_files(tmp_path) == []
    out = trial.run_close_attempt("b1", CIK, "c:x", 1, _close_package(tmp_path), base, runs_root=tmp_path / "runs",
                                  case_dir=case)
    assert [g["gate"] for g in out["gates"]] == ["C1", "C2", "C3", "C4", "C5", "C6"] and out["all_passed"] is False


# --- Task 10: the closure gates in a close attempt ------------------------------------------------------------------------------

F_ID = clearing_db.F_ID
F_DIR = F_ID.replace(":", "__")


def _close_of_f_id(tmp_path, rows_read=None, cls="as_filed"):
    pkg = package.template(F_ID)
    pkg.update(outcome="close", close={"class": cls,
                                       "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"},
                                       "rows_read": rows_read or [{"accession": "A", "context_id": "c-1", "fits": True,
                                                                   "note": ""}]})
    return _package(tmp_path, pkg)


def _case(tmp_path, base, name="case"):
    from clearing import case_folder, settings
    return case_folder.build(base["db"], F_ID, tmp_path / name, batch_id="b1", settings=settings.load())


def test_a_good_close_attempt_passes_all_six_gates_on_the_case_folders_draw(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    case = _case(tmp_path, base)
    out = trial.run_close_attempt("b1", CIK, F_ID, 1, _close_of_f_id(tmp_path), base, runs_root=tmp_path / "runs", case_dir=case)
    assert [(g["gate"], g["result"]) for g in out["gates"]] == [(g, "pass") for g in ("C1", "C2", "C3", "C4", "C5", "C6")]
    assert out["all_passed"] is True
    written = json.loads((tmp_path / "runs" / "b1" / F_DIR / "attempt_1" / "gates.json").read_text(encoding="utf-8"))
    assert written == {"form_errors": [], "gates": out["gates"], "all_passed": True}
    rows = events.read_events(tmp_path / "runs" / "b1")
    assert events.missing(rows, [("gate", g, F_ID, 1) for g in ("C1", "C2", "C3", "C4", "C5", "C6")]) == []


def test_a_close_attempt_fails_c3_when_the_case_folders_draw_names_a_row_not_of_the_finding(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    case = _case(tmp_path, base)
    # a draw file that names a row the finding does not have (edited after the case folder was written)
    (case / "rows_to_read.csv").write_text("accession,context_id,report_date\nA,c-1,2026-03-31\nA,c-9,2026-03-31\n",
                                           encoding="utf-8")
    out = trial.run_close_attempt("b1", CIK, F_ID, 1, _close_of_f_id(tmp_path), base, runs_root=tmp_path / "runs", case_dir=case)
    c3 = {g["gate"]: g for g in out["gates"]}["C3"]
    assert c3["result"] == "fail" and c3["evidence"]["drawn_not_finding_rows"] == [["A", "c-9"]]
    assert out["all_passed"] is False


@pytest.mark.parametrize("text", ["context_id\nc-1\n", "accession,context_id\nA,\n", ""])
def test_a_draw_file_that_does_not_read_refuses_the_close_attempt_before_writing(tmp_path, text):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    case = tmp_path / "case"
    case.mkdir()
    (case / "rows_to_read.csv").write_text(text, encoding="utf-8")
    with pytest.raises(ValueError, match="rows_to_read.csv"):
        trial.run_close_attempt("b1", CIK, F_ID, 1, _close_of_f_id(tmp_path), base, runs_root=tmp_path / "runs", case_dir=case)
    assert _files(tmp_path / "runs" / "b1" / F_DIR) == []


def test_an_invalid_close_form_records_no_gate_and_is_not_passed(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    case = _case(tmp_path, base)
    out = trial.run_close_attempt("b1", CIK, F_ID, 1, _close_of_f_id(tmp_path, cls="wrong_class"), base,
                                  runs_root=tmp_path / "runs", case_dir=case)
    assert out == {"gates": [], "all_passed": False}
    written = json.loads((tmp_path / "runs" / "b1" / F_DIR / "attempt_1" / "gates.json").read_text(encoding="utf-8"))
    assert written["all_passed"] is False and written["form_errors"]


def test_an_attempt_on_a_finding_of_another_fund_is_refused_before_writing(tmp_path):
    other = "0000000002"  # fake_build's findings are all of fund 0000000001
    base = trial.run_baseline("b1", other, build=fake_build, root=tmp_path / "scratch")
    case = _case(tmp_path, base)
    with pytest.raises(ValueError, match="another fund"):
        trial.run_close_attempt("b1", other, F_ID, 1, _close_of_f_id(tmp_path), base, runs_root=tmp_path / "runs", case_dir=case)
    with pytest.raises(ValueError, match="another fund"):
        trial.run_fix_attempt("b1", other, "c:x", 1, _package(tmp_path), base, build=fake_build, root=tmp_path / "scratch",
                              runs_root=tmp_path / "runs", today="2026-12-18")
    assert _files(tmp_path / "runs" / "b1" / F_DIR) == [] and _files(tmp_path / "runs" / "b1" / "c__x") == []
    assert not (tmp_path / "scratch" / "b1" / other / "trial").exists()
    # the same finding under its own fund is not refused
    own = trial.run_baseline("b2", CIK, build=fake_build, root=tmp_path / "scratch")
    out = trial.run_close_attempt("b2", CIK, F_ID, 1, _close_of_f_id(tmp_path), own, runs_root=tmp_path / "runs",
                                  case_dir=_case(tmp_path, own, name="case2"))
    assert out["all_passed"] is True and len(out["gates"]) == 6


# --- Task 10, amendment 7(a): the baseline's two records of locked hashes -------------------------------------------------------

def _record(tmp_path):
    return tmp_path / "scratch" / "b1" / CIK / "baseline" / trial.LOCKED_RECORD


def test_f2_uses_the_records_when_both_are_equal(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    assert trial.locked_record(base) == (base["locked"], None)
    assert _f2_of_attempt(tmp_path, base)["result"] == "pass"


def test_f2_fails_when_the_in_memory_and_disk_records_differ(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    disk = json.loads(_record(tmp_path).read_text(encoding="ascii"))
    first = sorted(disk)[0]
    disk[first] = "0" * 64  # the file was edited after the baseline was built
    _record(tmp_path).write_text(json.dumps(disk), encoding="ascii")
    data, error = trial.locked_record(base)
    assert data == base["locked"] and "differ" in error and first in error  # the in-memory record is preferred
    f2 = _f2_of_attempt(tmp_path, base)
    assert f2["result"] == "fail" and "differ" in f2["evidence"]["errors"][0]


def test_f2_uses_the_disk_record_when_there_is_no_in_memory_one(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    without = {k: v for k, v in base.items() if k != "locked"}
    assert trial.locked_record(without) == (base["locked"], None)
    assert _f2_of_attempt(tmp_path, without)["result"] == "pass"


@pytest.mark.parametrize("text", ["{not json", '["a", "b"]', '{"models/a.sql": 5}'])
@pytest.mark.parametrize("in_memory", [True, False])
def test_f2_fails_an_unreadable_or_wrongly_shaped_disk_record(tmp_path, text, in_memory):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    _record(tmp_path).write_text(text, encoding="ascii")
    if not in_memory:
        base = {k: v for k, v in base.items() if k != "locked"}
    _, error = trial.locked_record(base)  # never raises
    assert error
    f2 = _f2_of_attempt(tmp_path, base)  # the attempt is not aborted: F2 has a fail row with the reason
    assert f2["result"] == "fail" and str(_record(tmp_path)) in f2["evidence"]["errors"][0]


# --- builds ---------------------------------------------------------------------------------------------------------------------

class _FakeProc:
    def __init__(self, code, on_start):
        self.code, self.pid = code, 0
        on_start()

    def wait(self, timeout=None):
        return self.code


def _fake_popen(monkeypatch, work, timing, code, seen=None):
    def popen(cmd, **kw):
        if seen is not None:
            seen["cmd"] = [str(c) for c in cmd]

        def start():
            work.mkdir()
            (work / "timing.json").write_text(json.dumps(timing), encoding="utf-8")
        return _FakeProc(code, start)
    monkeypatch.setattr(trial.subprocess, "Popen", popen)


def test_the_default_build_reports_a_failed_step(tmp_path, monkeypatch):
    work = tmp_path / "w"
    _fake_popen(monkeypatch, work, {"load": {"seconds": 1.0, "exit": 3}}, 1)
    with pytest.raises(events.ClearingError, match="load exit 3") as info:
        trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
    assert info.value.error_class == "build_failed"


def test_the_default_build_command(tmp_path, monkeypatch):
    work = tmp_path / "w"
    seen = {}
    _fake_popen(monkeypatch, work, {"load": {"seconds": 1.0, "exit": 0}}, 0, seen)
    assert trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r") == {"load": {"seconds": 1.0, "exit": 0}}
    cmd = seen["cmd"]
    assert cmd[0] == (str(trial.VENV_PYTHON) if trial.VENV_PYTHON.is_file() else sys.executable)
    assert cmd[1].endswith("one_fund_build.py")
    assert cmd[cmd.index("--corrections-dir") + 1] == str(tmp_path / "c")
    assert cmd[cmd.index("--wrappers-dir") + 1] == str(tmp_path / "r")
    assert cmd[cmd.index("--work") + 1] == str(work)


def test_a_build_whose_timing_lacks_a_step_is_build_failed(tmp_path):
    def quiet_build(cik, work, corrections_dir, wrappers_dir):
        timing = fake_build(cik, work, corrections_dir, wrappers_dir)
        timing.pop("seed")
        return timing
    with pytest.raises(events.ClearingError, match="seed") as info:
        trial.run_baseline("b1", CIK, build=quiet_build, root=tmp_path / "scratch")
    assert info.value.error_class == "build_failed"
    (row,) = events.read_events(tmp_path / "runs" / "b1")
    assert (row["outcome"], row["error_class"]) == ("error", "build_failed")


# A stand-in for scripts/one_fund_build.py that starts a grandchild and never ends; both write their pid.
_HANGING_BUILD = '''import os, subprocess, sys, time
from pathlib import Path
if "--grandchild" in sys.argv:
    Path(sys.argv[-1]).write_text(str(os.getpid()))
    time.sleep(600)
work = Path(sys.argv[sys.argv.index("--work") + 1])
pids = work.parent
subprocess.Popen([sys.executable, __file__, "--grandchild", str(pids / "grandchild.pid")])
(pids / "child.pid").write_text(str(os.getpid()))
time.sleep(600)
'''


def _alive(pid):
    return events._pid_alive(pid)


def test_a_build_that_runs_too_long_is_killed_with_its_whole_tree(tmp_path, monkeypatch):
    import time
    script = tmp_path / "hanging_build.py"
    script.write_text(_HANGING_BUILD, encoding="ascii")
    monkeypatch.setattr(trial, "VENV_PYTHON", tmp_path / "missing-python")
    monkeypatch.setattr(trial, "ONE_FUND_BUILD", script)
    monkeypatch.setattr(trial, "BUILD_TIMEOUT_S", 8)
    work = tmp_path / "w" / "build"
    t0 = time.monotonic()
    with pytest.raises(events.ClearingError, match="timeout") as info:
        trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
    assert info.value.error_class == "timeout"
    assert time.monotonic() - t0 < 60
    pids = [int((tmp_path / "w" / name).read_text()) for name in ("child.pid", "grandchild.pid")]
    deadline = time.monotonic() + 15
    while any(_alive(p) for p in pids) and time.monotonic() < deadline:
        time.sleep(0.2)
    assert [p for p in pids if _alive(p)] == []


# --- fix round 2 --------------------------------------------------------------------------------------------------------------

# A stand-in for scripts/one_fund_build.py that links <work>/filed/cik=<cik> to a folder as one_fund_build does, then hangs.
_HANGING_LINKED_BUILD = '''import os, sys, time
from pathlib import Path
work = Path(sys.argv[sys.argv.index("--work") + 1])
cik = sys.argv[sys.argv.index("--cik") + 1]
source = Path(os.environ["CLEARING_TEST_FILINGS"])
(work / "filed").mkdir(parents=True)
link = work / "filed" / ("cik=" + cik)
if os.name == "nt":
    import _winapi
    _winapi.CreateJunction(str(source), str(link))
else:
    os.symlink(source, link, target_is_directory=True)
(work.parent / "linked.txt").write_text("yes")
time.sleep(600)
'''


def _is_link(path):
    return os.path.islink(path) or Path(path).is_junction()


def test_a_killed_build_leaves_no_junction_and_the_filings_stay(tmp_path, monkeypatch):
    filings = tmp_path / "filings"
    filings.mkdir()
    (filings / "marker.txt").write_text("keep", encoding="ascii")
    script = tmp_path / "hanging_linked_build.py"
    script.write_text(_HANGING_LINKED_BUILD, encoding="ascii")
    monkeypatch.setenv("CLEARING_TEST_FILINGS", str(filings))
    monkeypatch.setattr(trial, "ONE_FUND_BUILD", script)
    monkeypatch.setattr(trial, "BUILD_TIMEOUT_S", 8)
    work = tmp_path / "w" / "build"
    try:
        with pytest.raises(events.ClearingError, match="timeout"):
            trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
        assert (tmp_path / "w" / "linked.txt").exists()  # the link was made before the kill
        link = work / "filed" / f"cik={CIK}"
        assert not os.path.lexists(link)
        assert (filings / "marker.txt").read_text(encoding="ascii") == "keep"
    finally:
        link = work / "filed" / f"cik={CIK}"
        if os.path.lexists(link) and _is_link(link):  # never leave a junction behind, even when the test fails
            os.rmdir(link) if os.name == "nt" else os.unlink(link)


def test_the_link_remover_refuses_a_real_folder(tmp_path):
    real = tmp_path / "filed" / "cik=0000000001"
    real.mkdir(parents=True)
    (real / "a.txt").write_text("x", encoding="ascii")
    with pytest.raises(ValueError, match="not a link"):
        trial._remove_link(real)
    assert (real / "a.txt").exists()
    trial._remove_links(tmp_path)  # leaves a real folder alone
    assert (real / "a.txt").exists()


def test_the_link_remover_removes_a_link_and_keeps_its_target(tmp_path):
    target = tmp_path / "filings"
    target.mkdir()
    (target / "marker.txt").write_text("keep", encoding="ascii")
    (tmp_path / "w" / "filed").mkdir(parents=True)
    link = tmp_path / "w" / "filed" / "cik=0000000001"
    if os.name == "nt":
        import _winapi
        _winapi.CreateJunction(str(target), str(link))
    else:
        os.symlink(target, link, target_is_directory=True)
    try:
        trial._remove_links(tmp_path / "w")
        assert not os.path.lexists(link)
        assert (target / "marker.txt").read_text(encoding="ascii") == "keep"
    finally:
        if os.path.lexists(link) and _is_link(link):  # never leave a junction behind, even when the test fails
            os.rmdir(link) if os.name == "nt" else os.unlink(link)


class _HungProc:
    """A process whose first wait times out; records kill()."""

    def __init__(self):
        self.pid, self.killed, self.waits = 999999, 0, 0

    def wait(self, timeout=None):
        self.waits += 1
        if self.waits == 1:
            raise subprocess.TimeoutExpired("build", timeout)
        return -9

    def kill(self):
        self.killed += 1


def test_a_missing_taskkill_falls_back_and_the_timeout_is_still_raised(tmp_path, monkeypatch):
    proc = _HungProc()
    monkeypatch.setattr(trial.subprocess, "Popen", lambda cmd, **kw: proc)

    def no_taskkill(*a, **kw):
        raise FileNotFoundError("taskkill")
    monkeypatch.setattr(trial.subprocess, "run", no_taskkill)
    if os.name != "nt":
        monkeypatch.setattr(trial.os, "killpg", lambda *a: (_ for _ in ()).throw(PermissionError("no")))
    with pytest.raises(events.ClearingError) as info:
        trial.one_fund_build(CIK, tmp_path / "w" / "build", tmp_path / "c", tmp_path / "r")
    assert info.value.error_class == "timeout"
    assert proc.killed == 1


def test_a_bad_batch_date_or_cik_is_refused_before_any_rebuild(tmp_path):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    accepted = _accepted(tmp_path, ["c:a"])
    with pytest.raises(ValueError, match="today"):
        trial.run_fund_rebuild("b1", CIK, accepted, base, build=fake_build, root=tmp_path / "scratch", today="18-12-2026")
    with pytest.raises(ValueError, match="cik"):
        trial.run_fund_rebuild("b1", "1", accepted, base, build=fake_build, root=tmp_path / "scratch", today="2026-12-18")
    assert not (tmp_path / "scratch" / "b1" / CIK / "rebuild").exists()
    assert _rebuild_rows(tmp_path) == []


def test_an_os_error_while_applying_propagates_and_takes_out_nothing(tmp_path, monkeypatch):
    checked = []
    real_check = trial.assert_event_log_clean
    monkeypatch.setattr(trial, "assert_event_log_clean",
                        lambda batch_id, runs_root=None: (checked.append(batch_id), real_check(batch_id, runs_root=runs_root)))

    def locked(*a, **kw):
        raise PermissionError("the corrections file is locked")
    monkeypatch.setattr(trial.package, "apply", locked)
    with pytest.raises(PermissionError, match="locked"):
        _rebuild(tmp_path, ["c:a", "c:b"])
    assert checked == ["b1"]
    (row,) = _rebuild_rows(tmp_path)
    assert (row["outcome"], row["error_class"]) == ("error", "exception")


def test_a_timeout_aborts_the_rebuild_and_takes_out_nothing(tmp_path, monkeypatch):
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({})[0])
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")

    def hung(cik, work, corrections_dir, wrappers_dir):
        raise events.ClearingError("timeout", "killed after 2700 s")
    with pytest.raises(events.ClearingError) as info:
        _rebuild(tmp_path, ["c:a", "c:b"], base=base, build=hung)
    assert info.value.error_class == "timeout"
    (row,) = _rebuild_rows(tmp_path)  # one build, not one per package
    assert (row["outcome"], row["error_class"]) == ("error", "timeout")


def test_a_package_that_does_not_load_is_taken_out(tmp_path, monkeypatch):
    monkeypatch.setattr(trial, "_rebuild_verdicts", _verdicts({1: ("pass", {})})[0])
    accepted = _accepted(tmp_path, ["c:a", "c:b"])
    Path(accepted[0]["package_path"]).write_text("{not json", encoding="utf-8")
    out = _rebuild(tmp_path, None, accepted=accepted)
    assert out["kept"] == ["c:b"] and out["builds"] == 1
    (gone,) = out["taken_out"]
    assert gone["finding_id"] == "c:a" and gone["why"].startswith("apply_failed: package: not JSON")


# --- Task 9: a link to the filings that could not be removed -------------------------------------------------------------------

class _Done:
    returncode = 0


def _links_stay(monkeypatch):
    def refuse(work):
        raise PermissionError("the link is held open")
    monkeypatch.setattr(trial, "_remove_links", refuse)


def test_a_timeout_whose_link_stays_says_so_in_the_error_detail_and_a_marker_file(tmp_path, monkeypatch):
    proc = _HungProc()
    monkeypatch.setattr(trial.subprocess, "Popen", lambda cmd, **kw: proc)
    monkeypatch.setattr(trial.subprocess, "run", lambda *a, **kw: _Done())
    if os.name != "nt":
        monkeypatch.setattr(trial.os, "killpg", lambda *a: None)
    _links_stay(monkeypatch)
    work = tmp_path / "w" / "build"
    with pytest.raises(events.ClearingError) as info:
        with events.segment(tmp_path / "runs" / "b1", batch_id="b1", segment="trial_build", cik=CIK) as ev:
            trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
            ev["outcome"] = "built"
    assert info.value.error_class == "timeout"
    assert "WARNING" in info.value.detail and "held open" in info.value.detail and "WARNING" in str(info.value)
    (row,) = events.read_events(tmp_path / "runs" / "b1")
    assert row["error_class"] == "timeout" and row["error_detail"].startswith("WARNING: a link under")
    marker = tmp_path / "w" / ("build" + trial.LINK_LEFT_SUFFIX)
    text = marker.read_text(encoding="ascii")
    assert "live link to the source filings" in text and "must not be deleted recursively" in text


def test_a_failed_build_whose_link_stays_still_raises_build_failed_with_the_warning(tmp_path, monkeypatch):
    work = tmp_path / "w"
    _fake_popen(monkeypatch, work, {"load": {"seconds": 1.0, "exit": 3}}, 1)
    _links_stay(monkeypatch)
    with pytest.raises(events.ClearingError) as info:
        trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
    assert info.value.error_class == "build_failed"
    assert "load exit 3" in info.value.detail and "WARNING" in info.value.detail
    assert any("held open" in n for n in info.value.__notes__)
    assert (tmp_path / ("w" + trial.LINK_LEFT_SUFFIX)).exists()


def test_a_good_build_whose_link_stays_is_not_used(tmp_path, monkeypatch):
    work = tmp_path / "w"
    _fake_popen(monkeypatch, work, {"load": {"seconds": 1.0, "exit": 0}}, 0)
    _links_stay(monkeypatch)
    with pytest.raises(OSError, match="WARNING"):
        trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
    assert (tmp_path / ("w" + trial.LINK_LEFT_SUFFIX)).exists()


def test_settings_are_read_before_anything_is_written(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")

    def broken():
        raise ValueError("settings: missing keys")
    monkeypatch.setattr(trial.settings, "load", broken)
    with pytest.raises(ValueError, match="settings"):
        _fix_attempt(tmp_path, base)
    assert _attempt_files(tmp_path) == []
