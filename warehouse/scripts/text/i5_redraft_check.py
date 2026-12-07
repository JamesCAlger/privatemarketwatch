"""Text slice I task I5 (kept in task I5b fix round 1, from I5 review B3): re-draft every fund and text key from scratch with
scripts/text/i5_draft_gics_rules.py (functions draft_key and rule_row) and compare with the stored rule file
scripts/text/industry_gics_rules.json. The drafting script itself keeps every stored key byte for byte and drafts only new keys,
so running it cannot show whether a change to its gate would change a stored row; this check can.

Usage (from warehouse/, after a build that made int_industry_read, when no dbt process runs):
  .venv\\Scripts\\python.exe scripts\\text\\i5_redraft_check.py target\\warehouse.duckdb

Reads, read only: the database (scripts/text/q_i5_2_draft_texts.sql through the drafting script's read_texts: at most 5000
texts, 120-second timeout), production's label cache and the GICS seed (as the drafting script does). Writes nothing. Prints
every key with several spellings, every stored row that would now differ or be refused, every key that would now be drafted,
and a summary line. Exit code 1 when any stored row differs, is refused, or a new row would be drafted.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import i5_draft_gics_rules as draft  # noqa: E402


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: i5_redraft_check.py <database.duckdb>")
    by_sub, names = draft.read_hierarchy()
    cache = draft.read_cache()
    groups = {}
    for cik, text, positions, first in draft.read_texts(os.path.abspath(sys.argv[1])):
        g = groups.setdefault((cik, draft.page_key(text)), {"spellings": [], "first": first})
        g["spellings"].append((text, positions))
        g["first"] = min(g["first"], first)
    with open(draft.GICS_RULES_PATH, encoding="utf-8") as f:
        stored = {(r["cik"], r["parameter"]["industry_key"]): r for r in json.load(f)}
    same = differ = new = multi = 0
    for (cik, key), g in sorted(groups.items()):
        spellings = sorted(g["spellings"], key=lambda s: (-s[1], s[0]))
        if len(spellings) > 1:
            multi += 1
            print("several spellings:", cik, key, spellings)
        proposal, reason = draft.draft_key(spellings, cache, by_sub, names)
        row = draft.rule_row(cik, g["first"], proposal) if proposal else None
        old = stored.get((cik, key))
        if old is None and row is None:
            continue
        if old is None:
            new += 1
            print("NEW:", cik, key, reason)
        elif row is None:
            differ += 1
            print("REFUSED NOW:", cik, key, reason)
        elif draft.canonical(row) == draft.canonical(old):
            same += 1
        else:
            differ += 1
            print("DIFFERS:", cik, key, draft.canonical(row), draft.canonical(old))
    print(f"keys {len(groups)}; several spellings {multi}; stored rows re-drafted identical {same}; differ {differ}; new {new}")
    return 1 if differ or new else 0


if __name__ == "__main__":
    sys.exit(main())
