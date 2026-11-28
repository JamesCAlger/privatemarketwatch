"""Text slice L task L8: write the result of one read-only SQL file to a CSV file (a list of corrections for the baseline).

Usage (from the repository root, when no dbt process runs):
  warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\text\\l8_export_list.py <database.duckdb> <query.sql> <out.csv>

The database is opened read-only; a 120-second timeout interrupts the query; at most 5000 rows are written (the lists are a few
hundred). Progress is printed.
"""
import os
import sys
import threading

import duckdb

MAX_ROWS = 5000

db_path, sql_path, out_path = (os.path.abspath(a) for a in sys.argv[1:4])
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
    import csv
    with open(out_path, "w", encoding="utf-8", newline="") as out:
        w = csv.writer(out, lineterminator="\n")
        w.writerow(cols)
        for r in rows:
            w.writerow(["" if v is None else str(v) for v in r])
    print("wrote", len(rows), "rows to", out_path)
finally:
    timer.cancel()
    con.close()
