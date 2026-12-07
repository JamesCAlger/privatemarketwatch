"""Text slice I task I5b: write docs/i5b_company_gics_no_cache_entry.csv (positions with no company cache entry, per fund and
quarter) from scripts/text/q_i5b_11_no_cache_entry_by_quarter.sql.

Usage (from the warehouse folder, after a build that made int_industry_company_gics, when no dbt process runs):
  .venv\\Scripts\\python.exe scripts\\text\\i5b_export_no_cache_entry.py target\\warehouse.duckdb

Writes inside warehouse/docs only (any other path is refused before anything is read). The database is opened read-only; a
120-second timeout interrupts the query; at most 5000 rows are written (the list is under 100 rows). A copy of
i5_export_sheet.py with its query and output file changed. The query reads models only.
"""
import csv
import os
import sys
import threading

import duckdb

MAX_ROWS = 5000
HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.realpath(os.path.join(HERE, "..", "..", "docs"))
SQL_NAME, OUT_NAME = "q_i5b_11_no_cache_entry_by_quarter.sql", "i5b_company_gics_no_cache_entry.csv"

if len(sys.argv) != 2:
    raise SystemExit("usage: i5b_export_no_cache_entry.py <database.duckdb>")
db_path = os.path.abspath(sys.argv[1])

out_path = os.path.realpath(os.path.join(DOCS, OUT_NAME))
if os.path.commonpath([out_path, DOCS]) != DOCS or out_path == DOCS:
    raise SystemExit("refused: the output path must be a file inside %s" % DOCS)

con = duckdb.connect(db_path, read_only=True)
timer = threading.Timer(120, con.interrupt)
timer.start()
try:
    with open(os.path.join(HERE, SQL_NAME), encoding="utf-8") as f:
        rel = con.execute(f.read())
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
