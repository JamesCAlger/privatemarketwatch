"""Copy production's corrections into warehouse/corrections/ once, or report what production changed since.

  copy   reads production's two row stores and two agent stores with the old readers and writes the store. Refuses to
         overwrite: after the copy the store is the warehouse's own, edited here.
  freeze writes _copied_ids.txt (the frozen list of copied ids that the loader requires) from the store as it is. Used once
         for the real store and the CI fixture store; after that the list changes only with a change to its pinned hash.
  check  reads production again and compares the correction ids with those recorded at the copy. It reports; it takes
         nothing over. Exit 1 when production changed.

Run from the repository root: warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\corrections_copy.py copy|check
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from readings_loader import agent_stores, cli, corrections_store, row_stores  # noqa: E402

IDS_FILE = "_production_ids.txt"
OVERRIDES = Path("data/overrides")


def read_production(overrides, ciks):
    corrections, rules = [], []
    for name in ("row_corrections", "row_corrections_by_context"):
        corrections += row_stores.read_row_corrections(Path(overrides) / f"{name}.csv", name, ciks)
    for name in (agent_stores.B2_STORE, agent_stores.RULES_STORE):
        c, r, _, _ = agent_stores.read_agent_store(name, Path(overrides) / name, ciks)
        corrections += c
        rules += r
    return corrections, rules


def id_lines(corrections, rules):
    return sorted([f"{r['cik']} correction {r['correction_id']}" for r in corrections]
                  + [f"{r['cik']} rule {r['rule_row_id']}" for r in rules])


def copy(overrides, folder, ciks):
    folder = Path(folder)
    if folder.exists() and any(folder.iterdir()):
        raise SystemExit(f"{folder} is not empty: the copy was already taken")
    folder.mkdir(parents=True, exist_ok=True)
    corrections, rules = read_production(overrides, ciks)
    for cik in ciks:
        corrections_store.write_fund(folder / f"{cik}.csv", [r for r in corrections if r["cik"] == cik])
    corrections_store.write_rules(folder / corrections_store.RULES_FILE, rules)
    lines = id_lines(corrections, rules)
    corrections_store.write_copied_ids(folder, ciks)
    (folder / IDS_FILE).write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    got_corrections, got_rules, _ = corrections_store.read_store(folder, ciks)
    if id_lines(got_corrections, got_rules) != lines:
        raise SystemExit("the store does not give production's ids back: do not use this copy")
    print(f"copied {len(corrections)} corrections and {len(rules)} rules")
    return 0


def freeze(overrides, folder, ciks):
    corrections_store.write_copied_ids(folder, ciks)
    text = (Path(folder) / corrections_store.COPIED_FILE).read_text(encoding="utf-8")
    print(f"wrote {corrections_store.COPIED_FILE}: {len(text.split())} ids")
    return 0


def check(overrides, folder, ciks):
    before = set((Path(folder) / IDS_FILE).read_text(encoding="utf-8").split("\n")) - {""}
    now = set(id_lines(*read_production(overrides, ciks)))
    for line in sorted(now - before):
        print("new in production: " + line)
    for line in sorted(before - now):
        print("gone from production: " + line)
    print(f"production corrections since the copy: {len(now - before)} new, {len(before - now)} gone")
    return 1 if now != before else 0


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("command", choices=("copy", "freeze", "check"))
    p.add_argument("--overrides", default=str(OVERRIDES))
    p.add_argument("--store", default="warehouse/corrections")
    p.add_argument("--scope-file", default=str(cli.SCOPE_FILE))
    args = p.parse_args(argv)
    return {"copy": copy, "freeze": freeze, "check": check}[args.command](args.overrides, args.store, cli.load_scope(args.scope_file))


if __name__ == "__main__":
    sys.exit(main())
