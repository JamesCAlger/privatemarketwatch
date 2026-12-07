"""Text slice I task I5b: write docs/i5b_company_gics_no_cache_entry.csv (positions with no company cache entry, per fund and
quarter, with the miss classes of fix round 1) from scripts/text/q_i5b_11_no_cache_entry_by_quarter.sql.

Usage (from the warehouse folder, after a build that made int_industry_company_gics, when no dbt process runs):
  .venv\\Scripts\\python.exe scripts\\text\\i5b_export_no_cache_entry.py target\\warehouse.duckdb

The query calls a macro (company_name_key), refs and a source, so it is first compiled by dbt (the dbt beside this Python,
`dbt compile --inline`, default target; compiling writes only dbt's own target/ and logs/ folders), then run on the database
opened read-only. Writes inside warehouse/docs only (any other path is refused before anything is read). A 120-second timeout
interrupts each step; at most 5000 rows are written (the list is under 100 rows). The query reads production's holdings
(data/output, read only). Fix round 1 of task I5b: was a plain query of models.
"""
import csv
import json
import os
import subprocess
import sys
import threading

import duckdb

MAX_ROWS = 5000
TIMEOUT = 120
HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.realpath(os.path.join(HERE, "..", ".."))
DOCS = os.path.join(WAREHOUSE, "docs")
SQL_NAME, OUT_NAME = "q_i5b_11_no_cache_entry_by_quarter.sql", "i5b_company_gics_no_cache_entry.csv"


def compile_sql(text):
    """The query compiled by dbt (Jinja resolved), from the warehouse folder."""
    folder = os.path.dirname(sys.executable)
    dbt = next((os.path.join(folder, n) for n in ("dbt.exe", "dbt") if os.path.exists(os.path.join(folder, n))), None)
    if dbt is None:
        raise SystemExit("dbt is not installed beside this Python")
    env = dict(os.environ, DBT_SEND_ANONYMOUS_USAGE_STATS="false")
    result = subprocess.run([dbt, "compile", "--profiles-dir", ".", "--no-version-check", "--quiet", "--output", "json",
                             "--inline", text], cwd=WAREHOUSE, env=env, capture_output=True, text=True, timeout=TIMEOUT)
    if result.returncode != 0:
        raise SystemExit("dbt compile failed:\n" + result.stdout + result.stderr)
    return json.loads(result.stdout[result.stdout.index("{"):])["compiled"]


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: i5b_export_no_cache_entry.py <database.duckdb>")
    db_path = os.path.abspath(sys.argv[1])
    out_path = os.path.realpath(os.path.join(DOCS, OUT_NAME))
    if os.path.commonpath([out_path, DOCS]) != DOCS or out_path == DOCS:
        raise SystemExit("refused: the output path must be a file inside %s" % DOCS)
    with open(os.path.join(HERE, SQL_NAME), encoding="utf-8") as f:
        sql = compile_sql(f.read())
    os.chdir(WAREHOUSE)  # the source's file path in the compiled SQL is relative to the warehouse folder
    con = duckdb.connect(db_path, read_only=True)
    timer = threading.Timer(TIMEOUT, con.interrupt)
    timer.start()
    try:
        rel = con.execute(sql)
        cols = [d[0] for d in rel.description]
        rows = rel.fetchmany(MAX_ROWS + 1)
        if len(rows) > MAX_ROWS:
            raise SystemExit("more than %d rows from %s: not written" % (MAX_ROWS, SQL_NAME))
        with open(out_path, "w", encoding="utf-8", newline="") as out:
            w = csv.writer(out, lineterminator="\n")
            w.writerow(cols)
            for r in rows:
                w.writerow(["" if v is None else str(v) for v in r])
        print("wrote", len(rows), "rows to", out_path)
    finally:
        timer.cancel()
        con.close()


if __name__ == "__main__":
    main()
