r"""Text slice F task F1: score the marker read (int_footnote_mark) against the reference readers.

Usage (from the warehouse folder, when no dbt process runs):
  .venv\Scripts\python.exe scripts\text\f1_score_reference.py target\warehouse.duckdb <reader_a.csv> [<reader_b.csv>]

The reference set: docs/f1_reference_key.csv (200 published positions, 40 per fund) and, per reader, a CSV item_id, markers
(numbers separated by ';'), doubt. Unit: one (position row, marker number) pair on the position's OWN row: the model's
mark_place own_cell, end_of_cell and inside_cell. Markers carried from an issuer row (issuer_row) are not on the row the
reader saw and are not scored. Read-only; ASCII output. A reader is a Sonnet model, not a person: where two readers agree
and the model differs, the row is printed so that it can be looked at.
"""
import collections
import csv
import os
import sys

import duckdb

HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.realpath(os.path.join(HERE, "..", "..", "docs"))


def read_reader(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return {r["item_id"]: {int(x) for x in r["markers"].replace(" ", "").split(";") if x.strip()} for r in csv.DictReader(f)}


with open(os.path.join(DOCS, "f1_reference_key.csv"), encoding="utf-8", newline="") as f:
    key = list(csv.DictReader(f))
with open(os.path.join(DOCS, "f1_reference_rows.csv"), encoding="utf-8", newline="") as f:
    cells = {r["item_id"]: r["row_cells"] for r in csv.DictReader(f)}
readers = [read_reader(p) for p in sys.argv[2:]]
con = duckdb.connect(os.path.abspath(sys.argv[1]), read_only=True)
model = collections.defaultdict(set)
place = {}
for acc, ctx, label, mp in con.execute(
        "select accession, context_id, label, mark_place from int_footnote_mark where mark_place <> 'issuer_row'").fetchall():
    model[(acc, ctx)].add(label)
    place[(acc, ctx, label)] = mp
con.close()

for i, rd in enumerate(readers):
    missing = [k["item_id"] for k in key if k["item_id"] not in rd]
    print("reader %d: %d rows, %d of the key missing" % (i + 1, len(rd), len(missing)))
if len(readers) == 2:
    same = sum(readers[0].get(k["item_id"]) == readers[1].get(k["item_id"]) for k in key)
    print("readers give the same marker set on %d of %d rows" % (same, len(key)))


def score(ref, name):
    tot = collections.Counter()
    per = collections.defaultdict(collections.Counter)
    bad = []
    for k in key:
        m, r = model.get((k["accession"], k["context_id"]), set()), ref.get(k["item_id"])
        if r is None:
            continue
        c = per[k["cik"]]
        for target in (tot, c):
            target["rows"] += 1
            target["rows_exact"] += int(m == r)
            target["tp"] += len(m & r)
            target["fp"] += len(m - r)
            target["fn"] += len(r - m)
            target["rows_no_marker"] += int(not r)
        if m != r:
            bad.append((k, sorted(m - r), sorted(r - m)))
    print("\nagainst %s (pairs: found by both / model only / reader only)" % name)
    for cik, c in sorted(per.items()) + [("all", tot)]:
        p = c["tp"] / (c["tp"] + c["fp"]) if c["tp"] + c["fp"] else float("nan")
        rc = c["tp"] / (c["tp"] + c["fn"]) if c["tp"] + c["fn"] else float("nan")
        f1 = 2 * p * rc / (p + rc) if p + rc else float("nan")
        print("  %-10s rows %3d (no marker %3d) exact rows %3d | pairs %4d / %2d / %2d | precision %.3f recall %.3f F1 %.3f" % (
            cik, c["rows"], c["rows_no_marker"], c["rows_exact"], c["tp"], c["fp"], c["fn"], p, rc, f1))
    for k, extra, lost in bad:
        print("  DIFF %s %s row %s: model only %s, reader only %s\n       %s" % (
            k["item_id"], k["cik"], k["row_index"], extra, lost, cells[k["item_id"]].encode("ascii", "replace").decode()[:400]))


for i, rd in enumerate(readers):
    score(rd, "reader %d" % (i + 1))
if len(readers) == 2:
    agreed = {k["item_id"]: readers[0][k["item_id"]] for k in key
              if k["item_id"] in readers[0] and readers[0].get(k["item_id"]) == readers[1].get(k["item_id"])}
    score(agreed, "the rows on which both readers agree")
