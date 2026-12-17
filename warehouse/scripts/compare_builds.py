"""Rows that differ between two build databases, per model table. Read-only.

A row counts as many times as it occurs (EXCEPT ALL). With --cik only that fund's rows are compared: by column cik, or
by the accessions of int_source_row when a model has no cik. A model with neither is compared whole.
Views are not compared: they read files, and the tables built from them are compared.

Usage: .venv\\Scripts\\python.exe scripts\\compare_builds.py <left> <right> [--cik C] [--ignore col ...] [--out f.csv]
"""
import argparse
import csv
import sys
from pathlib import Path

import duckdb

FIELDS = ["model", "left_only", "right_only", "error"]


def _tables(con, alias):
    rows = con.execute("select table_name from duckdb_tables() where database_name = ? and schema_name = 'main'", [alias])
    return {r[0] for r in rows.fetchall()}


def _columns(con, alias, table):
    rows = con.execute("select column_name from duckdb_columns() where database_name = ? and schema_name = 'main' "
                       "and table_name = ? order by column_index", [alias, table])
    return [r[0] for r in rows.fetchall()]


def _select(alias, table, columns, every_column, cik):
    sql = "select " + ", ".join(f'"{c}"' for c in columns) + f' from {alias}.main."{table}"'
    if cik and "cik" in every_column:
        return sql + f" where cik = '{cik}'"
    if cik and "accession" in every_column:
        return sql + f" where accession in (select accession from {alias}.main.int_source_row where cik = '{cik}')"
    return sql


def compare(left, right, cik=None, ignore=()):
    if cik is not None and not (len(cik) == 10 and cik.isdigit()):
        raise ValueError("cik must be 10 digits")
    con = duckdb.connect()
    con.execute(f"attach '{Path(left).as_posix()}' as l (read_only)")
    con.execute(f"attach '{Path(right).as_posix()}' as r (read_only)")
    lt, rt = _tables(con, "l"), _tables(con, "r")
    out = []
    for table in sorted(lt | rt):
        row = {"model": table, "left_only": 0, "right_only": 0, "error": ""}
        out.append(row)
        if table not in rt or table not in lt:
            row["error"] = "missing on the right" if table in lt else "missing on the left"
            continue
        lc, rc = _columns(con, "l", table), _columns(con, "r", table)
        if set(lc) != set(rc):
            row["error"] = "columns differ: " + ", ".join(sorted(set(lc) ^ set(rc)))
            continue
        cols = [c for c in lc if c not in ignore]
        if not cols:
            row["error"] = "every column ignored"
            continue
        a, b = _select("l", table, cols, lc, cik), _select("r", table, cols, lc, cik)
        row["left_only"] = con.execute(f"select count(*) from ({a} except all {b})").fetchone()[0]
        row["right_only"] = con.execute(f"select count(*) from ({b} except all {a})").fetchone()[0]
    con.close()
    return out


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("left")
    p.add_argument("right")
    p.add_argument("--cik")
    p.add_argument("--ignore", nargs="*", default=[])
    p.add_argument("--out")
    args = p.parse_args(argv)
    result = compare(args.left, args.right, args.cik, tuple(args.ignore))
    differ = [r for r in result if r["left_only"] or r["right_only"] or r["error"]]
    if args.out:
        with open(args.out, "w", encoding="utf-8", newline="") as fh:
            w = csv.DictWriter(fh, FIELDS, lineterminator="\n")
            w.writeheader()
            w.writerows(result)
    for r in differ:
        print("%(model)s left_only=%(left_only)s right_only=%(right_only)s %(error)s" % r)
    print(f"{len(result)} tables compared, {len(differ)} differ")
    return 1 if differ else 0


if __name__ == "__main__":
    sys.exit(main())
