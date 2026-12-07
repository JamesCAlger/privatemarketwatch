"""Writes the industry rules (text slice I task I1) from the industry rule file into each fund's wrapper copy.

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\industry_rules_to_wrappers.py [--check]

The rules live in ONE tracked file, scripts/text/industry_rules.json: a list of objects {cik, kind, valid_from, valid_to,
parameter}. kind is industry_heading or industry_member. valid_from is YYYY-MM-DD (required: the first quarter the rule was
written from); valid_to is YYYY-MM-DD or "" (open: assumed to hold until a filing shows otherwise). parameter is the kind's
parameter (readings_loader/wrappers.py `_industry_heading`, `_industry_member`). Written from the measurements of task I0 and
I1 (scripts/text/q_i0_*.sql, q_i1_1_industry_level_keys.sql, q_i1_2_member_heading_pairs.sql); no page was read by a person.

Each rule becomes one `reading_rules` entry {target: kind, action: kind, parameter, valid_from, valid_to, evidence}. This
script replaces every entry whose target is industry_heading or industry_member and keeps every other entry where it is. The
industry entries go before the first class_text or block_layout entry (or at the end when there is none), so the class and
layout generators, which keep their own entries last, leave them in place. They are sorted by kind, member, valid_from and
parameter. Each wrapper is run through the loader's own checks before anything is written. The rule file is rewritten in its
canonical form (sorted the same way, by cik first; two-space indent; LF). Output is deterministic; --check writes nothing
and exits 1 if a wrapper or the rule file would change. The wrapper's own escaping and line endings are kept. Rule ids are
computed by the loader on load, as for every other kind.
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
RULES_PATH = os.path.join(HERE, "industry_rules.json")
KEYS = {"cik", "kind", "valid_from", "valid_to", "parameter"}
KINDS = ("industry_heading", "industry_member")
LATER = ("class_text", "block_layout")
EVIDENCE = ("Text slice I task I1 industry rule (warehouse/scripts/text/industry_rules.json). Written from query output "
            "(scripts/text/q_i0_10, q_i0_13, q_i1_1, q_i1_2; baseline_text_industry_2026-12-02.md); no page was read by a "
            "person. Not accepted by a check: whether a heading is an industry is the owner's to confirm "
            "(docs/i1_industry_headings.csv).")


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


def read_rules(path=RULES_PATH):
    """(raw text, rules) of the rule file, shape-checked. Raises LoadError."""
    with open(path, encoding="utf-8", newline="") as fh:
        raw = fh.read()
    rules = json.loads(raw)
    if not isinstance(rules, list):
        raise LoadError("industry_rules.json must be a list")
    for n, r in enumerate(rules):
        if not isinstance(r, dict) or set(r) != KEYS or not isinstance(r["parameter"], dict):
            raise LoadError(f"industry_rules.json item {n}: must be an object with exactly {sorted(KEYS)}")
        if r["kind"] not in KINDS:
            raise LoadError(f"industry_rules.json item {n}: kind must be one of {', '.join(KINDS)}")
    return raw, rules


def sort_key(r):
    return (r["cik"], r["kind"], str(r["parameter"].get("member", "")), r["valid_from"], canonical(r["parameter"]))


def canonical_file(rules):
    return json.dumps(sorted(rules, key=sort_key), indent=2, sort_keys=True, ensure_ascii=True) + "\n"


def entry(r):
    """One wrapper entry from one rule."""
    # the parameter's keys sorted, so the wrapper text does not depend on the key order of the rule file
    out = {"target": r["kind"], "action": r["kind"], "parameter": json.loads(canonical(r["parameter"]))}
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
        raise LoadError(f"industry_rules.json names funds with no wrapper copy: {unknown}")
    changed = False
    pending = []
    for cik in wrapper_ciks:
        path = os.path.join(WRAPPERS, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        new = [entry(r) for r in sorted((r for r in rules if r["cik"] == cik), key=sort_key)]
        kept = [e for e in wrapper.get("reading_rules", []) if e.get("target") not in KINDS]
        at = next((i for i, e in enumerate(kept) if e.get("target") in LATER), len(kept))
        if kept or new:
            wrapper["reading_rules"] = kept[:at] + new + kept[at:]
        flatten(cik, wrapper)  # the loader's own checks on the whole list as it will be written
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        counts = {k: sum(1 for e in new if e["target"] == k) for k in KINDS}
        print(cik, " ".join(f"{k} {v}" for k, v in counts.items()))
        if text != raw:
            changed = True
            pending.append((path, text))
    rules_text = canonical_file(rules)
    if rules_text != raw_rules:
        changed = True
        pending.append((RULES_PATH, rules_text))
    if check:
        if changed:
            print("wrappers or the industry rule file would change:", [os.path.basename(p) for p, _ in pending])
            sys.exit(1)
        return
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)


if __name__ == "__main__":
    main()
