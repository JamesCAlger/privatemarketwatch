"""Text slice C task C0: write the two inventory CSVs from their read-only SQL files.

Usage (from the warehouse folder, when no dbt process runs; the database is read by path, so views over data/readings resolve):
  .venv\\Scripts\\python.exe scripts\\text\\c0_export_inventories.py target\\warehouse.duckdb

Writes, inside warehouse/docs only (any other path is refused before anything is read):
  docs/c0_instrument_text_inventory.csv  from scripts/text/q_c0_1b_instrument_inventory.sql
  docs/c0_heading_text_inventory.csv     from scripts/text/q_c0_2b_heading_inventory.sql

The database is opened read-only; a 120-second timeout per query interrupts it; at most 5000 rows are written per file
(the inventories are about 400 and 1,100 rows). Modelled on l8_export_list.py.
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
    ("q_c0_1b_instrument_inventory.sql", "c0_instrument_text_inventory.csv"),
    ("q_c0_2b_heading_inventory.sql", "c0_heading_text_inventory.csv"),
]

if len(sys.argv) != 2:
    raise SystemExit("usage: c0_export_inventories.py <database.duckdb>")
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
