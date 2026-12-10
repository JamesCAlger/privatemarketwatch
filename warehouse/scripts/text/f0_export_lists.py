"""Text slice F tasks F0 and FM: write the slice F list CSVs from their read-only SQL files.

Usage (from the warehouse folder, when no dbt process runs):
  .venv\\Scripts\\python.exe scripts\\text\\f0_export_lists.py target\\warehouse.duckdb

Writes, inside warehouse/docs only (any other path is refused before anything is read):
  docs/fm_pilot_items.csv   from scripts/text/q_f0_1_pilot_items.sql (the 50 footnote texts of the model-test pilot)
  docs/fm_full_items.csv    from scripts/text/q_f0_2_full_items.sql (the full test: one text per wording family, none the pilot held)
  docs/f0_wording_families.csv from scripts/text/q_f0_5_wording_families.sql (one row per fund and wording family)

The database is opened read-only; a 120-second timeout per query interrupts it; at most 5000 rows are written per file.
A copy of i0_export_lists.py with other jobs.
"""
import csv
import os
import sys
import threading

import duckdb

MAX_ROWS = 5000
HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.realpath(os.path.join(HERE, "..", "..", "docs"))
JOBS = [
    ("q_f0_1_pilot_items.sql", "fm_pilot_items.csv"),
    ("q_f0_2_full_items.sql", "fm_full_items.csv"),
    ("q_f0_5_wording_families.sql", "f0_wording_families.csv"),
]

if len(sys.argv) != 2:
    raise SystemExit("usage: f0_export_lists.py <database.duckdb>")
db_path = os.path.abspath(sys.argv[1])

# Refuse any output outside warehouse/docs before reading anything.
for _, out_name in JOBS:
    real_out = os.path.realpath(os.path.join(DOCS, out_name))
    if os.path.commonpath([real_out, DOCS]) != DOCS or real_out == DOCS:
        raise SystemExit("refused: the output path must be a file inside %s" % DOCS)

con = duckdb.connect(db_path, read_only=True)
try:
    for sql_name, out_name in JOBS:
        timer = threading.Timer(120, con.interrupt)
        timer.start()
        try:
            with open(os.path.join(HERE, sql_name), encoding="utf-8") as f:
                sql = f.read()
            rel = con.execute(sql)
            cols = [d[0] for d in rel.description]
            rows = rel.fetchmany(MAX_ROWS + 1)
            if len(rows) > MAX_ROWS:
                raise SystemExit("more than %d rows from %s: not written" % (MAX_ROWS, sql_name))
            out_path = os.path.realpath(os.path.join(DOCS, out_name))
            with open(out_path, "w", encoding="utf-8", newline="") as out:
                w = csv.writer(out, lineterminator="\n")
                w.writerow(cols)
                for r in rows:
                    w.writerow(["" if v is None else str(v) for v in r])
            print("wrote", len(rows), "rows to", out_path)
        finally:
            timer.cancel()
finally:
    con.close()
