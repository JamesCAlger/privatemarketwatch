import copy
import csv
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import events, package, trial  # noqa: E402
import clearing_db  # noqa: E402

WAREHOUSE = Path(__file__).resolve().parents[1]
FIXTURE = WAREHOUSE / "ci" / "fixture"
CIK = "0000000001"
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


def test_a_trial_never_touches_the_repositorys_files(tmp_path, monkeypatch):
    before = {p: p.read_bytes() for p in (WAREHOUSE / "corrections").iterdir() if p.is_file()}
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    out = trial.run_trial("b1", CIK, "c:x", 1, _fix(), base, build=fake_build, root=tmp_path / "scratch",
                          today="2026-12-18")
    assert out["changed_files"] == ["corrections/0000000001.csv"]
    assert {p: p.read_bytes() for p in (WAREHOUSE / "corrections").iterdir() if p.is_file()} == before
    assert "warehouse.duckdb" not in str(out["db"])
    # the trial built from its own copy, with the line applied; the baseline's copy is unchanged
    assert out["inputs"] == tmp_path / "scratch" / "b1" / CIK / "trial" / "c__x" / "attempt_1" / "inputs"
    assert len(_clearing_rows(out["inputs"] / "corrections")) == 1
    assert _clearing_rows(base["inputs"] / "corrections") == []
    con = trial.facts.open_db(out["db"])
    assert con.execute("select value from int_observation_field").fetchone()[0] == "4.5"
    con.close()


@pytest.mark.xfail(strict=True, reason="gates arrive in Task 9")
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
    # the part of the segment test that holds before the gates exist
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
    assert json.loads((record / "gates.json").read_text(encoding="utf-8"))["form_errors"] == []
    assert json.loads((record / "signature.json").read_text(encoding="utf-8")) == out["signature"]
    # the stubs never claim a pass: no gate result, and the signature does not say the owner is not needed
    assert out["gates"] == [] and out["signature"]["needs_owner"] is None


@pytest.mark.xfail(strict=True, reason="gates arrive in Task 9")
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


def test_a_failed_trial_build_is_an_error_row_and_the_attempt_is_recorded(tmp_path):
    # the part of the failed-build test that holds before the gates exist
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
    assert "pass" not in {g["result"] for g in out["gates"]}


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
    assert json.loads((record / "gates.json").read_text(encoding="utf-8")) == {"form_errors": [], "gates": []}
    assert out == {"gates": []}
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
    """A stand-in for the rebuild's gate reading: table[build number] = (F3, {finding_id: (F4, F5)})."""
    calls = []

    def read(batch_id, cik, items, baseline, out, runs_root):
        calls.append([i["finding_id"] for i in items])
        f3, own = table[len(calls)]
        return {"F3": f3, "own": {fid: {"F4": own.get(fid, ("pass", "pass"))[0], "F5": own.get(fid, ("pass", "pass"))[1]}
                                  for fid in (i["finding_id"] for i in items)}}
    return read, calls


def test_a_fund_rebuild_keeps_every_package_when_all_pass(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    read, calls = _verdicts({1: ("pass", {})})
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a", "c:b"]), base, build=fake_build,
                                 root=tmp_path / "scratch", today="2026-12-18")
    assert out == {"kept": ["c:a", "c:b"], "taken_out": [], "builds": 1}
    inputs = tmp_path / "scratch" / "b1" / CIK / "rebuild" / "1" / "inputs"
    assert len(_clearing_rows(inputs / "corrections")) == 2
    rows = [r for r in events.read_events(tmp_path / "runs" / "b1") if r["segment"] == "fund_rebuild"]
    assert [r["name"] for r in rows] == ["rebuild_1"]


def test_a_fund_rebuild_takes_out_a_package_whose_own_gate_fails(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    read, calls = _verdicts({1: ("fail", {"c:a": ("pass", "fail")}), 2: ("pass", {})})
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a", "c:b", "c:c"]), base, build=fake_build,
                                 root=tmp_path / "scratch", today="2026-12-18")
    assert out["kept"] == ["c:b", "c:c"] and out["builds"] == 2
    assert out["taken_out"] == [{"finding_id": "c:a", "why": "F5 fail in rebuild 1"}]
    assert calls == [["c:a", "c:b", "c:c"], ["c:b", "c:c"]]


def test_a_fund_rebuild_failing_only_f3_takes_out_the_last_accepted(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    read, calls = _verdicts({1: ("fail", {}), 2: ("fail", {}), 3: ("pass", {})})
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a", "c:b", "c:c"]), base, build=fake_build,
                                 root=tmp_path / "scratch", today="2026-12-18")
    assert out["kept"] == ["c:a"] and out["builds"] == 3
    assert [t["finding_id"] for t in out["taken_out"]] == ["c:c", "c:b"]
    assert all(t["why"].startswith("F3") for t in out["taken_out"])
    rows = [r for r in events.read_events(tmp_path / "runs" / "b1") if r["segment"] == "fund_rebuild"]
    assert [r["name"] for r in rows] == ["rebuild_1", "rebuild_2", "rebuild_3"]


def test_a_failed_rebuild_counts_as_f3_failing(tmp_path, monkeypatch):
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    builds = iter([failing_build, fake_build])
    seen = []

    def read(batch_id, cik, items, baseline, out, runs_root):
        seen.append(out["db"])
        return {"F3": "pass", "own": {i["finding_id"]: {"F4": "pass", "F5": "pass"} for i in items}}
    monkeypatch.setattr(trial, "_rebuild_verdicts", read)
    out = trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a", "c:b"]), base,
                                 build=lambda *a: next(builds)(*a), root=tmp_path / "scratch", today="2026-12-18")
    assert out["kept"] == ["c:a"] and out["builds"] == 2
    assert out["taken_out"][0]["finding_id"] == "c:b" and "build_failed" in out["taken_out"][0]["why"]
    assert len(seen) == 1  # a failed build is not read
    rows = [r for r in events.read_events(tmp_path / "runs" / "b1") if r["segment"] == "fund_rebuild"]
    assert [(r["name"], r["outcome"]) for r in rows] == [("rebuild_1", "error"), ("rebuild_2", "built")]


def test_with_the_gate_stubs_a_rebuild_keeps_nothing(tmp_path):
    # no gate has run: no package may count as passing
    base = trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    out = trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a"]), base, build=fake_build,
                                 root=tmp_path / "scratch", today="2026-12-18")
    assert out["kept"] == [] and out["taken_out"][0]["why"].startswith("F4 not run")


def test_a_clean_event_log_passes(tmp_path):
    trial.run_baseline("b1", CIK, build=fake_build, root=tmp_path / "scratch")
    trial.assert_event_log_clean("b1", runs_root=tmp_path / "runs")
    trial.assert_event_log_clean("b-none", runs_root=tmp_path / "runs")  # no log yet: nothing broken


def test_a_broken_event_line_is_raised(tmp_path):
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
        trial.run_fund_rebuild("b1", CIK, _accepted(tmp_path, ["c:a"]), base, build=fake_build,
                               root=tmp_path / "scratch", today="2026-12-18")


def test_the_default_build_reports_a_failed_step(tmp_path, monkeypatch):
    work = tmp_path / "w"

    class Done:
        returncode = 1

    def run(cmd, **kw):
        work.mkdir()
        (work / "timing.json").write_text(json.dumps({"load": {"seconds": 1.0, "exit": 3}}), encoding="utf-8")
        return Done()
    monkeypatch.setattr(trial.subprocess, "run", run)
    with pytest.raises(events.ClearingError, match="load exit 3") as info:
        trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r")
    assert info.value.error_class == "build_failed"


def test_the_default_build_command(tmp_path, monkeypatch):
    work = tmp_path / "w"
    seen = {}

    class Done:
        returncode = 0

    def run(cmd, **kw):
        seen["cmd"] = [str(c) for c in cmd]
        work.mkdir()
        (work / "timing.json").write_text(json.dumps({"load": {"seconds": 1.0, "exit": 0}}), encoding="utf-8")
        return Done()
    monkeypatch.setattr(trial.subprocess, "run", run)
    assert trial.one_fund_build(CIK, work, tmp_path / "c", tmp_path / "r") == {"load": {"seconds": 1.0, "exit": 0}}
    cmd = seen["cmd"]
    assert cmd[0] == str(trial.VENV_PYTHON) and cmd[1].endswith("one_fund_build.py")
    assert cmd[cmd.index("--corrections-dir") + 1] == str(tmp_path / "c")
    assert cmd[cmd.index("--wrappers-dir") + 1] == str(tmp_path / "r")
    assert cmd[cmd.index("--work") + 1] == str(work)
