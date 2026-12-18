"""Write one history file for the last FULL dbt build (spec section 11). The view over the files: models/ledger/_ledger.yml.

Kept per test: only those that did not pass or that hold a count (a pinned test passes at its count). The others are a
number. Every other node (model, seed) whose status is error, fail or skipped is kept in the same list with its status.
"removed" lists the tests kept by the newest earlier history file that are not in this run at all (deleted or renamed).
Run from warehouse/ right after .\\dbt.ps1 build: .venv\\Scripts\\python.exe scripts\\record_build.py

A build that had errors, failures or skipped nodes is still recorded (a failing test is what the view is for); its
totals show the error and skipped counts, and the script exits 2 after writing it. A partial build (any selection,
selector, resource type, --empty or --vars) is never recorded, and neither is a build whose readings
(data/readings/_manifest.json) were written after it started, as the history would name the wrong readings. The start is
generated_at minus elapsed_time, which leaves out dbt's parse (about a minute), so a write during the parse is not seen.
"""
import json
import subprocess
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[1]
# Options that make a build partial: any of them set means the run is not a full build. vars changes what is built.
PARTIAL_OPTIONS = ("select", "exclude", "selector", "resource_types", "exclude_resource_types", "empty", "vars")
PROBLEM_STATUSES = ("error", "runtime error", "skipped", "fail")


def refuse(run):
    args = run.get("args") or {}
    if args.get("which") != "build" or any(args.get(k) for k in PARTIAL_OPTIONS):
        return "not a full build"
    return None


def _started(run):
    generated = datetime.fromisoformat(run["metadata"]["generated_at"].replace("Z", "+00:00"))
    return generated.timestamp() - run["elapsed_time"]


def refuse_readings(run, readings_manifest):
    if Path(readings_manifest).stat().st_mtime > _started(run):
        return "readings were written after the build started"
    return None


def removed(run, previous):
    """Kept tests of the previous history file that are not in this run at all (deleted or renamed)."""
    if not previous:
        return []
    ids = {r["unique_id"] for r in run["results"]}
    return sorted(t["test_id"] for t in previous.get("tests", []) if t["test_id"] not in ids)


def summary(run, commit, readings, previous=None):
    kept = {}
    for r in run["results"]:
        kind = r["unique_id"].split(".")[0]
        if kind in ("test", "unit_test"):
            if r["status"] != "pass" or r["failures"]:
                kept[r["unique_id"]] = [r["status"], r["failures"] or 0]
        elif r["status"] in PROBLEM_STATUSES:
            kept[r["unique_id"]] = [r["status"], 0]
    totals = Counter(r["unique_id"].split(".")[0] + " " + r["status"] for r in run["results"])
    return {"built_at": run["metadata"]["generated_at"], "commit": commit, "seconds": round(run["elapsed_time"]),
            "totals": dict(totals), "readings": readings, "removed": removed(run, previous),
            "tests": [{"test_id": k, "status": s, "count": n} for k, (s, n) in sorted(kept.items())]}


def _git(warehouse, *args):
    return subprocess.run(["git", *args], cwd=warehouse, capture_output=True, text=True, check=True).stdout.strip()


def main(warehouse=WAREHOUSE, commit=None):
    warehouse = Path(warehouse)
    run = json.loads((warehouse / "target" / "run_results.json").read_text(encoding="utf-8"))
    why = refuse(run)
    readings_file = warehouse / "data" / "readings" / "_manifest.json"
    why = why or refuse_readings(run, readings_file)
    if why:
        print("nothing recorded: " + why)
        return 1
    if commit is None:
        commit = _git(warehouse, "rev-parse", "HEAD") + ("+uncommitted" if _git(warehouse, "status", "--porcelain", "-uno", "--", ".") else "")
    manifest = json.loads(readings_file.read_text(encoding="utf-8"))
    history = warehouse / "build_history"
    history.mkdir(exist_ok=True)
    files = sorted(history.glob("*.json"), key=lambda p: p.name)
    previous = json.loads(files[-1].read_text(encoding="utf-8")) if files else None
    current = summary(run, commit, {k: manifest[k] for k in ("loader_version", "inputs", "tables")}, previous)
    path = history / (current["built_at"][:19].replace(":", "") + ".json")
    if path.exists():
        print("nothing recorded: this build is already recorded")
        return 1
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(json.dumps(current, indent=1, sort_keys=True) + "\n")
    print("recorded " + path.name)
    bad = {k: v for k, v in current["totals"].items() if k.split(" ", 1)[1] in PROBLEM_STATUSES}
    if bad:
        print("WARNING: this build did not finish clean: " + json.dumps(bad, sort_keys=True))
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
