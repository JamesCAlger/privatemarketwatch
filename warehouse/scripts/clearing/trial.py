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
scripts/one_fund_build.py with the warehouse .venv's Python or the active interpreter in CI, killed with its whole process
tree after BUILD_TIMEOUT_S (events.ClearingError("timeout")). A timing dict whose load, seed or run is missing or did not exit 0 is
build_failed too, whichever Build returned it.

The fix gates (Task 9) are gates_fix.ALL and the closure gates (Task 10) gates_close.ALL, both run by gates.run_gates. The signature
test (Task 11) is signature.signature_test on a signature.SigContext made from the attempt's FixContext; it runs after the gates
also when the trial build failed (its questions then answer yes: nothing measured is never a no). Its result is written to
signature.json in the run record only, never into a case folder. A fund rebuild reads a gate with no result as not passed.

Gate contexts (gates_fix.FixContext), beyond the plan's list:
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

from . import WAREHOUSE, events, facts, gates, gates_close, gates_fix, package, runs, settings, signature
from .gates_fix import BUILD_STEPS, F5_ALL_CHANGES, F5_DECLARED_KEYS

Build = Callable[[str, Path, Path, Path], dict]

SOURCE_CORRECTIONS = WAREHOUSE / "corrections"
SOURCE_WRAPPERS = WAREHOUSE / "wrappers"
SCRATCH_ROOT = runs.SCRATCH  # root=None
RUNS_ROOT = runs.RUNS        # runs_root=None
VENV_PYTHON = WAREHOUSE / ".venv" / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
ONE_FUND_BUILD = WAREHOUSE / "scripts" / "one_fund_build.py"
BUILD_TIMEOUT_S = 2700  # 45 minutes: a one-fund build takes about 10 (Apollo, 2026-12-19)
# BUILD_STEPS (gates_fix): a failure of load, seed or run is build_failed; failing tests are compared by gate F3, not here
LOCKED_RECORD = "locked_hashes.json"  # <baseline>/locked_hashes.json: the locked files' hashes when the baseline was built
LINK_LEFT_SUFFIX = ".LINK_LEFT.txt"  # <work>.LINK_LEFT.txt: a link to the filings could not be removed after a build
REBUILD_GATES = ("F3", "F4", "F5")  # plan decision 22: the only gates a fund rebuild runs
_OWN_GATES = ("F4", "F5")


# --- builds -------------------------------------------------------------------------------------------------------------------

def _kill_tree(proc) -> None:
    """Kills proc and every process it started (dbt.exe is a grandchild of one_fund_build.py). Never raises: when the tree kill
    (taskkill on Windows, killpg elsewhere) is missing or fails, proc itself is killed, so the caller's error stays the one raised."""
    tree_killed = False
    try:
        if os.name == "nt":
            done = subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], stdout=subprocess.DEVNULL,
                                  stderr=subprocess.DEVNULL)
            tree_killed = done.returncode == 0
        else:
            os.killpg(proc.pid, signal.SIGKILL)
            tree_killed = True
    except (OSError, subprocess.SubprocessError):  # taskkill missing, killpg refused or the group gone
        pass
    if not tree_killed:
        try:
            proc.kill()
        except OSError:
            pass
    try:
        proc.wait(timeout=30)
    except (subprocess.TimeoutExpired, OSError):
        try:
            proc.kill()
            proc.wait(timeout=30)
        except (subprocess.TimeoutExpired, OSError):
            pass


def _is_link(path) -> bool:
    path = Path(path)
    return path.is_symlink() or path.is_junction()


def _remove_link(path) -> None:
    """Removes the link at path itself (a junction or a symbolic link), never what it points to and never by walking it. A path that
    is not a link is a ValueError and is left as it is."""
    path = Path(path)
    if not _is_link(path):
        raise ValueError(f"{path} is not a link; only a link is removed here")
    if os.name == "nt" and (path.is_junction() or path.is_dir()):
        os.rmdir(path)  # removes a directory junction or link itself; refuses a real folder
    else:
        os.unlink(path)


def _remove_links(work) -> None:
    """Removes every link directly under <work>/filed (one_fund_build links the fund's filed folder there and removes it in its own
    _finish, which a killed build never reaches). Real folders and files are left alone."""
    filed = Path(work) / "filed"
    if not filed.is_dir() or _is_link(filed):
        return
    for entry in filed.iterdir():
        if _is_link(entry):
            _remove_link(entry)


def _mark_link_left(work, exc) -> str:
    """A link under <work>/filed could not be removed: writes the marker file <work>.LINK_LEFT.txt beside the work folder and
    returns the warning to put into the error raised. Never raises (a marker that cannot be written is said in the warning)."""
    work = Path(work)
    marker = work.parent / (work.name + LINK_LEFT_SUFFIX)
    warning = ("WARNING: a link under %s may still point at the source filings; remove the link itself (rmdir), never its "
               "contents: %s" % (work / "filed", exc))
    text = ("%s\n\nThe folder %s holds a live link to the source filings. It must not be deleted recursively (no rmtree, no rd /s, "
            "no Remove-Item -Recurse): that would delete the filings themselves. Remove the link under %s on its own first "
            "(rmdir on Windows, unlink elsewhere), then this file.\n" % (warning, work, work / "filed"))
    try:
        marker.write_text(text, encoding="ascii", errors="replace")
        return warning + "; marker " + str(marker)
    except OSError as werr:
        return warning + "; the marker file %s could not be written: %s" % (marker, werr)


def _end_killed(proc, work) -> str | None:
    """Kills the build's tree and removes the links one_fund_build left under <work>/filed. Never raises (the caller's error stays
    the one raised); a link that could not be removed writes <work>.LINK_LEFT.txt and is returned as a warning for that error."""
    _kill_tree(proc)
    try:
        _remove_links(work)
    except (OSError, ValueError) as exc:
        return _mark_link_left(work, exc)
    return None


def one_fund_build(cik, work, corrections_dir, wrappers_dir) -> dict:
    """Runs scripts/one_fund_build.py for cik into work (which must not exist or be empty) on the given input folders; its output
    goes to <work>.log beside work. Returns timing.json. Raises events.ClearingError("build_failed") when the script fails and
    events.ClearingError("timeout") after BUILD_TIMEOUT_S, when the script and every process it started have been killed. Whenever
    the build ends, the link to the fund's filed folder under <work>/filed is removed (the link only, by _remove_links): a killed
    build never reaches one_fund_build's own clean-up, and a live link left in scratch would let a folder delete reach the filings."""
    work = Path(work)
    work.parent.mkdir(parents=True, exist_ok=True)
    log = work.parent / (work.name + ".log")
    python = VENV_PYTHON if VENV_PYTHON.is_file() else sys.executable
    cmd = [python, ONE_FUND_BUILD, "--cik", str(cik), "--work", work, "--corrections-dir", corrections_dir,
           "--wrappers-dir", wrappers_dir]
    group = {} if os.name == "nt" else {"start_new_session": True}
    with open(log, "w", encoding="utf-8") as out:
        proc = subprocess.Popen([str(c) for c in cmd], cwd=str(WAREHOUSE), stdout=out, stderr=subprocess.STDOUT, **group)
        try:
            code = proc.wait(timeout=BUILD_TIMEOUT_S)
        except subprocess.TimeoutExpired:
            note = _end_killed(proc, work)
            detail = "one_fund_build ran longer than %s s and was killed with its process tree; log %s" % (BUILD_TIMEOUT_S, log)
            if note:  # in the detail itself, first: the event row's error_detail is the detail (cut at 500), not the notes
                detail = note + "; " + detail
            raise events.ClearingError("timeout", detail) from None
        except BaseException as exc:
            note = _end_killed(proc, work)
            if note:
                exc.add_note(note)
            raise
    link_left = None
    try:
        _remove_links(work)  # normally already removed by one_fund_build itself
    except (OSError, ValueError) as exc:
        link_left = _mark_link_left(work, exc)
    timing = _timing(work)
    if code:
        failed = [f"{k} exit {v.get('exit')}" for k, v in timing.items() if isinstance(v, dict) and v.get("exit")]
        detail = "one_fund_build exit %d (%s); log %s" % (code, ", ".join(failed) or "no step recorded", log)
        if link_left:  # the build failure stays the error raised; the link left is attached to it (first: error_detail is cut)
            detail = link_left + "; " + detail
        err = events.ClearingError("build_failed", detail)
        if link_left:
            err.add_note(link_left)
        raise err
    if link_left:  # a build that ended well but left a live link to the filings is not used
        raise OSError(link_left)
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
    """({finding_id: finding}, report_dates) from the baseline database. Raises ValueError when a finding is not in it or is a
    finding of another fund than cik (and the database's own error when it cannot be opened)."""
    con = facts.open_db(baseline["db"])
    try:
        found = {f: facts.finding(con, f) for f in finding_ids}
        dates = facts.report_dates(con, cik)
    finally:
        con.close()
    absent = sorted(f for f, v in found.items() if v is None)
    if absent:
        raise ValueError("finding(s) not in the baseline database %s: %s" % (baseline["db"], ", ".join(absent)))
    other = sorted("%s (fund %s)" % (f, v.get("cik")) for f, v in found.items() if str(v.get("cik")) != str(cik))
    if other:
        raise ValueError("finding(s) of another fund than %s in the baseline database: %s" % (cik, ", ".join(other)))
    return found, dates


# --- baseline and trial -------------------------------------------------------------------------------------------------------

def run_baseline(batch_id, cik, *, build: Build = one_fund_build, root=None, runs_root=None) -> dict:
    """The fund's baseline of the batch, built from fresh copies of the repository's inputs. Refused (ValueError) when it exists.
    The hashes of the locked files (gates_fix.locked_hashes) are taken when the baseline is built and written to
    <baseline>/LOCKED_RECORD beside the build, so a later process reads them too: they are every trial's locked_before (gate F2).
    Event row baseline_build. Returns {"work", "inputs", "db", "timing", "locked"}."""
    home = _free(_scratch(root, batch_id, cik, "baseline"), "one baseline per batch and fund")
    bdir = runs.batch_dir(batch_id, _runs_root(runs_root))
    with events.segment(bdir, batch_id=batch_id, segment="baseline_build", cik=cik) as ev:
        home.mkdir(parents=True)
        locked = _locked_hashes()
        _write_json(home / LOCKED_RECORD, locked)
        inputs = prepare_inputs(home / "inputs")
        work = home / "build"
        timing = _call_build(build, cik, work, inputs)
        ev["outcome"] = "built"
    return {"work": work, "inputs": inputs, "db": work / "scratch.duckdb", "timing": timing, "locked": locked}


def _hash_record(data) -> bool:
    """A record of locked hashes: an object of text to text."""
    return isinstance(data, dict) and all(isinstance(k, str) and isinstance(v, str) for k, v in data.items())


def locked_record(baseline) -> tuple[dict | None, str | None]:
    """(the locked-file hashes recorded when the baseline was built, an error). Two records may exist: the baseline dict's "locked"
    (in memory, from run_baseline) and <baseline>/LOCKED_RECORD on disk (the folder above its build, for a later process). The
    in-memory record is preferred. The error (gate F2 then fails with it) is set when the file exists but cannot be read or is not
    an object of text to text, when the in-memory record is not that shape, or when both exist and differ. Neither: (None, None),
    and F2 is not_applicable, never pass. Never raises for a bad record."""
    memory = baseline.get("locked")
    disk, error = None, None
    if memory is not None and not _hash_record(memory):
        return None, "the baseline's in-memory record of locked hashes is not an object of text to text"
    if baseline.get("work") is not None:
        path = Path(baseline["work"]).parent / LOCKED_RECORD
        if path.exists():
            try:
                disk = json.loads(path.read_text(encoding="ascii"))
            except (OSError, ValueError) as exc:
                return (dict(memory) if memory is not None else None), "the record %s cannot be read: %s: %s" % (
                    path, type(exc).__name__, exc)
            if not _hash_record(disk):
                return (dict(memory) if memory is not None else None), (
                    "the record %s is not an object of text to text" % path)
            if memory is not None and disk != memory:
                changed = sorted(set(disk) ^ set(memory) | {k for k in set(disk) & set(memory) if disk[k] != memory[k]})
                error = "the in-memory record and the record %s differ (%d file(s), first: %s)" % (
                    path, len(changed), ", ".join(changed[:5]))
    data = memory if memory is not None else disk
    return (dict(data) if data is not None else None), error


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
    attempt folder are free, the package file exists, the baseline database opens and holds the finding, the settings load
    (ValueError, or the database's own error). Then: validates the package (an invalid form writes gates.json with the
    validator's errors, and nothing is built), runs the trial, the fix gates and the signature test. Writes package.json,
    gates.json and signature.json under runs.attempt_dir. A failed apply or build does not stop the gates: it is gates.json's trial_error and the gates see no trial
    database. Returns {"gates": [...], "signature": {...}}.

    For Part 3's batch runner: a finding the baseline database does not hold is a ValueError ("not in the baseline database"). The
    runner must record that finding as not in baseline and go on with the batch, not abort it."""
    rroot = _runs_root(runs_root)
    record = _free(runs.attempt_dir(batch_id, finding_id, attempt, rroot), "an attempt record")
    _free(_scratch(root, batch_id, cik, "trial", finding_id, attempt), "an attempt")
    if not Path(package_path).is_file():
        raise ValueError(f"package {package_path} is not a file")
    found, _ = _baseline_facts(baseline, cik, [finding_id])
    finding = found[finding_id]
    gate_settings = settings.load()
    locked_before, locked_error = locked_record(baseline)  # measured when the baseline was built, not now (gate F2's window)

    _start_record(record, package_path)
    pkg, form_errors = _load_package(package_path, finding)
    if form_errors:
        _write_json(record / "gates.json", {"form_errors": form_errors, "gates": []})
        return {"gates": [], "signature": None}
    out = _run_trial(batch_id, cik, finding_id, attempt, pkg, baseline, build=build, root=root, runs_root=rroot, today=today)
    locked_after = _locked_hashes()
    ctx = _fix_context(finding=finding, pkg=pkg, changes=out["changes"], changed_files=out["changed_files"], cik=cik,
                       base_db=Path(baseline["db"]), trial_db=out["db"], base_work=Path(baseline["work"]),
                       trial_work=out["work"] if out["db"] is not None else None, base_inputs=Path(baseline["inputs"]),
                       trial_inputs=out["inputs"], locked_before=locked_before, locked_after=locked_after,
                       settings=gate_settings, f5_scope=F5_ALL_CHANGES, locked_record_error=locked_error)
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


DRAW_COLUMNS = ("accession", "context_id")


def _drawn(case_dir) -> list[tuple[str, str]]:
    """C3's draw: (accession, context_id) of the case folder's rows_to_read.csv (UTF-8, written by case_folder.build before the
    agent started), exactly as written. A missing file is the OSError of open; a file without the two columns, or with a row whose
    accession or context_id is empty, is a ValueError. Both are raised before the attempt writes anything."""
    path = Path(case_dir) / "rows_to_read.csv"
    with open(path, encoding="utf-8", newline="") as fh:
        reader = csv.DictReader(fh)
        missing = [c for c in DRAW_COLUMNS if c not in (reader.fieldnames or [])]
        if missing:
            raise ValueError(f"{path}: no column {', '.join(missing)}")
        out = []
        for n, r in enumerate(reader, start=2):
            if not r.get("accession") or not r.get("context_id"):
                raise ValueError(f"{path}: line {n} has no accession or context_id")
            out.append((r["accession"], r["context_id"]))
    return out


def run_close_attempt(batch_id, cik, finding_id, attempt, package_path, baseline, *, runs_root=None, case_dir) -> dict:
    """One closure attempt: no build. First, before anything is written: the run record folder is free, the package file exists,
    the case folder's rows_to_read.csv reads (_drawn), the baseline database opens and holds the finding, and the settings load.
    Then validates the package (an invalid form writes gates.json with the validator's errors and no gate) and runs the closure
    gates C1 to C6 (gates_close.ALL) on the baseline database, with the case folder's draw for C3 (never anything the package
    says) and batch_id, so C3 also draws again and compares. Writes package.json and gates.json under runs.attempt_dir.

    Returns {"gates": [each gate's result as written], "all_passed": gates.all_passed(...)}; gates.json holds the same two keys
    and form_errors. all_passed is False when any gate is fail or not_applicable (plan decision 5) and when no gate ran.

    For Part 3's batch runner: these refusals RAISE before anything is written, so no gates.json exists for them: a missing
    rows_to_read.csv (OSError), a malformed one (ValueError), a used record folder, a missing package file, a finding not in the
    baseline database or of another fund than cik (ValueError), and a baseline database that cannot be opened (its own error). The
    runner must catch them and record the attempt as not passed (as for run_fix_attempt), and go on with the batch."""
    rroot = _runs_root(runs_root)
    record = _free(runs.attempt_dir(batch_id, finding_id, attempt, rroot), "an attempt record")
    if not Path(package_path).is_file():
        raise ValueError(f"package {package_path} is not a file")
    drawn = _drawn(case_dir)
    found, _ = _baseline_facts(baseline, cik, [finding_id])
    finding = found[finding_id]
    gate_settings = settings.load()

    _start_record(record, package_path)
    pkg, form_errors = _load_package(package_path, finding)
    if form_errors:
        _write_json(record / "gates.json", {"form_errors": form_errors, "gates": [], "all_passed": False})
        return {"gates": [], "all_passed": False}
    ctx = _close_context(finding=finding, pkg=pkg, base_db=Path(baseline["db"]), drawn=drawn, settings=gate_settings,
                         batch_id=batch_id)
    results = [_plain(r) for r in _run_gates(_close_gates(), ctx, batch_dir=runs.batch_dir(batch_id, rroot), batch_id=batch_id,
                                              cik=cik, finding_id=finding_id, attempt=attempt)]
    passed = gates.all_passed(results)
    _write_json(record / "gates.json", {"form_errors": [], "gates": results, "all_passed": passed})
    return {"gates": results, "all_passed": passed}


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
    package of this rebuild, else apply_failed: <message> (a ValueError of to_changes or apply). It removes those from items and
    appends them to taken_out. Run-wide errors are not a package's: an OSError (a locked file, a full disk) and a build timeout are
    raised after the event row is written. Any other failed build is out["error"]."""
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
                except ValueError as exc:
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
        if exc.error_class == "timeout":
            raise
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
    once. Only F3, F4 and F5 run. Event row fund_rebuild per rebuild folder. A package file that does not load is taken out with
    apply_failed before any build.

    Run-wide errors are raised, never turned into a package's removal: a today that is not YYYY-MM-DD or a cik that is not ten
    digits (ValueError, before any folder), an OSError while copying or applying, and a build TIMEOUT (events.ClearingError
    "timeout", after its event row): a hung build aborts the rebuild instead of costing one more 45-minute build per package.

    Known limits: a package taken out as conflicts_with A stays out even if A is later taken out by F4 or F5. Conflicts are found on
    correction keys (accession, context_id, field) only; two packages whose rule entries clash surface as apply_failed for the later
    one (the loader's check on the wrapper), not as conflicts_with.

    The batch's event log is checked last (assert_event_log_clean), also when the rebuild raises (its finding is then added as a
    note to the exception in flight). Refuses (ValueError) a finding id given twice and a finding the baseline database does not
    hold. Returns {"kept": [finding ids], "taken_out": [{"finding_id", "why"}], "builds": builds started by this call}."""
    rroot = _runs_root(runs_root)
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(today)):
        raise ValueError(f"today {today!r} must read YYYY-MM-DD (the batch date)")
    if not re.fullmatch(r"\d{10}", str(cik)):
        raise ValueError(f"cik {cik!r} is not ten digits")
    ids = [a["finding_id"] for a in accepted]
    twice = sorted({f for f in ids if ids.count(f) > 1})
    if twice:
        raise ValueError("finding id(s) given twice in accepted: %s" % ", ".join(twice))
    try:
        found, dates = _baseline_facts(baseline, cik, ids)
        items, taken_out, builds = [], [], 0
        for a in accepted:
            try:
                pkg = package.load(a["package_path"])
            except ValueError as exc:
                taken_out.append({"finding_id": a["finding_id"], "why": f"apply_failed: {exc}"})
                continue
            items.append({"finding_id": a["finding_id"], "attempt": a["attempt"], "pkg": pkg, "finding": found[a["finding_id"]],
                          "changes": None})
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


# --- the gates (Tasks 9 and 10) and the signature test (Task 11) --------------------------------------------------------------

def _fix_gates(only=None) -> tuple:
    """gates_fix.ALL, in order; with only, the gates whose id is in only (the fund rebuild asks for F3, then F4 and F5)."""
    return gates_fix.select(only)


def _close_gates() -> tuple:
    """gates_close.ALL: C1 to C6, in order."""
    return gates_close.ALL


def _fix_context(**fields):
    """gates_fix.FixContext(**fields). The rebuild gives no locked_before / locked_after (F2 does not run there): they stay None,
    never two equal values, so F2 there reads not_applicable, not pass."""
    return gates_fix.FixContext(**fields)


def _close_context(**fields):
    """gates_close.CloseContext(**fields)."""
    return gates_close.CloseContext(**fields)


def _locked_hashes():
    """gates_fix.locked_hashes(WAREHOUSE): the sha256 of every locked file of the repository."""
    return gates_fix.locked_hashes(WAREHOUSE)


def _run_gates(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt, name_prefix="") -> list:
    """gates.run_gates: one event row per gate, named name_prefix + gate id (the fund rebuild passes "rebuild_<n>:")."""
    return gates.run_gates(gate_functions, ctx, batch_dir=batch_dir, batch_id=batch_id, cik=cik, finding_id=finding_id,
                           attempt=attempt, name_prefix=name_prefix)


def _signature_test(ctx) -> dict:
    """signature.signature_test on the fix context's package, changes, changed files, fund, databases and settings. A trial that
    did not build has trial_db None: the questions that need it answer yes (unmeasured)."""
    sig_ctx = signature.SigContext(pkg=ctx.pkg, changes=ctx.changes, changed_files=list(ctx.changed_files or []), cik=ctx.cik,
                                   base_db=ctx.base_db, trial_db=ctx.trial_db, settings=ctx.settings)
    return signature.signature_test(sig_ctx)
