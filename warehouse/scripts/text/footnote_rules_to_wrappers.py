r"""Writes the footnote_status rules (text slice F task F2e) from scripts/text/footnote_rules.json into each fund's wrapper copy.

Usage (from warehouse/):  .venv\Scripts\python.exe scripts\text\footnote_rules_to_wrappers.py [--check]

The rule file is a list of {cik, kind, valid_from, valid_to, parameter}, kind footnote_status, written by
scripts/text/f2_draft_footnote_rules.py from the owner sheet; never edited by hand. Each rule becomes one `reading_rules`
entry {target, action, parameter, valid_from, valid_to, evidence}. This script replaces every footnote_status entry of a
wrapper and keeps every other entry where it is; the footnote entries go before the first industry, class_text or block_layout
entry (or at the end; the generators of those kinds keep theirs after), sorted by family key and valid_from. Each wrapper is run through the loader's
own checks before anything is written. Output is deterministic; --check writes nothing and exits 1 if a wrapper would change.
The wrapper's own escaping and line endings are kept. Rule ids are computed by the loader on load.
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
RULES_PATH = os.path.join(HERE, "footnote_rules.json")
KEYS = {"cik", "kind", "valid_from", "valid_to", "parameter"}
KIND = "footnote_status"
LATER = ("industry_heading", "industry_member", "industry_gics", "class_text", "block_layout")
EVIDENCE = {
    "sonnet_two_runs_agree": (
        "Text slice F task F2 footnote rule (warehouse/scripts/text/footnote_rules.json). Drafted from the footnote text alone "
        "by claude-sonnet-5-5: each status question asked twice with the options reversed and answered alike "
        "(docs/f2_family_sheet.csv; question and model test in docs/baseline_text_footnote_model_full_2026-12-10.md). Untested: "
        "no person has read it. The owner accepts or changes it on the sheet."),
    "owner_ruled": (
        "Text slice F task F2 footnote rule (warehouse/scripts/text/footnote_rules.json), ruled by the owner on "
        "docs/f2_family_sheet.csv (the rule's note gives the ruling). Not checked by anything else."),
}


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"))


def read_rules():
    with open(RULES_PATH, encoding="utf-8", newline="") as fh:
        rules = json.load(fh)
    if not isinstance(rules, list):
        raise LoadError("footnote_rules.json must be a list")
    for n, r in enumerate(rules):
        if not isinstance(r, dict) or set(r) != KEYS or not isinstance(r["parameter"], dict) or r["kind"] != KIND:
            raise LoadError(f"footnote_rules.json item {n}: must be a {KIND} object with exactly {sorted(KEYS)}")
    return rules


def sort_key(r):
    return (r["cik"], r["parameter"].get("family_key", ""), r["valid_from"], canonical(r["parameter"]))


def entry(r):
    out = {"target": KIND, "action": KIND, "parameter": json.loads(canonical(r["parameter"]))}
    if r["valid_from"]:
        out["valid_from"] = r["valid_from"]
    if r["valid_to"]:
        out["valid_to"] = r["valid_to"]
    out["evidence"] = EVIDENCE[r["parameter"].get("draft_source", "sonnet_two_runs_agree")]
    return out


def main():
    check = "--check" in sys.argv
    rules = read_rules()
    wrapper_ciks = sorted(f[:-5] for f in os.listdir(WRAPPERS) if f.endswith(".json") and f[:-5].isdigit())
    unknown = sorted({r["cik"] for r in rules} - set(wrapper_ciks))
    if unknown:
        raise LoadError(f"footnote_rules.json names funds with no wrapper copy: {unknown}")
    pending = []
    for cik in wrapper_ciks:
        path = os.path.join(WRAPPERS, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        new = [entry(r) for r in sorted((r for r in rules if r["cik"] == cik), key=sort_key)]
        kept = [e for e in wrapper.get("reading_rules", []) if e.get("target") != KIND]
        at = next((i for i, e in enumerate(kept) if e.get("target") in LATER), len(kept))
        if kept or new:
            wrapper["reading_rules"] = kept[:at] + new + kept[at:]
        flatten(cik, wrapper)  # the loader's own checks on the whole list as it will be written
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        print(cik, KIND, len(new))
        if text != raw:
            pending.append((path, text))
    if check:
        if pending:
            print("wrappers would change:", [os.path.basename(p) for p, _ in pending])
            sys.exit(1)
        return
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)


if __name__ == "__main__":
    main()
