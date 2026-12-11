"""Text slice I task I5: write the seed seeds/gics_hierarchy.csv (the GICS list the warehouse checks names against) from the
repository's GICS hierarchy file, data/reference/gics_hierarchy.json (the file production's pipeline/gics_mapping.py reads).

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\make_gics_seed.py [--check]

The JSON maps each GICS sub-industry name to {sector, industry_group, industry}. The seed has one row per sub-industry:
sub_industry, industry, industry_group, sector, sorted by sector, industry group, industry and sub-industry; LF line ends. The
script refuses (before writing) an entry without the three keys or with an empty name, and a child with two parents (an
industry under two industry groups, an industry group under two sectors). --check writes nothing and exits 1 when the seed
would change (compared as text, line ends ignored). The JSON is read only; nothing else is read.
"""
import csv
import io
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
SOURCE = os.path.join(os.path.dirname(WAREHOUSE), "data", "reference", "gics_hierarchy.json")
SEED = os.path.join(WAREHOUSE, "seeds", "gics_hierarchy.csv")
COLUMNS = ["sub_industry", "industry", "industry_group", "sector"]


def rows_from(hierarchy):
    """Seed rows from the parsed JSON. Raises ValueError on a bad entry or a child with two parents."""
    if not isinstance(hierarchy, dict) or not hierarchy:
        raise ValueError("gics_hierarchy.json must be a non-empty object")
    rows = []
    for sub, entry in hierarchy.items():
        if not isinstance(entry, dict) or not {"sector", "industry_group", "industry"} <= set(entry):
            raise ValueError(f"entry {sub!r} needs sector, industry_group and industry")
        row = [sub, entry["industry"], entry["industry_group"], entry["sector"]]
        if any(not isinstance(v, str) or not v.strip() or v != v.strip() for v in row):
            raise ValueError(f"entry {sub!r} has an empty name or outer spaces")
        rows.append(row)
    for child, parent in ((1, 2), (2, 3)):
        seen = {}
        for row in rows:
            if seen.setdefault(row[child], row[parent]) != row[parent]:
                raise ValueError(f"{COLUMNS[child]} {row[child]!r} has two parents: {seen[row[child]]!r}, {row[parent]!r}")
    return sorted(rows, key=lambda r: (r[3], r[2], r[1], r[0]))


def seed_text(rows):
    out = io.StringIO()
    w = csv.writer(out, lineterminator="\n")
    w.writerow(COLUMNS)
    w.writerows(rows)
    return out.getvalue()


def main():
    check = "--check" in sys.argv
    with open(SOURCE, encoding="utf-8") as f:
        text = seed_text(rows_from(json.load(f)))
    current = None
    if os.path.exists(SEED):
        with open(SEED, encoding="utf-8") as f:
            current = f.read()
    if check:
        if current != text:
            print("seeds/gics_hierarchy.csv would change")
            sys.exit(1)
        return
    with open(SEED, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    print("wrote", text.count("\n") - 1, "rows to", SEED)


if __name__ == "__main__":
    main()
