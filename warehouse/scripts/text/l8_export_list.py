"""Text slice L task L8: write the result of one read-only SQL file to a CSV file (a list of corrections for the baseline).

Usage (from the warehouse folder, when no dbt process runs; the database is read by path, so views over data/readings resolve):
  .venv\\Scripts\\python.exe scripts\\text\\l8_export_list.py <database.duckdb> <query.sql> <out.csv>

The database is opened read-only; a 120-second timeout interrupts the query; at most 5000 rows are written (the lists are a few
hundred). The output path must lie inside warehouse/docs (fix round 1): any other path is refused before anything is read.
"""
import csv
import os
import sys
import threading

import duckdb

MAX_ROWS = 5000
DOCS = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "docs"))

db_path, sql_path, out_path = (os.path.abspath(a) for a in sys.argv[1:4])
real_out = os.path.realpath(out_path)
if os.path.commonpath([real_out, DOCS]) != DOCS or real_out == DOCS:
    raise SystemExit("refused: the output path must be a file inside %s" % DOCS)

con = duckdb.connect(db_path, read_only=True)
timer = threading.Timer(120, con.interrupt)
timer.start()
try:
    with open(sql_path, encoding="utf-8") as f:
        sql = f.read()
    rel = con.execute(sql)
    cols = [d[0] for d in rel.description]
    rows = rel.fetchmany(MAX_ROWS + 1)
    if len(rows) > MAX_ROWS:
        raise SystemExit("more than %d rows: not written" % MAX_ROWS)
    with open(real_out, "w", encoding="utf-8", newline="") as out:
        w = csv.writer(out, lineterminator="\n")
        w.writerow(cols)
        for r in rows:
            w.writerow(["" if v is None else str(v) for v in r])
    print("wrote", len(rows), "rows to", real_out)
finally:
    timer.cancel()
    con.close()
