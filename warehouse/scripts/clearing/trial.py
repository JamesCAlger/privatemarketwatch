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
scripts/one_fund_build.py in a subprocess with the .venv's Python (several minutes for a large fund), killed with its whole process
tree after BUILD_TIMEOUT_S (events.ClearingError("timeout")). A timing dict whose load, seed or run is missing or did not exit 0 is
build_failed too, whichever Build returned it.

The gates (Tasks 9 and 10) and the signature test (Task 11) do not exist yet: they are reached only through the stubs at the end of
this file, which those tasks replace. A stub never pretends a check passed: a stubbed gate run gives no results, the stubbed
signature test says needs_owner None, and a fund rebuild reads a gate with no result as not passed.

Gate contexts (the fields Task 9's FixContext reads), beyond the plan's list:
    f5_scope   F5_ALL_CHANGES in a trial: every changed field of the fund must be declared by the package's lines.
               F5_DECLARED_KEYS in a fund rebuild: the database holds every accepted package's changes, so F5 judges only the
               (accession, context_id, field) keys this package's own lines declare.
    locked_before / locked_after are given only for a trial. The fund rebuild does not run F2 and does not set them.
"""
from __future__ import annotations

import csv
import dataclasses
import json
import os
import re
import shutil
import signal
import subprocess
import sys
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
BUILD_TIMEOUT_S = 2700  # 45 minutes: a one-fund build takes about 10 (Apollo, 2026-12-19)
BUILD_STEPS = ("load", "seed", "run")  # a failure of these is build_failed; failing tests are compared by gate F3, not here
F5_ALL_CHANGES = "all_changes"
F5_DECLARED_KEYS = "declared_keys"
REBUILD_GATES = ("F3", "F4", "F5")  # plan decision 22: the only gates a fund rebuild runs
_OWN_GATES = ("F4", "F5")


# --- builds -------------------------------------------------------------------------------------------------------------------

def _kill_tree(proc) -> None:
    """Kills proc and every process it started (dbt.exe is a grandchild of one_fund_build.py)."""
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    try:
        proc.wait(timeout=30)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()


def one_fund_build(cik, work, corrections_dir, wrappers_dir) -> dict:
    """Runs scripts/one_fund_build.py for cik into work (which must not exist or be empty) on the given input folders; its output
    goes to <work>.log beside work. Returns timing.json. Raises events.ClearingError("build_failed") when the script fails and
    events.ClearingError("timeout") after BUILD_TIMEOUT_S, when the script and every process it started have been killed."""
    work = Path(work)
    work.parent.mkdir(parents=True, exist_ok=True)
    log = work.parent / (work.name + ".log")
    cmd = [VENV_PYTHON, ONE_FUND_BUILD, "--cik", str(cik), "--work", work, "--corrections-dir", corrections_dir,
           "--wrappers-dir", wrappers_dir]
    group = {} if os.name == "nt" else {"start_new_session": True}
    with open(log, "w", encoding="utf-8") as out:
        proc = subprocess.Popen([str(c) for c in cmd], cwd=str(WAREHOUSE), stdout=out, stderr=subprocess.STDOUT, **group)
        try:
            code = proc.wait(timeout=BUILD_TIMEOUT_S)
        except subprocess.TimeoutExpired:
            _kill_tree(proc)
            raise events.ClearingError("timeout", "one_fund_build ran longer than %s s and was killed with its process tree; "
                                       "log %s" % (BUILD_TIMEOUT_S, log)) from None
        except BaseException:
            _kill_tree(proc)
            raise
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
    """The steps of BUILD_STEPS that are missing from timing or did not exit 0."""
    return [s for s in BUILD_STEPS if not isinstance(timing.get(s), dict) or timing[s].get("exit") != 0]


def _call_build(build: Build, cik, work, inputs) -> dict:
    """build(cik, work, inputs/corrections, inputs/wrappers), with its timing checked: a load, seed or run that is missing or did not
    exit 0 is events.ClearingError("build_failed") even when build returned."""
    timing = build(cik, work, Path(inputs) / "corrections", Path(inputs) / "wrappers")
    if not isinstance(timing, dict):
        raise events.ClearingError("build_failed", "the build returned no timing")
    failed = _build_failed(timing)
    if failed:
        raise events.ClearingError("build_failed", "step(s) %s missing or not exit 0 in timing" % ", ".join(failed))
    return timing


# --- folders ------------------------------------------------------------------------------------------------------------------

def _scratch(root, batch_id, cik, kind, finding_id=None, attempt=None) -> Path:
    """runs.scratch_dir (its name checks included) under root instead of target/scratch."""
    rel = runs.scratch_dir(batch_id, cik, kind, finding_id, attempt).relative_to(runs.SCRATCH)
    return Path(root if root is not None else SCRATCH_ROOT) / rel


def _runs_root(runs_root) -> Path:
    return Path(runs_root if runs_root is not None else RUNS_ROOT)


def _free(path, what) -> Path:
    path = Path(path)
    if path.exists():
        raise ValueError(f"{path} exists: {what} is made once")
    return path


def prepare_inputs(dest) -> Path:
    """Copies SOURCE_CORRECTIONS and SOURCE_WRAPPERS (every file: _source.json and the frozen id lists included) to dest/corrections
    and dest/wrappers. Returns dest."""
    dest = Path(dest)
    shutil.copytree(SOURCE_CORRECTIONS, dest / "corrections")
    shutil.copytree(SOURCE_WRAPPERS, dest / "wrappers")
    return dest


def _copy_inputs(baseline, dest) -> None:
    shutil.copytree(Path(baseline["inputs"]) / "corrections", Path(dest) / "corrections")
    shutil.copytree(Path(baseline["inputs"]) / "wrappers", Path(dest) / "wrappers")


def _write_json(path, data) -> None:
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(json.dumps(data, indent=1, sort_keys=True, ensure_ascii=True, default=str) + "\n", encoding="ascii")


def _baseline_facts(baseline, cik, finding_ids) -> tuple[dict, dict]:
    """({finding_id: finding}, report_dates) from the baseline database. Raises ValueError when a finding is not in it (and the
    database's own error when it cannot be opened)."""
    con = facts.open_db(baseline["db"])
    try:
        found = {f: facts.finding(con, f) for f in finding_ids}
        dates = facts.report_dates(con, cik)
    finally:
        con.close()
    absent = sorted(f for f, v in found.items() if v is None)
    if absent:
        raise ValueError("finding(s) not in the baseline database %s: %s" % (baseline["db"], ", ".join(absent)))
    return found, dates


# --- baseline and trial -------------------------------------------------------------------------------------------------------

def run_baseline(batch_id, cik, *, build: Build = one_fund_build, root=None, runs_root=None) -> dict:
    """The fund's baseline of the batch, built from fresh copies of the repository's inputs. Refused (ValueError) when it exists.
    Event row baseline_build. Returns {"work", "inputs", "db", "timing"}."""
    home = _free(_scratch(root, batch_id, cik, "baseline"), "one baseline per batch and fund")
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    with events.segment(bdir, batch_id=batch_id, segment="baseline_build", cik=cik) as ev:
        home.mkdir(parents=True)
        inputs = prepare_inputs(home / "inputs")
        work = home / "build"
        timing = _call_build(build, cik, work, inputs)
        ev["outcome"] = "built"
    return {"work": work, "inputs": inputs, "db": work / "scratch.duckdb", "timing": timing}


def _run_trial(batch_id, cik, finding_id, attempt, pkg, baseline, *, build, root, runs_root, today) -> dict:
    """run_trial without the raise: a failed apply or build is out["error"] (the exception, already on the event row) and
    out["db"] None. An attempt folder that exists is a ValueError, raised before anything is written."""
    home = _free(_scratch(root, batch_id, cik, "trial", finding_id, attempt), "an attempt")
    out = {"work": home / "build", "inputs": home / "inputs", "db": None, "timing": {}, "changes": None, "changed_files": [],
           "error": None}
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    try:
        with events.segment(bdir, batch_id=batch_id, segment="trial_build", cik=cik, finding_id=finding_id,
                            attempt=attempt) as ev:
            home.mkdir(parents=True)
            _copy_inputs(baseline, out["inputs"])
            con = facts.open_db(baseline["db"])
            try:
                dates = facts.report_dates(con, cik)
            finally:
                con.close()
            out["changes"] = package.to_changes(pkg, cik=cik, report_dates=dates, batch_id=batch_id, finding_id=finding_id,
                                                today=today)
            out["changed_files"] = package.apply(out["changes"], out["inputs"], cik)
            out["timing"] = _call_build(build, cik, out["work"], out["inputs"])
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
    "changed_files"}; a failed apply or build is raised after its event row is written. Never touches target/warehouse.duckdb, the
    repository's corrections/ or wrappers/, or the baseline's inputs."""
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


def _plain(result):
    if dataclasses.is_dataclass(result) and not isinstance(result, type):
        return dataclasses.asdict(result)
    return dict(result)


def _start_record(record: Path, package_path) -> None:
    record.mkdir(parents=True)
    shutil.copyfile(package_path, record / "package.json")  # the bytes the agent wrote, whatever they hold


def run_fix_attempt(batch_id, cik, finding_id, attempt, package_path, baseline, *, build: Build = one_fund_build, root=None,
                    runs_root=None, today) -> dict:
    """One fix attempt. First, before anything is written, every check that can refuse it: the run record folder and the scratch
    attempt folder are free, the package file exists, the baseline database opens and holds the finding (ValueError, or the
    database's own error). Then: validates the package (an invalid form writes gates.json with the validator's errors, and nothing
    is built), runs the trial, the fix gates and the signature test. Writes package.json, gates.json and signature.json under
    runs.attempt_dir. A failed apply or build does not stop the gates: it is gates.json's trial_error and the gates see no trial
    database. Returns {"gates": [...], "signature": {...}}."""
    rroot = _runs_root(runs_root)
    record = _free(runs.attempt_dir(batch_id, finding_id, attempt, rroot), "an attempt record")
    _free(_scratch(root, batch_id, cik, "trial", finding_id, attempt), "an attempt")
    if not Path(package_path).is_file():
        raise ValueError(f"package {package_path} is not a file")
    found, _ = _baseline_facts(baseline, cik, [finding_id])
    finding = found[finding_id]

    _start_record(record, package_path)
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
                       settings=settings.load(), f5_scope=F5_ALL_CHANGES)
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
    """One closure attempt: no build. First, before anything is written: the run record folder is free, the package file exists,
    the case folder's rows_to_read.csv reads, and the baseline database opens and holds the finding. Then validates the package (an
    invalid form writes gates.json with the validator's errors) and runs the closure gates on the baseline database with C3's draw.
    Writes package.json and gates.json under runs.attempt_dir. Returns {"gates": [...]}."""
    rroot = _runs_root(runs_root)
    record = _free(runs.attempt_dir(batch_id, finding_id, attempt, rroot), "an attempt record")
    if not Path(package_path).is_file():
        raise ValueError(f"package {package_path} is not a file")
    drawn = _drawn(case_dir)
    found, _ = _baseline_facts(baseline, cik, [finding_id])
    finding = found[finding_id]

    _start_record(record, package_path)
    pkg, form_errors = _load_package(package_path, finding)
    if form_errors:
        _write_json(record / "gates.json", {"form_errors": form_errors, "gates": []})
        return {"gates": []}
    ctx = _close_context(finding=finding, pkg=pkg, base_db=Path(baseline["db"]), drawn=drawn, settings=settings.load())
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


def _rebuild_verdicts(batch_id, cik, n, items, baseline, out, runs_root) -> dict:
    """{"F3": result, "own": {finding_id: {"F4": result, "F5": result}}} for rebuild n, which built. F3 runs once (one build, one
    test run); F4 and F5 run per package, F5 with f5_scope F5_DECLARED_KEYS. No other gate runs. The event rows are told apart from
    a trial's: attempt None and name prefix "rebuild_<n>:" (F3 also has finding_id None). A gate with no result is 'not run',
    which is not a pass."""
    bdir = runs.batch_dir(batch_id, runs_root)
    prefix = f"rebuild_{n}:"

    def ctx(item):
        return _fix_context(finding=item["finding"], pkg=item["pkg"], changes=item["changes"], changed_files=out["changed_files"],
                            cik=cik, base_db=Path(baseline["db"]), trial_db=out["db"], base_work=Path(baseline["work"]),
                            trial_work=out["work"], base_inputs=Path(baseline["inputs"]), trial_inputs=out["inputs"],
                            settings=settings.load(), f5_scope=F5_DECLARED_KEYS)

    f3 = _run_gates(_fix_gates(("F3",)), ctx(items[0]), batch_dir=bdir, batch_id=batch_id, cik=cik, finding_id=None,
                    attempt=None, name_prefix=prefix)
    verdict = {"F3": _result_of(f3, "F3"), "own": {}}
    for item in items:
        results = _run_gates(_fix_gates(_OWN_GATES), ctx(item), batch_dir=bdir, batch_id=batch_id, cik=cik,
                             finding_id=item["finding_id"], attempt=None, name_prefix=prefix)
        verdict["own"][item["finding_id"]] = {g: _result_of(results, g) for g in _OWN_GATES}
    return verdict


def _next_rebuild(root, batch_id, cik) -> int:
    """1 + the highest rebuild/<n> folder that exists (1 when none): a crashed or repeated rebuild restarts after it."""
    home = _scratch(root, batch_id, cik, "rebuild")
    numbers = [int(p.name) for p in home.iterdir() if p.is_dir() and re.fullmatch(r"\d+", p.name)] if home.is_dir() else []
    return max(numbers, default=0) + 1


def _rebuild_once(batch_id, cik, n, items, baseline, dates, *, build, root, runs_root, today, taken_out) -> dict:
    """Applies the items in order to a copy of the baseline's inputs and builds rebuild n. A package that does not convert or apply
    is taken out before the build: conflicts_with <earlier finding> when one of its correction keys is already set by an earlier
    package of this rebuild, else apply_failed: <message>. It removes those from items and appends them to taken_out. A failed
    build is out["error"]."""
    home = _free(_scratch(root, batch_id, cik, "rebuild") / str(n), "a rebuild")
    out = {"work": home / "build", "inputs": home / "inputs", "db": None, "changed_files": [], "error": None}
    bdir = runs.batch_dir(batch_id, runs_root)
    try:
        with events.segment(bdir, batch_id=batch_id, segment="fund_rebuild", name=f"rebuild_{n}", cik=cik) as ev:
            home.mkdir(parents=True)
            _copy_inputs(baseline, out["inputs"])
            owner, changed = {}, []  # correction key -> finding id that set it
            for item in list(items):
                try:
                    item["changes"] = package.to_changes(item["pkg"], cik=cik, report_dates=dates, batch_id=batch_id,
                                                         finding_id=item["finding_id"], today=today)
                    keys = [(r["accession"], r["context_id"], r["field"]) for r in item["changes"]["corrections"]]
                    clash = sorted({owner[k] for k in keys if k in owner})
                    if clash:
                        why = "conflicts_with " + ", ".join(clash)
                    else:
                        changed += [f for f in package.apply(item["changes"], out["inputs"], cik) if f not in changed]
                        owner.update({k: item["finding_id"] for k in keys})
                        continue
                except (ValueError, OSError) as exc:
                    why = f"apply_failed: {exc}"
                items.remove(item)
                taken_out.append({"finding_id": item["finding_id"], "why": why})
            out["changed_files"] = changed
            if not items:
                ev["outcome"] = "nothing_to_build"
                return out
            _call_build(build, cik, out["work"], out["inputs"])
            out["db"] = out["work"] / "scratch.duckdb"
            ev["outcome"] = "built"
    except events.ClearingError as exc:
        out["error"] = exc
    return out


def run_fund_rebuild(batch_id, cik, accepted: list[dict], baseline, *, build: Build = one_fund_build, root=None,
                     runs_root=None, today) -> dict:
    """Applies every accepted package (items {"finding_id", "package_path", "attempt"}, in acceptance order) to one copy of the
    baseline's inputs and builds once into rebuild/<n>; n continues after the highest rebuild folder that exists, so a crashed or
    repeated rebuild restarts. today is the batch date (the corrections' date_added).

    Before a build, a package that conflicts with an earlier accepted one (one correction key both set) is taken out with why
    conflicts_with <earlier finding_id> (the earlier stays); one that otherwise fails to convert or apply, with apply_failed. After
    a build, plan decision 22: a package whose own F4 or F5 does not pass is taken out; if only F3 does not pass (a failed build
    included), the package accepted last is taken out. The fund is rebuilt after each taking out, so a package is taken out at most
    once. Only F3, F4 and F5 run. Event row fund_rebuild per rebuild folder.

    The batch's event log is checked last (assert_event_log_clean), also when the rebuild raises (its finding is then added as a
    note to the exception in flight). Refuses (ValueError) a finding id given twice and a finding the baseline database does not
    hold. Returns {"kept": [finding ids], "taken_out": [{"finding_id", "why"}], "builds": builds started by this call}."""
    rroot = _runs_root(runs_root)
    ids = [a["finding_id"] for a in accepted]
    twice = sorted({f for f in ids if ids.count(f) > 1})
    if twice:
        raise ValueError("finding id(s) given twice in accepted: %s" % ", ".join(twice))
    try:
        found, dates = _baseline_facts(baseline, cik, ids)
        items = [{"finding_id": a["finding_id"], "attempt": a["attempt"], "pkg": package.load(a["package_path"]),
                  "finding": found[a["finding_id"]], "changes": None} for a in accepted]
        taken_out, builds = [], 0
        n = _next_rebuild(root, batch_id, cik)
        while items:
            out = _rebuild_once(batch_id, cik, n, items, baseline, dates, build=build, root=root, runs_root=rroot, today=today,
                                taken_out=taken_out)
            n += 1
            if not items:
                break
            builds += 1
            if out["error"] is not None:
                last = items.pop()
                taken_out.append({"finding_id": last["finding_id"],
                                  "why": f"F3 fail in rebuild {n - 1}: {out['error']}; accepted last"})
                continue
            verdict = _rebuild_verdicts(batch_id, cik, n - 1, items, baseline, out, rroot)
            own = []
            for item in items:
                bad = [f"{g} {r}" for g, r in sorted(verdict["own"][item["finding_id"]].items()) if r != "pass"]
                if bad:
                    own.append((item, ", ".join(bad) + f" in rebuild {n - 1}"))
            if own:
                for item, why in own:
                    items.remove(item)
                    taken_out.append({"finding_id": item["finding_id"], "why": why})
                continue
            if verdict["F3"] != "pass":
                last = items.pop()
                taken_out.append({"finding_id": last["finding_id"],
                                  "why": f"F3 {verdict['F3']} in rebuild {n - 1}; accepted last"})
                continue
            break
    except BaseException as exc:
        try:
            assert_event_log_clean(batch_id, runs_root=rroot)
        except events.ClearingError as broken:
            if hasattr(exc, "add_note"):
                exc.add_note(str(broken))
        raise
    assert_event_log_clean(batch_id, runs_root=rroot)
    return {"kept": [i["finding_id"] for i in items], "taken_out": taken_out, "builds": builds}


def assert_event_log_clean(batch_id, *, runs_root=None) -> None:
    """Raises events.ClearingError("event_log_broken") naming the line numbers of every broken line of the batch's events.jsonl
    (no dbt warning exists for them). A batch with no log yet is clean. Never called inside events.segment: event_log_broken is not
    one of events.ERROR_CLASSES, so a segment would record it as 'exception'."""
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    _, bad = events.read_events_report(bdir)
    if bad:
        raise events.ClearingError("event_log_broken", "%s: broken line %s" % (
            bdir / events.FILE_NAME, ", ".join("line %d" % b for b in bad)))


# --- stubs: Tasks 9, 10 and 11 replace these ------------------------------------------------------------------------------------
# None of them may claim a pass. A stubbed gate run has no results; the stubbed signature test answers needs_owner None.

def _fix_gates(only=None) -> tuple:
    """gates_fix.ALL (Task 9), in order; with only, the gates whose id is in only (the fund rebuild asks for F3, then F4 and F5)."""
    return ()


def _close_gates() -> tuple:
    """gates_close.ALL (Task 10)."""
    return ()


def _fix_context(**fields):
    """gates_fix.FixContext(**fields) (Task 9). The rebuild gives no locked_before / locked_after (F2 does not run there): the
    context must not default them to two equal values."""
    return dict(fields)


def _close_context(**fields):
    """gates_close.CloseContext(**fields) (Task 10)."""
    return dict(fields)


def _locked_hashes():
    """gates_fix.locked_hashes(WAREHOUSE) (Task 9). None: not measured, so it can never equal a measurement."""
    return None


def _run_gates(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt, name_prefix="") -> list:
    """gates.run_gates (Task 9): no gate exists yet, so no result. Task 9's run_gates names each gate's event row
    name_prefix + gate id (the fund rebuild passes "rebuild_<n>:")."""
    return []


def _signature_test(ctx) -> dict:
    """signature.signature_test (Task 11): no answer."""
    return {"needs_owner": None}
