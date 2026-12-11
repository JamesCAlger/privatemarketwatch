r"""Text slice F task F1: write the reference-set sheets from scripts/text/q_f1_2_reference_rows.sql.

Usage (from the warehouse folder, when no dbt process runs):
  .venv\Scripts\python.exe scripts\text\f1_export_reference.py target\warehouse.duckdb

Writes, inside warehouse/docs only:
  docs/f1_reference_rows.csv  item_id, header_cells, row_cells: what a reader is given (nothing about the fund or the link)
  docs/f1_reference_key.csv   item_id, cik, accession, context_id, report_date, row_index: never given to a reader
The database is opened read-only; a 120-second timeout interrupts the query; at most 1000 rows.
"""
import csv
import os
import sys
import threading

import duckdb

HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.realpath(os.path.join(HERE, "..", "..", "docs"))
SHEET = ["item_id", "header_cells", "row_cells"]
KEY = ["item_id", "cik", "accession", "context_id", "report_date", "row_index"]

if len(sys.argv) != 2:
    raise SystemExit("usage: f1_export_reference.py <database.duckdb>")
con = duckdb.connect(os.path.abspath(sys.argv[1]), read_only=True)
timer = threading.Timer(120, con.interrupt)
timer.start()
try:
    with open(os.path.join(HERE, "q_f1_2_reference_rows.sql"), encoding="utf-8") as f:
        rel = con.execute(f.read())
    cols = [d[0] for d in rel.description]
    rows = rel.fetchmany(1001)
finally:
    timer.cancel()
    con.close()
if len(rows) > 1000:
    raise SystemExit("more than 1000 rows: not written")
if len({r[0] for r in rows}) != len(rows):
    raise SystemExit("item_id is not unique: not written")
for name, want in (("f1_reference_rows.csv", SHEET), ("f1_reference_key.csv", KEY)):
    path = os.path.join(DOCS, name)
    with open(path, "w", encoding="utf-8", newline="") as out:
        w = csv.writer(out, lineterminator="\n")
        w.writerow(want)
        for r in rows:
            w.writerow(["" if r[cols.index(c)] is None else str(r[cols.index(c)]) for c in want])
    print("wrote", len(rows), "rows to", path)
