"""Build the project for one fund into its own folder (slice 7 spec section 6). Never writes target/warehouse.duckdb.

Steps: link the fund's filed folder, load its readings, then dbt seed, run and test. Not dbt build: counts pinned for five
funds fail on one fund, and dbt build skips everything below a failed test. Failing tests are therefore expected; they are
compared with the fund's baseline, never read alone. Stops when a step other than the tests fails.

Usage: .venv\\Scripts\\python.exe scripts\\one_fund_build.py --cik <10 digits> --work <empty folder>
           [--corrections-dir DIR] [--wrappers-dir DIR]

--corrections-dir and --wrappers-dir (slice 7 Part 2, plan decision 7) read the corrections store and the wrappers from other
folders, such as a clearing attempt's copies: they go to the loader (--corrections, --wrappers) and to dbt (vars corrections_dir,
wrappers_dir). Omitted, the loader's and dbt's own defaults apply (the repository's warehouse/corrections and warehouse/wrappers).
"""
import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[1]
REPO = WAREHOUSE.parent


def _link(source, target):
    if os.name == "nt":
        import _winapi
        _winapi.CreateJunction(str(source), str(target))
    else:
        os.symlink(source, target, target_is_directory=True)


def _unlink(target):
    # os.rmdir removes a junction itself and refuses a real folder that holds files: the filings are never deleted
    if os.name == "nt":
        os.rmdir(target)
    else:
        os.unlink(target)


def _finish(link, work, timing, failed):
    # The junction is removed first and always; then timing.json is written. An error from either never hides an error already
    # in flight (failed): it is printed as a warning. Without one in flight, the first of them is raised.
    errors = []
    try:
        _unlink(link)
    except OSError as exc:
        errors.append((f"could not remove {link}", exc))
    try:
        (work / "timing.json").write_text(json.dumps(timing, indent=1) + "\n", encoding="utf-8")
    except OSError as exc:
        errors.append((f"could not write timing.json in {work}", exc))
    for what, exc in errors:
        if not failed:
            raise exc
        print(f"warning: {what}: {exc}", file=sys.stderr)


def _run(name, cmd, cwd, env, timing, may_fail=False):
    print(f"== {name}", flush=True)
    start = time.time()
    code = subprocess.run([str(c) for c in cmd], cwd=cwd, env=env).returncode
    timing[name] = {"seconds": round(time.time() - start, 1), "exit": code}
    if code and not may_fail:
        raise SystemExit(f"{name} failed with exit {code}")


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--cik", required=True)
    p.add_argument("--work", required=True)
    p.add_argument("--corrections-dir", default=None)
    p.add_argument("--wrappers-dir", default=None)
    args = p.parse_args(argv)
    if not (len(args.cik) == 10 and args.cik.isdigit()):
        raise SystemExit("--cik must be 10 digits")
    folders = {}  # option -> resolved folder, only for the options given
    for option, value in (("corrections", args.corrections_dir), ("wrappers", args.wrappers_dir)):
        if value is not None:
            folder = Path(value).resolve()
            if not folder.is_dir():
                raise SystemExit(f"--{option}-dir {folder} is not a folder")
            folders[option] = folder
    work = Path(args.work).resolve()
    work.mkdir(parents=True, exist_ok=True)
    if any(work.iterdir()):
        raise SystemExit(f"work folder {work} is not empty")
    source = (WAREHOUSE / "data" / "filed" / f"cik={args.cik}").resolve()
    if not source.is_dir():
        raise SystemExit(f"no filed folder for {args.cik}")

    timing = {}
    filed = work / "filed"
    filed.mkdir()
    link = filed / source.name
    scope = work / "scope.json"
    scope.write_text(json.dumps({"findings_scope": {"ciks": [args.cik]}}), encoding="utf-8")
    env = dict(os.environ, PYTHONPATH=str(WAREHOUSE), DBT_SEND_ANONYMOUS_USAGE_STATS="false",
               WAREHOUSE_SCRATCH_DUCKDB=(work / "scratch.duckdb").as_posix())
    dbt = Path(sys.executable).parent / ("dbt.exe" if os.name == "nt" else "dbt")
    dbt_vars = {"filed_dir": filed.as_posix(), "readings_dir": (work / "readings").as_posix(), "thresholds_file": scope.as_posix()}
    load_inputs = []
    for option, folder in folders.items():
        dbt_vars[f"{option}_dir"] = folder.as_posix()
        load_inputs += [f"--{option}", folder]
    dbt_vars = json.dumps(dbt_vars)

    def dbt_cmd(command):
        return [dbt, command, "--profiles-dir", ".", "--target", "scratch", "--target-path", work / f"target_{command}",
                "--log-path", work / "logs", "--vars", dbt_vars, "--no-version-check"]

    _link(source, link)
    failed = True
    try:
        _run("load", [sys.executable, "-m", "readings_loader", "--scope-file", scope, "--out", work / "readings"] + load_inputs,
             REPO, env, timing)
        _run("seed", dbt_cmd("seed"), WAREHOUSE, env, timing)
        _run("run", dbt_cmd("run"), WAREHOUSE, env, timing)
        _run("test", dbt_cmd("test"), WAREHOUSE, env, timing, may_fail=True)
        if not (work / "target_test" / "run_results.json").exists():
            raise SystemExit("the tests did not run")
        failed = False
    finally:
        _finish(link, work, timing, failed)
    print(json.dumps(timing))
    return 0


if __name__ == "__main__":
    sys.exit(main())
