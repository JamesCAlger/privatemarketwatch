"""One time (slice 7 Task 3): write filing and context id into the corrections that found their row through production.

Reads the rows int_correction_target found by production_bridge or row_id in the last build. A correction whose bridge names
two contexts has none and is left as it is. Writes the store and the list of old and new ids.

Run on 2026-12-17: it re-keyed 69 corrections (docs/slice7_rekeyed_corrections.csv). The routes it reads are gone from
int_correction_target, so a rerun finds nothing to re-key and writes nothing new.

Run from warehouse/: .venv\\Scripts\\python.exe scripts\\corrections_rekey.py
"""
import csv
import sys
from pathlib import Path

import duckdb

WAREHOUSE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(WAREHOUSE))
from readings_loader import CORRECTION_COLUMNS, cli, content_id, corrections_store  # noqa: E402

CHANGED = ["cik", "old_id", "new_id", "field", "accession", "context_id"]


def rekey(rows, targets):
    left = dict(targets)
    out, changed = [], []
    for row in rows:
        target = left.pop(row["correction_id"], None)
        if target is None:
            out.append(row)
            continue
        accession, context_id = target
        if row["accession"] and row["accession"] != accession:
            raise ValueError(f"{row['correction_id']}: the target is in another filing")
        new = dict(row, accession=accession, context_id=context_id, row_id="")
        new["correction_id"] = content_id(new, CORRECTION_COLUMNS, "correction_id")
        out.append(new)
        changed.append({"cik": row["cik"], "old_id": row["correction_id"], "new_id": new["correction_id"],
                        "field": row["field"], "accession": accession, "context_id": context_id})
    if left:
        raise ValueError(f"{len(left)} targets are not in the store, first {sorted(left)[0]}")
    return out, changed


def main():
    con = duckdb.connect(str(WAREHOUSE / "target" / "warehouse.duckdb"), read_only=True)
    found = con.execute("""select correction_id, accession, context_id from main.int_correction_target
                           where key_resolution in ('production_bridge', 'row_id') and context_id is not null""").fetchall()
    con.close()
    if not found:
        print("nothing to re-key: no correction finds its row through production")
        return 0
    targets = {c: (a, x) for c, a, x in found}
    if len(targets) != len(found):
        raise SystemExit("a correction has two targets")
    folder = WAREHOUSE / "corrections"
    ciks = cli.load_scope(WAREHOUSE.parent / cli.SCOPE_FILE)
    rows, _, _ = corrections_store.read_store(folder, ciks)
    rows, changed = rekey(rows, targets)
    for cik in ciks:
        corrections_store.write_fund(folder / f"{cik}.csv", [r for r in rows if r["cik"] == cik])
    with open(WAREHOUSE / "docs" / "slice7_rekeyed_corrections.csv", "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, CHANGED, lineterminator="\n")
        w.writeheader()
        w.writerows(sorted(changed, key=lambda r: (r["cik"], r["old_id"])))
    print(f"re-keyed {len(changed)} corrections")
    return 0


if __name__ == "__main__":
    sys.exit(main())
