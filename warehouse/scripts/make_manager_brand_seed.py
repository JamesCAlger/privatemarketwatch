"""Write warehouse/seeds/manager_brand.csv from CIK_TO_MANAGER_BRAND in pipeline/config.py.

Run with the machine's python from the repository root (it needs the pipeline package):

    python warehouse/scripts/make_manager_brand_seed.py            # write the seed
    python warehouse/scripts/make_manager_brand_seed.py --check    # write nothing; exit 1 if the seed differs

The mapping lives in Python; dbt reads tables. Until the website export reads this file too, the
two copies can drift: rerun this after any change to the mapping. --check compares the rows (cik, brand), not the bytes,
and prints the CIKs that are only in the mapping, only in the seed, or have another brand. It is one of the checks run
before a batch (README.md, "Before a batch").
"""
import csv
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "warehouse" / "seeds" / "manager_brand.csv"


def wanted_rows():
    sys.path.insert(0, str(ROOT))
    from pipeline.config import CIK_TO_MANAGER_BRAND  # the repository's own code, read only; imported here so differences() needs none

    return sorted((str(cik).zfill(10), brand) for cik, brand in CIK_TO_MANAGER_BRAND.items())


def differences(wanted, seed):
    """Lines naming each CIK on which the mapping (wanted) and the seed rows differ."""
    now, had = dict(wanted), dict(seed)
    return ([f"only in the mapping: {k} {now[k]!r}" for k in sorted(set(now) - set(had))]
            + [f"only in the seed: {k} {had[k]!r}" for k in sorted(set(had) - set(now))]
            + [f"brand differs: {k} mapping {now[k]!r} seed {had[k]!r}" for k in sorted(set(now) & set(had)) if now[k] != had[k]])



def main(argv) -> int:
    rows = wanted_rows()
    if "--check" in argv:
        with open(OUT, newline="", encoding="utf-8") as fh:
            seed = [tuple(r) for r in list(csv.reader(fh))[1:]]
        lines = differences(rows, seed)
        print("\n".join(lines) or "manager_brand.csv matches the mapping (%d rows)" % len(rows))
        return 1 if lines else 0
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with open(OUT, "w", newline="", encoding="utf-8") as fh:
        writer = csv.writer(fh)
        writer.writerow(["cik", "manager_brand"])
        writer.writerows(rows)
    print("wrote %d rows to %s" % (len(rows), OUT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
