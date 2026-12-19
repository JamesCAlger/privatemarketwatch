"""The trial runner of the clearing loop (slice 7 Part 2, plan Task 8 and decision 7). Plain code; no model is called.

A fund's baseline and every trial build from COPIES of warehouse/corrections and warehouse/wrappers, never from the repository's
own folders, and never into target/warehouse.duckdb:

    target/scratch/<batch>/<cik>/baseline/{inputs,build}                          run_baseline (one per batch and fund)
    target/scratch/<batch>/<cik>/trial/<check>__<id>/attempt_<n>/{inputs,build}  run_trial: baseline inputs + one package
    target/scratch/<batch>/<cik>/rebuild/<n>/{inputs,build}                       run_fund_rebuild: every accepted package
    runs/<batch>/<check>__<id>/attempt_<n>/{package,gates,signature}.json         the run record (run_fix_attempt, run_close_attempt)
    runs/<batch>/events.jsonl                                                     one event row per segment (events.py)

A build is a callable Build(cik, work, corrections_dir, wrappers_dir) -> timing dict that raises
events.ClearingError("build_failed", ...) when the load, seed or run fails; the default, one_fund_build, runs
scripts/one_fund_build.py in a subprocess with the .venv's Python (several minutes for a large fund).

The gates (Tasks 9 and 10) and the signature test (Task 11) do not exist yet: they are reached only through the stubs at the end of
this file, which those tasks replace. A stub never pretends a check passed: a stubbed gate run gives no results, the stubbed
signature test says needs_owner None, and a fund rebuild reads a gate with no result as not passed.
"""
from __future__ import annotations

import csv
import dataclasses
import json
import os
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path
from typing import Callable

from . import WAREHOUSE, events, facts, package, runs, settings

Build = Callable[[str, Path, Path, Path], dict]

SOURCE_CORRECTIONS = WAREHOUSE / "corrections"
SOURCE_WRAPPERS = WAREHOUSE / "wrappers"
SCRATCH_ROOT = runs.SCRATCH  # root=None
RUNS_ROOT = runs.RUNS        # runs_root=None
VENV_PYTHON = WAREHOUSE / ".venv" / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
ONE_FUND_BUILD = WAREHOUSE / "scripts" / "one_fund_build.py"
BUILD_STEPS = ("load", "seed", "run")  # a failure of these is build_failed; failing tests are compared by gate F3, not here


# --- builds -------------------------------------------------------------------------------------------------------------------

def one_fund_build(cik, work, corrections_dir, wrappers_dir) -> dict:
    """Runs scripts/one_fund_build.py for cik into work (which must not exist or be empty) on the given input folders; its output
    goes to <work>.log beside work. Returns timing.json. Raises events.ClearingError("build_failed") when the script fails."""
    work = Path(work)
    work.parent.mkdir(parents=True, exist_ok=True)
    log = work.parent / (work.name + ".log")
    cmd = [VENV_PYTHON, ONE_FUND_BUILD, "--cik", str(cik), "--work", work, "--corrections-dir", corrections_dir,
           "--wrappers-dir", wrappers_dir]
    with open(log, "w", encoding="utf-8") as out:
        code = subprocess.run([str(c) for c in cmd], cwd=str(WAREHOUSE), stdout=out, stderr=subprocess.STDOUT).returncode
    timing = _timing(work)
    if code:
        failed = [f"{k} exit {v.get('exit')}" for k, v in timing.items() if isinstance(v, dict) and v.get("exit")]
        raise events.ClearingError("build_failed", "one_fund_build exit %d (%s); log %s"
                                   % (code, ", ".join(failed) or "no step recorded", log))
    return timing


def _timing(work) -> dict:
    path = Path(work) / "timing.json"
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def _build_failed(timing) -> list[str]:
    return [s for s in BUILD_STEPS if s not in timing or timing[s].get("exit")]


# --- folders ------------------------------------------------------------------------------------------------------------------

def _scratch(root, batch_id, cik, kind, finding_id=None, attempt=None) -> Path:
    """runs.scratch_dir (its name checks included) under root instead of target/scratch."""
    rel = runs.scratch_dir(batch_id, cik, kind, finding_id, attempt).relative_to(runs.SCRATCH)
    return Path(root if root is not None else SCRATCH_ROOT) / rel


def _runs_root(runs_root) -> Path:
    return Path(runs_root if runs_root is not None else RUNS_ROOT)


def _new_folder(path) -> Path:
    path = Path(path)
    if path.exists():
        raise ValueError(f"{path} exists: a baseline, attempt or rebuild is made once")
    path.mkdir(parents=True)
    return path


def prepare_inputs(dest) -> Path:
    """Copies SOURCE_CORRECTIONS and SOURCE_WRAPPERS (every file: _source.json and the frozen id lists included) to dest/corrections
    and dest/wrappers. Returns dest."""
    dest = Path(dest)
    shutil.copytree(SOURCE_CORRECTIONS, dest / "corrections")
    shutil.copytree(SOURCE_WRAPPERS, dest / "wrappers")
    return dest


def _write_json(path, data) -> None:
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(json.dumps(data, indent=1, sort_keys=True, ensure_ascii=True, default=str) + "\n", encoding="ascii")


def _today() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d")


# --- baseline and trial -------------------------------------------------------------------------------------------------------

def run_baseline(batch_id, cik, *, build: Build = one_fund_build, root=None, runs_root=None) -> dict:
    """The fund's baseline of the batch, built from fresh copies of the repository's inputs. Refused (ValueError) when it exists.
    Event row baseline_build. Returns {"work", "inputs", "db", "timing"}."""
    home = _scratch(root, batch_id, cik, "baseline")
    if home.exists():
        raise ValueError(f"{home} exists: one baseline per batch and fund")
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    with events.segment(bdir, batch_id=batch_id, segment="baseline_build", cik=cik) as ev:
        _new_folder(home)
        inputs = prepare_inputs(home / "inputs")
        work = home / "build"
        timing = build(cik, work, inputs / "corrections", inputs / "wrappers")
        ev["outcome"] = "built"
    return {"work": work, "inputs": inputs, "db": work / "scratch.duckdb", "timing": timing}


def _run_trial(batch_id, cik, finding_id, attempt, pkg, baseline, *, build, root, runs_root, today) -> dict:
    """run_trial without the raise: a failed apply or build is out["error"] (the exception, already on the event row) and
    out["db"] None. The attempt folder exists twice: ValueError, raised."""
    home = _scratch(root, batch_id, cik, "trial", finding_id, attempt)
    if home.exists():
        raise ValueError(f"{home} exists: an attempt is built once")
    out = {"work": home / "build", "inputs": home / "inputs", "db": None, "timing": {}, "changes": None, "changed_files": [],
           "error": None}
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    try:
        with events.segment(bdir, batch_id=batch_id, segment="trial_build", cik=cik, finding_id=finding_id,
                            attempt=attempt) as ev:
            _new_folder(home)
            shutil.copytree(Path(baseline["inputs"]) / "corrections", out["inputs"] / "corrections")
            shutil.copytree(Path(baseline["inputs"]) / "wrappers", out["inputs"] / "wrappers")
            con = facts.open_db(baseline["db"])
            try:
                dates = facts.report_dates(con, cik)
            finally:
                con.close()
            out["changes"] = package.to_changes(pkg, cik=cik, report_dates=dates, batch_id=batch_id, finding_id=finding_id,
                                                today=today)
            out["changed_files"] = package.apply(out["changes"], out["inputs"], cik)
            out["timing"] = build(cik, out["work"], out["inputs"] / "corrections", out["inputs"] / "wrappers")
            out["db"] = out["work"] / "scratch.duckdb"
            ev["outcome"] = "built"
    except (events.ClearingError, ValueError, OSError) as exc:
        out["error"] = exc
        out["timing"] = out["timing"] or _timing(out["work"])
    return out


def run_trial(batch_id, cik, finding_id, attempt, pkg, baseline: dict, *, build: Build = one_fund_build, root=None,
              runs_root=None, today) -> dict:
    """Copies the baseline's inputs to <attempt scratch>/inputs, applies the fix package there (package.to_changes, package.apply)
    and builds into <attempt scratch>/build. Event row trial_build. Returns {"work", "inputs", "db", "timing", "changes",
    "changed_files"}; a failed apply or build is raised after its event row is written. Never touches target/warehouse.duckdb or
    the repository's corrections/ or wrappers/."""
    out = _run_trial(batch_id, cik, finding_id, attempt, pkg, baseline, build=build, root=root, runs_root=runs_root, today=today)
    if out["error"] is not None:
        raise out["error"]
    out.pop("error")
    return out


# --- attempts -----------------------------------------------------------------------------------------------------------------

def _load_package(package_path, finding) -> tuple[dict | None, list[str]]:
    try:
        pkg = package.load(package_path)
    except (ValueError, OSError) as exc:
        return None, [str(exc)]
    return pkg, package.validate(pkg, finding)


def _finding(baseline, finding_id, cik) -> dict:
    """The finding as the baseline database states it; a finding the baseline does not hold is {"finding_id", "cik"} only (the
    gates then see no kind and no rows)."""
    con = facts.open_db(baseline["db"])
    try:
        got = facts.finding(con, finding_id)
    finally:
        con.close()
    return got or {"finding_id": finding_id, "cik": cik}


def _plain(result):
    if dataclasses.is_dataclass(result) and not isinstance(result, type):
        return dataclasses.asdict(result)
    return dict(result)


def _record_package(record: Path, package_path) -> None:
    record.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(package_path, record / "package.json")  # the bytes the agent wrote, whatever they hold


def run_fix_attempt(batch_id, cik, finding_id, attempt, package_path, baseline, *, build: Build = one_fund_build, root=None,
                    runs_root=None, today) -> dict:
    """One fix attempt: validates the package (an invalid form writes gates.json with the validator's errors, and nothing is
    built), runs the trial, then the fix gates and the signature test. Writes package.json, gates.json and signature.json under
    runs.attempt_dir. A failed apply or build does not stop the gates: it is gates.json's trial_error and the gates see no trial
    database. Returns {"gates": [...], "signature": {...}}."""
    rroot = _runs_root(runs_root)
    record = runs.attempt_dir(batch_id, finding_id, attempt, rroot)
    if record.exists():
        raise ValueError(f"{record} exists: an attempt is recorded once")
    _record_package(record, package_path)
    finding = _finding(baseline, finding_id, cik)
    pkg, form_errors = _load_package(package_path, finding)
    if form_errors:
        _write_json(record / "gates.json", {"form_errors": form_errors, "gates": []})
        return {"gates": [], "signature": None}
    locked_before = _locked_hashes()
    out = _run_trial(batch_id, cik, finding_id, attempt, pkg, baseline, build=build, root=root, runs_root=rroot, today=today)
    locked_after = _locked_hashes()
    ctx = _fix_context(finding=finding, pkg=pkg, changes=out["changes"], changed_files=out["changed_files"], cik=cik,
                       base_db=Path(baseline["db"]), trial_db=out["db"], base_work=Path(baseline["work"]),
                       trial_work=out["work"] if out["db"] is not None else None, base_inputs=Path(baseline["inputs"]),
                       trial_inputs=out["inputs"], locked_before=locked_before, locked_after=locked_after,
                       settings=settings.load())
    bdir = runs.batch_dir(batch_id, rroot)
    results = [_plain(r) for r in _run_gates(_fix_gates(), ctx, batch_dir=bdir, batch_id=batch_id, cik=cik,
                                              finding_id=finding_id, attempt=attempt)]
    gates_record = {"form_errors": [], "gates": results}
    if out["error"] is not None:
        gates_record["trial_error"] = str(out["error"])
    _write_json(record / "gates.json", gates_record)
    with events.segment(bdir, batch_id=batch_id, segment="signature", cik=cik, finding_id=finding_id, attempt=attempt) as ev:
        sig = _signature_test(ctx)
        ev["outcome"] = {True: "needs_owner", False: "no_owner_needed"}.get(sig.get("needs_owner"), "not_answered")
    _write_json(record / "signature.json", sig)
    return {"gates": results, "signature": sig}


def _drawn(case_dir) -> list[tuple[str, str]]:
    with open(Path(case_dir) / "rows_to_read.csv", encoding="utf-8", newline="") as fh:
        return [(r["accession"], r["context_id"]) for r in csv.DictReader(fh)]


def run_close_attempt(batch_id, cik, finding_id, attempt, package_path, baseline, *, runs_root=None, case_dir) -> dict:
    """One closure attempt: no build. Validates the package (an invalid form writes gates.json with the validator's errors), then
    runs the closure gates on the baseline database with C3's draw from the case folder's rows_to_read.csv. Writes package.json and
    gates.json under runs.attempt_dir. Returns {"gates": [...]}."""
    rroot = _runs_root(runs_root)
    record = runs.attempt_dir(batch_id, finding_id, attempt, rroot)
    if record.exists():
        raise ValueError(f"{record} exists: an attempt is recorded once")
    _record_package(record, package_path)
    finding = _finding(baseline, finding_id, cik)
    pkg, form_errors = _load_package(package_path, finding)
    if form_errors:
        _write_json(record / "gates.json", {"form_errors": form_errors, "gates": []})
        return {"gates": []}
    ctx = _close_context(finding=finding, pkg=pkg, base_db=Path(baseline["db"]), drawn=_drawn(case_dir),
                         settings=settings.load())
    results = [_plain(r) for r in _run_gates(_close_gates(), ctx, batch_dir=runs.batch_dir(batch_id, rroot), batch_id=batch_id,
                                              cik=cik, finding_id=finding_id, attempt=attempt)]
    _write_json(record / "gates.json", {"form_errors": [], "gates": results})
    return {"gates": results}


# --- fund rebuild -------------------------------------------------------------------------------------------------------------

def _result_of(results, gate) -> str:
    for r in results:
        r = _plain(r)
        if r.get("gate") == gate:
            return r.get("result")
    return "not run"


def _rebuild_verdicts(batch_id, cik, items, baseline, out, runs_root) -> dict:
    """{"F3": result, "own": {finding_id: {"F4": result, "F5": result}}} for one rebuild that built. Every fix gate runs per package
    against the rebuild's database; F3 is read from the first package (one build, one test run). A gate with no result is
    'not run', which is not a pass."""
    verdict = {"F3": None, "own": {}}
    bdir = runs.batch_dir(batch_id, runs_root)
    for item in items:
        ctx = _fix_context(finding=_finding(baseline, item["finding_id"], cik), pkg=item["pkg"], changes=item["changes"],
                           changed_files=out["changed_files"], cik=cik, base_db=Path(baseline["db"]), trial_db=out["db"],
                           base_work=Path(baseline["work"]), trial_work=out["work"], base_inputs=Path(baseline["inputs"]),
                           trial_inputs=out["inputs"], locked_before=None, locked_after=None, settings=settings.load())
        results = _run_gates(_fix_gates(), ctx, batch_dir=bdir, batch_id=batch_id, cik=cik, finding_id=item["finding_id"],
                             attempt=item["attempt"])
        if verdict["F3"] is None:
            verdict["F3"] = _result_of(results, "F3")
        verdict["own"][item["finding_id"]] = {g: _result_of(results, g) for g in ("F4", "F5")}
    return verdict


def _rebuild_once(batch_id, cik, n, items, baseline, *, build, root, runs_root, today) -> dict:
    home = _scratch(root, batch_id, cik, "rebuild") / str(n)
    out = {"work": home / "build", "inputs": home / "inputs", "db": None, "changed_files": [], "error": None}
    bdir = runs.batch_dir(batch_id, runs_root)
    try:
        with events.segment(bdir, batch_id=batch_id, segment="fund_rebuild", name=f"rebuild_{n}", cik=cik) as ev:
            _new_folder(home)
            shutil.copytree(Path(baseline["inputs"]) / "corrections", out["inputs"] / "corrections")
            shutil.copytree(Path(baseline["inputs"]) / "wrappers", out["inputs"] / "wrappers")
            con = facts.open_db(baseline["db"])
            try:
                dates = facts.report_dates(con, cik)
            finally:
                con.close()
            changed = []
            for item in items:
                item["changes"] = package.to_changes(item["pkg"], cik=cik, report_dates=dates, batch_id=batch_id,
                                                     finding_id=item["finding_id"], today=today)
                changed += [f for f in package.apply(item["changes"], out["inputs"], cik) if f not in changed]
            out["changed_files"] = changed
            build(cik, out["work"], out["inputs"] / "corrections", out["inputs"] / "wrappers")
            out["db"] = out["work"] / "scratch.duckdb"
            ev["outcome"] = "built"
    except events.ClearingError as exc:
        out["error"] = exc
    return out


def run_fund_rebuild(batch_id, cik, accepted: list[dict], baseline, *, build: Build = one_fund_build, root=None,
                     runs_root=None, today=None) -> dict:
    """Applies every accepted package (items {"finding_id", "package_path", "attempt"}, in acceptance order) to one copy of the
    baseline's inputs and builds once into rebuild/<n>. Then decision 22: a package whose own F4 or F5 does not pass is taken out;
    if only F3 does not pass (a failed build included), the package accepted last is taken out; the fund is rebuilt after each
    taking out, so a package is taken out at most once and there are at most len(accepted) + 1 builds. Event row fund_rebuild per
    build. The batch's event log is checked last (assert_event_log_clean). Returns {"kept": [finding ids], "taken_out":
    [{"finding_id", "why"}], "builds": n}. A package that no longer applies (ValueError) is raised: it passed its own trial."""
    rroot = _runs_root(runs_root)
    today = today or _today()
    items = []
    for a in accepted:
        pkg = package.load(a["package_path"])
        items.append({"finding_id": a["finding_id"], "attempt": a["attempt"], "pkg": pkg, "changes": None})
    taken_out, n = [], 0
    while items:
        n += 1
        out = _rebuild_once(batch_id, cik, n, items, baseline, build=build, root=root, runs_root=rroot, today=today)
        if out["error"] is not None:
            last = items.pop()
            taken_out.append({"finding_id": last["finding_id"], "why": f"F3 fail in rebuild {n}: {out['error']}; accepted last"})
            continue
        verdict = _rebuild_verdicts(batch_id, cik, items, baseline, out, rroot)
        own = []
        for item in items:
            bad = [f"{g} {r}" for g, r in sorted(verdict["own"][item["finding_id"]].items()) if r != "pass"]
            if bad:
                own.append((item, ", ".join(bad) + f" in rebuild {n}"))
        if own:
            for item, why in own:
                items.remove(item)
                taken_out.append({"finding_id": item["finding_id"], "why": why})
            continue
        if verdict["F3"] != "pass":
            last = items.pop()
            taken_out.append({"finding_id": last["finding_id"], "why": f"F3 {verdict['F3']} in rebuild {n}; accepted last"})
            continue
        break
    assert_event_log_clean(batch_id, runs_root=rroot)
    return {"kept": [i["finding_id"] for i in items], "taken_out": taken_out, "builds": n}


def assert_event_log_clean(batch_id, *, runs_root=None) -> None:
    """Raises events.ClearingError("event_log_broken") naming the line numbers of every broken line of the batch's events.jsonl
    (no dbt warning exists for them). A batch with no log yet is clean."""
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    _, bad = events.read_events_report(bdir)
    if bad:
        raise events.ClearingError("event_log_broken", "%s: broken line %s" % (
            bdir / events.FILE_NAME, ", ".join("line %d" % b for b in bad)))


# --- stubs: Tasks 9, 10 and 11 replace these ------------------------------------------------------------------------------------
# None of them may claim a pass. A stubbed gate run has no results; the stubbed signature test answers needs_owner None.

def _fix_gates() -> tuple:
    """gates_fix.ALL (Task 9)."""
    return ()


def _close_gates() -> tuple:
    """gates_close.ALL (Task 10)."""
    return ()


def _fix_context(**fields):
    """gates_fix.FixContext(**fields) (Task 9)."""
    return dict(fields)


def _close_context(**fields):
    """gates_close.CloseContext(**fields) (Task 10)."""
    return dict(fields)


def _locked_hashes():
    """gates_fix.locked_hashes(WAREHOUSE) (Task 9). None: not measured, so it can never equal a measurement."""
    return None


def _run_gates(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt) -> list:
    """gates.run_gates (Task 9): no gate exists yet, so no result."""
    return []


def _signature_test(ctx) -> dict:
    """signature.signature_test (Task 11): no answer."""
    return {"needs_owner": None}
