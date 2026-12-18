"""The warehouse's own corrections, warehouse/corrections/ (slice 7 spec section 4; owner decision 2026-12-17).

One file per fund, <cik>.csv: one field of one row in one filing per line, every column of CORRECTION_COLUMNS except
correction_id, which is computed from the others. _rules.csv: the row-selecting rules copied for the record; no model
applies them. A scope fund with no corrections still has a file with the header alone.
"""
import csv
from pathlib import Path

from . import CORRECTION_COLUMNS, CORRECTION_RULE_COLUMNS, LoadError, content_id
from .store import text_sha256

COLUMNS = [c for c in CORRECTION_COLUMNS if c != "correction_id"]
RULE_COLUMNS = [c for c in CORRECTION_RULE_COLUMNS if c != "rule_row_id"]
RULES_FILE = "_rules.csv"
# The ids of the rows copied from production, frozen at the copy (slice 7 final fix wave). A row whose store is not "warehouse" loads
# only if its id is listed. The id is computed here from the cells, so an added row and an edited row both fail. A removed row loads;
# the drift view reports it.
COPIED_FILE = "_copied_ids.txt"
# A new (warehouse) correction states the value it replaces: expected_value, which the build compares with the warehouse's reading before
# any correction ('(empty)' where nothing is read). At step reading_input that is the warehouse's reading of the rate, the value
# the corrections application model shows as value_before, so expected_value is written the way that model shows it. A cell of spaces is empty.
NEW_REQUIRED = ("context_id", "expected_value", "evidence", "reason", "author", "date_added")


def _write(path, columns, rows):
    for row in rows:
        bad = [c for c in columns if not isinstance(row[c], str)]
        if bad:
            raise LoadError(f"{Path(path).name}: {', '.join(bad)} is not text")
    with open(path, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, columns, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(sorted(rows, key=lambda r: tuple(r[c] for c in columns)))


def write_fund(path, rows):
    _write(path, COLUMNS, rows)


def write_rules(path, rows):
    _write(path, RULE_COLUMNS, rows)


def _read(path, columns, all_columns, id_column):
    with open(path, encoding="utf-8", newline="") as fh:
        reader = csv.DictReader(fh)
        if reader.fieldnames != columns:
            raise LoadError(f"{path.name}: the columns are not the store's")
        rows = list(reader)
    for line, row in enumerate(rows, start=2):
        if None in row or None in row.values():
            raise LoadError(f"{path.name} row {line}: wrong number of cells")
        row[id_column] = content_id(row, all_columns, id_column)
    return [{c: r[c] for c in all_columns} for r in rows]


def copied_ids_text(folder, ciks):
    """The text of the frozen list for the store as it is now: the sorted id of every row whose store is not warehouse."""
    ids = []
    for cik in sorted(ciks):
        ids += [r["correction_id"] for r in _read(Path(folder) / f"{cik}.csv", COLUMNS, CORRECTION_COLUMNS, "correction_id")
                if r["store"] != "warehouse"]
    return "".join(f"{i}\n" for i in sorted(ids))


def write_copied_ids(folder, ciks):
    (Path(folder) / COPIED_FILE).write_text(copied_ids_text(folder, ciks), encoding="utf-8", newline="\n")


def _read_copied(folder):
    path = folder / COPIED_FILE
    if not path.exists():
        return None
    return set(path.read_text(encoding="utf-8").split())


def read_store(folder, ciks):
    """(corrections, rules, text hash by file name) of the scope funds."""
    folder = Path(folder)
    copied = _read_copied(folder)
    corrections, rules, hashes = [], [], {}
    for cik in sorted(ciks):
        path = folder / f"{cik}.csv"
        if not path.exists():
            raise LoadError(f"no corrections file for {cik} at {path.as_posix()}")
        hashes[path.name] = text_sha256(path)
        for line, row in enumerate(_read(path, COLUMNS, CORRECTION_COLUMNS, "correction_id"), start=2):
            if row["cik"] != cik:
                raise LoadError(f"{path.name} row {line}: another fund, {row['cik']}")
            if not row["field"] or not row["accession"] or not (row["context_id"] or row["identifier"]) or row["row_id"]:
                raise LoadError(f"{path.name} row {line}: empty field, or no filing and row of its own")
            if row["store"] != "warehouse" and (copied is None or row["correction_id"] not in copied):
                why = "there is no " + COPIED_FILE if copied is None else "its id is not in " + COPIED_FILE
                raise LoadError(f"{path.name} row {line}: id {row['correction_id']} is not a warehouse correction and {why}")
            if row["store"] == "warehouse":
                empty = [c for c in NEW_REQUIRED if not row[c].strip()]
                if empty or row["kind"] != "value":
                    raise LoadError(f"{path.name} row {line}: a new correction needs {', '.join(empty) or 'kind value'}")
            corrections.append(row)
    path = folder / RULES_FILE
    if path.exists():
        hashes[path.name] = text_sha256(path)
        rules = [r for r in _read(path, RULE_COLUMNS, CORRECTION_RULE_COLUMNS, "rule_row_id") if r["cik"] in set(ciks)]
    return corrections, rules, hashes
