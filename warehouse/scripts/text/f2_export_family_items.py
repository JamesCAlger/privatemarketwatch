r"""Text slice F task F2c: write docs/f2_family_items.csv from scripts/text/q_f2_1_family_items.sql.

Usage (from the warehouse folder, when no dbt process runs):
  .venv\Scripts\python.exe scripts\text\f2_export_family_items.py target\warehouse.duckdb

Read-only database, 120-second timeout, at most 2000 rows, item_id must be unique. Output inside warehouse/docs only.
"""
import csv
import os
import sys
import threading

import duckdb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.realpath(os.path.join(HERE, "..", "..", "docs", "f2_family_items.csv"))

if len(sys.argv) != 2:
    raise SystemExit("usage: f2_export_family_items.py <database.duckdb>")
con = duckdb.connect(os.path.abspath(sys.argv[1]), read_only=True)
timer = threading.Timer(120, con.interrupt)
timer.start()
try:
    with open(os.path.join(HERE, "q_f2_1_family_items.sql"), encoding="utf-8") as f:
        rel = con.execute(f.read())
    cols = [d[0] for d in rel.description]
    rows = rel.fetchmany(2001)
finally:
    timer.cancel()
    con.close()
if len(rows) > 2000:
    raise SystemExit("more than 2000 rows: not written")
if len({r[0] for r in rows}) != len(rows):
    raise SystemExit("item_id is not unique: not written")
with open(OUT, "w", encoding="utf-8", newline="") as out:
    w = csv.writer(out, lineterminator="\n")
    w.writerow(cols)
    for r in rows:
        w.writerow(["" if v is None else str(v) for v in r])
print("wrote", len(rows), "rows to", OUT)
