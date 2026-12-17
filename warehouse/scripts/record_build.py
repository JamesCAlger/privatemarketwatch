"""Write one history file for the last FULL dbt build (spec section 11). The view over the files: models/ledger/_ledger.yml.

Kept per test: only those that did not pass or that hold a count (a pinned test passes at its count). The others are a
number. Run from warehouse/ right after .\\dbt.ps1 build: .venv\\Scripts\\python.exe scripts\\record_build.py

A build that had errors, failures or skipped nodes is still recorded (a failing test is what the view is for); its
totals show the error and skipped counts, and the script exits 2 after writing it. A partial build is never recorded.
"""
import json
import subprocess
import sys
from collections import Counter
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[1]
HISTORY = WAREHOUSE / "build_history"
# Options that make a build partial: any of them set means the run is not a full build.
PARTIAL_OPTIONS = ("select", "exclude", "selector", "resource_types", "exclude_resource_types")
PROBLEM_STATUSES = ("error", "runtime error", "skipped", "fail")


def refuse(run):
    args = run.get("args") or {}
    if args.get("which") != "build" or any(args.get(k) for k in PARTIAL_OPTIONS) or args.get("empty"):
        return "not a full build"
    return None


def summary(run, commit, readings):
    tests = {r["unique_id"]: [r["status"], r["failures"] or 0] for r in run["results"]
             if r["unique_id"].startswith(("test.", "unit_test.")) and (r["status"] != "pass" or r["failures"])}
    totals = Counter(r["unique_id"].split(".")[0] + " " + r["status"] for r in run["results"])
    return {"built_at": run["metadata"]["generated_at"], "commit": commit, "seconds": round(run["elapsed_time"]),
            "totals": dict(totals), "readings": readings,
            "tests": [{"test_id": k, "status": s, "count": n} for k, (s, n) in sorted(tests.items())]}


def _git(*args):
    return subprocess.run(["git", *args], cwd=WAREHOUSE, capture_output=True, text=True, check=True).stdout.strip()


def main():
    run = json.loads((WAREHOUSE / "target" / "run_results.json").read_text(encoding="utf-8"))
    why = refuse(run)
    if why:
        print("nothing recorded: " + why)
        return 1
    commit = _git("rev-parse", "HEAD") + ("+uncommitted" if _git("status", "--porcelain", "-uno", "--", ".") else "")
    manifest = json.loads((WAREHOUSE / "data" / "readings" / "_manifest.json").read_text(encoding="utf-8"))
    current = summary(run, commit, {k: manifest[k] for k in ("loader_version", "inputs", "tables")})
    HISTORY.mkdir(exist_ok=True)
    path = HISTORY / (current["built_at"][:19].replace(":", "") + ".json")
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
