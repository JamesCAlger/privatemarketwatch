"""Text slice C task C7 part 1: one bundle per distinct text of the class vocabulary (the input of the class reader, a CHECK only).

Read-only on the warehouse (target/warehouse.duckdb, read_only=True). Writes nothing to it. The bundle carries the printed text and
its printed context and NOTHING of ours: no category, lien, type or issuer kind, no rule id, no fund name or CIK, no issuer name, no
amount. The mapping from the unit key (a hash of fund, source and text) to the vocabulary line is written to a manifest that sits
OUTSIDE the bundles folder (<run folder>/manifest.tsv) and is never sent.

Usage (from the repository root or from warehouse/):
  warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\text\\export_class_bundles.py <run folder> [--vocabulary FILE]
  Writes <run folder>/bundles/<unit_key>.json (UTF-8, sorted keys) and <run folder>/manifest.tsv. ASCII progress.

Bundle, source instrument_text (a cell of the instrument column):
  {"source_kind": "instrument_cell", "text": "<as printed>", "heading_paths": [{"path": "H0 > H1 > H2"}, ...up to 3...],
   "more_paths": <number of further distinct paths>}
  The paths are the headings printed above the positions that carry the text, outer level first, most positions first
  (ties by text). A path is shown with the word "(continued)" removed.
Bundle, source heading (a heading of the schedule):
  {"source_kind": "schedule_heading", "text": "<as printed>", "level": <int: 0 is the innermost level; larger levels are outer>,
   "cells_under": ["<cell text>", ...up to 5...], "more_cells": <number of further distinct cell texts>}
  The cell texts are the instrument cells of the positions under the heading, most positions first (ties by text).
The answer options (value lists and definitions) are in the system prompt of class_proposal_contract.py, not in the bundle.
"""
import argparse
import csv
import hashlib
import json
import os
import sys

import duckdb

WAREHOUSE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
REPO = os.path.dirname(WAREHOUSE)
DEFAULT_VOCABULARY = os.path.join(WAREHOUSE, "scripts", "text", "class_vocabulary.csv")
MAX_PATHS = 3
MAX_CELLS = 5

# The two match keys are the same expressions as macros class_text_key_instrument and class_text_key_heading (copied; checked in the
# tests against the vocabulary: every vocabulary text must find its key).
KEY_INSTRUMENT = ("lower(trim(regexp_replace(regexp_replace({e}, (select pattern from page_name_mark_pattern "
                  "where pattern_id = 'footnote_digit_mark_trailing'), '', 'g'), '\\s+', ' ', 'g')))")
KEY_HEADING = ("regexp_replace(regexp_replace(regexp_replace(lower(coalesce({e}, '')), '\\(?\\s*continued\\s*\\)?', '', 'g'), "
               "'\\(\\s*[a-z0-9]{{1,3}}\\s*\\)', '', 'g'), '[\\s\\x{{00A0}}]', '', 'g')")

SQL_PATHS = """
with pos as (select cik, accession, context_id from int_row_corrected where is_published)
, inst as (
    select p.cik, p.accession, p.context_id, %(kinst)s as k
    from pos p join int_name_corrected n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
)
, iss as (
    select distinct p.cik, %(kiss)s as k
    from pos p join int_name_corrected n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'issuer' and n.value is not null and trim(n.value) <> ''
)
, hkey as (
    select distinct p.cik, h.text, %(khd)s as k
    from pos p join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
)
, issuer_heading as (
    -- a heading that is a published issuer of the same fund, or the first words of one (a brand: 'Dish Network' for 'DISH Network
    -- Corporation'), is an issuer name, not a class heading: it is left out of the path (the bundle carries no issuer name)
    select distinct hk.cik, hk.text
    from hkey hk join iss on iss.cik = hk.cik and (iss.k = hk.k or (length(hk.k) >= 4 and starts_with(iss.k, hk.k || ' ')))
)
, path as (
    select p.cik, p.accession, p.context_id
        , string_agg(trim(regexp_replace(h.text, '\\(?\\s*continued\\s*\\)?', '', 'gi')), ' > ' order by h.heading_level desc) as path
    from pos p join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
    where not exists (select 1 from issuer_heading ih where ih.cik = p.cik and ih.text = h.text)
    group by all
)
select i.cik, i.k as text_key, coalesce(pa.path, '') as path, count(*) as positions
from inst i left join path pa on pa.cik = i.cik and pa.accession = i.accession and pa.context_id = i.context_id
group by all
""" % {"kinst": KEY_INSTRUMENT.format(e="n.value"), "kiss": KEY_INSTRUMENT.format(e="n.value"), "khd": KEY_INSTRUMENT.format(e="h.text")}

SQL_UNDER = """
with pos as (select cik, accession, context_id from int_row_corrected where is_published)
, hd as (
    select p.cik, p.accession, p.context_id, h.heading_level, %(khead)s as k
    from pos p join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
)
, cell as (
    select p.cik, p.accession, p.context_id, n.value as text
    from pos p join int_name_corrected n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
)
select hd.cik, hd.k as text_key, hd.heading_level, coalesce(c.text, '') as cell_text, count(*) as positions
from hd left join cell c on c.cik = hd.cik and c.accession = hd.accession and c.context_id = hd.context_id
group by all
""" % {"khead": KEY_HEADING.format(e="h.text")}


def unit_key(cik, source, text):
    return hashlib.sha256(("%s|%s|%s" % (cik, source, text)).encode("utf-8")).hexdigest()[:16]


def build_bundles(vocab_rows, path_rows, under_rows, coverage):
    """Pure function: vocabulary rows (dicts), the query rows, coverage {(cik, source, key): printed_seen} -> list of
    (unit_key, bundle dict, vocabulary row). No database here, so a test can drive it."""
    paths = {}
    for cik, key, path, n in path_rows:
        paths.setdefault((cik, key), []).append((path, n))
    under = {}
    for cik, key, level, cell, n in under_rows:
        under.setdefault((cik, key), []).append((level, cell, n))
    out = []
    for v in vocab_rows:
        cik, source, key = v["cik"], v["source"], v["text"]
        text = v["text_printed"]
        if source == "instrument_text":
            # distinct non-empty paths, most positions first, ties by text
            agg = {}
            for path, n in paths.get((cik, key), []):
                if path:
                    agg[path] = agg.get(path, 0) + n
            ordered = sorted(agg.items(), key=lambda kv: (-kv[1], kv[0]))
            b = {"source_kind": "instrument_cell", "text": text,
                 "heading_paths": [{"path": p} for p, _ in ordered[:MAX_PATHS]], "more_paths": max(0, len(ordered) - MAX_PATHS)}
        elif source == "heading":
            rows = under.get((cik, key), [])
            levels = {}
            cells = {}
            for level, cell, n in rows:
                levels[level] = levels.get(level, 0) + n
                if cell:
                    cells[cell] = cells.get(cell, 0) + n
            level = sorted(levels.items(), key=lambda kv: (-kv[1], kv[0]))[0][0] if levels else None
            ordered = sorted(cells.items(), key=lambda kv: (-kv[1], kv[0]))
            b = {"source_kind": "schedule_heading", "text": text, "level": level,
                 "cells_under": [c for c, _ in ordered[:MAX_CELLS]], "more_cells": max(0, len(ordered) - MAX_CELLS)}
        else:
            raise ValueError("unknown source " + source)
        out.append((unit_key(cik, source, key), b, v))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("run_dir")
    ap.add_argument("--vocabulary", default=DEFAULT_VOCABULARY)
    args = ap.parse_args()
    run_dir = os.path.abspath(args.run_dir)
    for forbidden in (os.path.join(REPO, "data"), os.path.join(WAREHOUSE, "data"), os.path.join(WAREHOUSE, "target")):
        if os.path.commonpath([run_dir, forbidden]) == forbidden:
            print("refused: run folder is under " + forbidden)
            return 2
    bundle_dir = os.path.join(run_dir, "bundles")
    os.makedirs(bundle_dir, exist_ok=True)

    with open(args.vocabulary, encoding="utf-8", newline="") as f:
        vocab = list(csv.DictReader(f))
    os.chdir(WAREHOUSE)  # views over parquet resolve from here
    con = duckdb.connect(os.path.join(WAREHOUSE, "target", "warehouse.duckdb"), read_only=True)
    try:
        path_rows = con.execute(SQL_PATHS).fetchall()
        under_rows = con.execute(SQL_UNDER).fetchall()
        cov = con.execute("select cik, source, text_key, positions from int_class_text_coverage").fetchall()
    finally:
        con.close()
    positions = {(c, s, k): p for c, s, k, p in cov}
    built = build_bundles(vocab, path_rows, under_rows, positions)
    keys = [u for u, _, _ in built]
    if len(set(keys)) != len(keys):
        print("refused: two vocabulary lines share a unit key")
        return 2

    manifest = ["\t".join(["unit_key", "cik", "source", "text_key", "text_printed", "positions", "category", "lien", "instrument_type",
                           "issuer_kind", "under_category", "states_no_class", "unsure_other", "bundle_chars"])]
    for i, (uk, b, v) in enumerate(sorted(built, key=lambda t: t[0]), 1):
        body = json.dumps(b, ensure_ascii=False, sort_keys=True, indent=1)
        with open(os.path.join(bundle_dir, uk + ".json"), "wb") as f:
            f.write(body.encode("utf-8"))
        manifest.append("\t".join([uk, v["cik"], v["source"], v["text"], v["text_printed"].replace("\t", " "),
                                   str(positions.get((v["cik"], v["source"], v["text"]), 0)), v["category"], v["lien"],
                                   v["instrument_type"], v["issuer_kind"], v["under_category"], v["states_no_class"],
                                   v["unsure_other"], str(len(body))]))
        if i % 100 == 0 or i == len(built):
            print("written %d of %d" % (i, len(built)))
    with open(os.path.join(run_dir, "manifest.tsv"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(manifest) + "\n")
    print("bundles: %d, folder: %s, manifest: %s" % (len(built), bundle_dir, os.path.join(run_dir, "manifest.tsv")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
