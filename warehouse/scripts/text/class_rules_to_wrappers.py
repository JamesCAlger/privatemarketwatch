"""Writes the class_text rules (text slice C task C3) from the vocabulary CSV into each fund's wrapper copy.

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\class_rules_to_wrappers.py [--check]

The mapping lives in ONE tracked file, scripts/text/class_vocabulary.csv (the file the owner's corrections edit). One row per
(fund, source, text, dates, condition), columns:
  cik, source (instrument_text | heading), text (the match key: the printed text normalised as the page models normalise it,
  case-folded: lower(name_norm) for an instrument text, page_heading_key for a heading; checked against text_printed by the dbt
  test class_text_rule_key_matches_printed with the same macros, never re-derived here), text_printed (one verbatim spelling),
  category, lien, instrument_type (a value of seeds class_category / class_lien / class_type, or empty: the text does not state
  it), issuer_kind (empty or fund_vehicle: the text names a fund, joint venture or vehicle as the issuer; ruling 11; company
  is never stated), under_category (category values joined by '|': the rule fires only under a heading of one of them; empty = always),
  states_no_class (true | false), valid_from, valid_to (YYYY-MM-DD or empty: open), unsure_other (empty, or the other candidate
  the mapper weighed: the text is on the owner's unsure list), note (why, short).

Each row becomes one `reading_rules` entry {target: class_text, action: class_text, parameter: {...}, valid_from, valid_to,
evidence} (readings_loader/wrappers.py `_class_text` for the fields). This script replaces every entry whose target is
class_text and keeps every other entry where it is; the class_text entries go at the end, sorted by source, text, dates and
condition. Each wrapper is run through the loader's own checks (values in the three lists, lien only on a category that takes
one, under_category values, no two rules of one fund, source and text overlapping in dates and condition) before anything is
written. The CSV is rewritten in its canonical form (sorted by cik, source, text, valid_from, under_category; LF; minimal
quoting). Output is deterministic; --check writes nothing and exits 1 if a wrapper or the CSV would change. The wrapper's own
escaping and line endings are kept. Rule ids are computed by the loader on load, as for every other kind.
"""
import csv
import io
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, WAREHOUSE)

from readings_loader import LoadError  # noqa: E402
from readings_loader.wrappers import flatten  # noqa: E402

WRAPPERS = os.path.join(WAREHOUSE, "wrappers")
CSV_PATH = os.path.join(HERE, "class_vocabulary.csv")
COLUMNS = ["cik", "source", "text", "text_printed", "category", "lien", "instrument_type", "issuer_kind", "under_category",
           "states_no_class", "valid_from", "valid_to", "unsure_other", "note"]
EVIDENCE = ("Text slice C task C3 class vocabulary (warehouse/scripts/text/class_vocabulary.csv; owner sheet "
            "warehouse/docs/c3_class_vocabulary.csv). Mapped from the printed text and the C2 list definitions only, not from "
            "production's value. Not accepted by a check: no page was read by a person.")


def read_rows(path=CSV_PATH):
    """The CSV rows as dicts, shape-checked. Raises LoadError."""
    with open(path, encoding="utf-8", newline="") as fh:
        raw = fh.read()
    reader = csv.DictReader(io.StringIO(raw))
    if reader.fieldnames != COLUMNS:
        raise LoadError(f"class_vocabulary.csv columns must be exactly {COLUMNS}, got {reader.fieldnames}")
    rows = []
    for n, r in enumerate(reader, start=2):
        if None in r or any(v is None for v in r.values()):
            raise LoadError(f"class_vocabulary.csv line {n}: wrong number of fields")
        if r["states_no_class"] not in ("true", "false"):
            raise LoadError(f"class_vocabulary.csv line {n}: states_no_class must be true or false")
        rows.append(r)
    return raw, rows


def sort_key(r):
    return (r["cik"], r["source"], r["text"], r["valid_from"], r["under_category"])


def canonical_csv(rows):
    out = io.StringIO()
    w = csv.DictWriter(out, fieldnames=COLUMNS, lineterminator="\n")
    w.writeheader()
    for r in sorted(rows, key=sort_key):
        w.writerow(r)
    return out.getvalue()


def entry(r):
    """One wrapper entry from one CSV row."""
    under = [u for u in r["under_category"].split("|") if u] if r["under_category"] else []
    out = {"target": "class_text", "action": "class_text",
           "parameter": {"source": r["source"], "text": r["text"], "text_printed": r["text_printed"],
                         "category": r["category"], "lien": r["lien"], "instrument_type": r["instrument_type"],
                         "issuer_kind": r["issuer_kind"], "under_category": under,
                         "states_no_class": r["states_no_class"] == "true",
                         "unsure_other": r["unsure_other"], "note": r["note"]}}
    if r["valid_from"]:
        out["valid_from"] = r["valid_from"]
    if r["valid_to"]:
        out["valid_to"] = r["valid_to"]
    out["evidence"] = EVIDENCE
    return out


def main():
    check = "--check" in sys.argv
    raw_csv, rows = read_rows()
    ciks = sorted({r["cik"] for r in rows})
    wrapper_ciks = sorted(f[:-5] for f in os.listdir(WRAPPERS) if f.endswith(".json") and f[:-5].isdigit())
    unknown = sorted(set(ciks) - set(wrapper_ciks))
    if unknown:
        raise LoadError(f"class_vocabulary.csv names funds with no wrapper copy: {unknown}")
    changed = False
    pending = []
    for cik in wrapper_ciks:
        path = os.path.join(WRAPPERS, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        new = [entry(r) for r in sorted((r for r in rows if r["cik"] == cik), key=sort_key)]
        # totals T5: the block_layout entries (scripts/totals/layout_rules_to_wrappers.py) stay last, after the class_text ones
        kept = [e for e in wrapper.get("reading_rules", []) if e.get("target") not in ("class_text", "block_layout")]
        last = [e for e in wrapper.get("reading_rules", []) if e.get("target") == "block_layout"]
        wrapper["reading_rules"] = kept + new + last
        flatten(cik, wrapper)  # the loader's own checks on the whole list as it will be written
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        print(cik, f"class_text {len(new)}")
        if text != raw:
            changed = True
            pending.append((path, text))
    csv_text = canonical_csv(rows)
    if csv_text != raw_csv:
        changed = True
        pending.append((CSV_PATH, csv_text))
    if check:
        if changed:
            print("wrappers or the vocabulary CSV would change:", [os.path.basename(p) for p, _ in pending])
            sys.exit(1)
        return
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)


if __name__ == "__main__":
    main()
