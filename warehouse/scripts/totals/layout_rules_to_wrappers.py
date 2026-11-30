"""Writes the block_layout rules (totals slice task T5) from the layout rule file into each fund's wrapper copy.

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\totals\\layout_rules_to_wrappers.py [--check]

The rules live in ONE tracked file, scripts/totals/layout_rules.json: a list of objects {cik, valid_from, valid_to,
parameter}. valid_from and valid_to are YYYY-MM-DD or "" (open: the rule is assumed to hold in every quarter until a filing
shows otherwise). parameter is the block_layout parameter (readings_loader/wrappers.py `_block_layout`: layout, fitted_from,
note and the layout's own keys). Every rule is written from the FITTED filings of warehouse/scripts/totals/holdout_2026-11-30.csv
only and names them in fitted_from.

Each rule becomes one `reading_rules` entry {target: block_layout, action: block_layout, parameter, valid_from, valid_to,
evidence}. This script replaces every entry whose target is block_layout and keeps every other entry where it is; the
block_layout entries go at the end, sorted by layout and parameter. Each wrapper is run through the loader's own checks before
anything is written. The rule file is rewritten in its canonical form (sorted by cik, layout, parameter; two-space indent; LF).
Output is deterministic; --check writes nothing and exits 1 if a wrapper or the rule file would change. The wrapper's own
escaping and line endings are kept. Rule ids are computed by the loader on load, as for every other kind.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, WAREHOUSE)

from readings_loader import LoadError  # noqa: E402
from readings_loader.wrappers import flatten  # noqa: E402

WRAPPERS = os.path.join(WAREHOUSE, "wrappers")
RULES_PATH = os.path.join(HERE, "layout_rules.json")
KEYS = {"cik", "valid_from", "valid_to", "parameter"}
EVIDENCE = ("Totals slice T5 layout rule (warehouse/scripts/totals/layout_rules.json). Written from the fitted filings named "
            "in fitted_from only (warehouse/scripts/totals/holdout_2026-11-30.csv), from the printed headings and total rows "
            "as query output; no page was read by a person. Accepted only by the T5 acceptance run on filings it was not "
            "written from.")


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


def read_rules(path=RULES_PATH):
    """(raw text, rules) of the rule file, shape-checked. Raises LoadError."""
    with open(path, encoding="utf-8", newline="") as fh:
        raw = fh.read()
    rules = json.loads(raw)
    if not isinstance(rules, list):
        raise LoadError("layout_rules.json must be a list")
    for n, r in enumerate(rules):
        if not isinstance(r, dict) or set(r) != KEYS or not isinstance(r["parameter"], dict):
            raise LoadError(f"layout_rules.json item {n}: must be an object with exactly {sorted(KEYS)}")
    return raw, rules


def sort_key(r):
    return (r["cik"], r["parameter"].get("layout", ""), canonical(r["parameter"]), r["valid_from"])


def canonical_file(rules):
    return json.dumps(sorted(rules, key=sort_key), indent=2, sort_keys=True, ensure_ascii=True) + "\n"


def entry(r):
    """One wrapper entry from one rule."""
    # the parameter's keys sorted, so the wrapper text does not depend on the key order of the rule file
    out = {"target": "block_layout", "action": "block_layout", "parameter": json.loads(canonical(r["parameter"]))}
    if r["valid_from"]:
        out["valid_from"] = r["valid_from"]
    if r["valid_to"]:
        out["valid_to"] = r["valid_to"]
    out["evidence"] = EVIDENCE
    return out


def main():
    check = "--check" in sys.argv
    raw_rules, rules = read_rules()
    wrapper_ciks = sorted(f[:-5] for f in os.listdir(WRAPPERS) if f.endswith(".json") and f[:-5].isdigit())
    unknown = sorted({r["cik"] for r in rules} - set(wrapper_ciks))
    if unknown:
        raise LoadError(f"layout_rules.json names funds with no wrapper copy: {unknown}")
    changed = False
    pending = []
    for cik in wrapper_ciks:
        path = os.path.join(WRAPPERS, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        new = [entry(r) for r in sorted((r for r in rules if r["cik"] == cik), key=sort_key)]
        kept = [e for e in wrapper.get("reading_rules", []) if e.get("target") != "block_layout"]
        wrapper["reading_rules"] = kept + new
        flatten(cik, wrapper)  # the loader's own checks on the whole list as it will be written
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        print(cik, f"block_layout {len(new)}")
        if text != raw:
            changed = True
            pending.append((path, text))
    rules_text = canonical_file(rules)
    if rules_text != raw_rules:
        changed = True
        pending.append((RULES_PATH, rules_text))
    if check:
        if changed:
            print("wrappers or the layout rule file would change:", [os.path.basename(p) for p, _ in pending])
            sys.exit(1)
        return
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)


if __name__ == "__main__":
    main()
