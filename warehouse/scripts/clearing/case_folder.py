"""The investigating agent's case folder for one finding (slice 7 Part 2, spec 6.1), built by plain code from the fund's baseline
build database. The folder holds the finding, its rows, the printed text and tags of those rows, the draw of rows C3 will check,
and the empty form; nothing else (no other fund, no earlier attempt, no gate output, no test answer, no judge answer).

    build(baseline_db, finding_id, out_dir, *, batch_id, settings) -> Path

Files written (the whole folder; later tasks depend on these names):
    finding.json      finding_id, check, cik, report_date, summary, field, reason_or_group, kind
    rows.csv          accession, context_id, report_date, then every other column of the fund's observation row
    value_before.csv  accession, context_id, field, value_before  (field = correction_field name). Only values that are known: a
                      position whose value before cannot be known has no line (never a made-up '(empty)').
    page.json         "<accession>|<context_id>" -> facts.row_page
    tags.json         "<accession>|<context_id>" -> {"tags": facts.row_tags, "field_read": facts.field_read}
    rows_to_read.csv  accession, context_id, report_date  (C3's draw)
    form.json         the empty fix package (package.template once Task 7's module exists)
    README.txt        what each file is, and that `request` is the only way to more material
A finding with no position rows (block layouts, fund-level checks) still gets the folder: the row files hold their header only.
JSON files are ASCII (non-ASCII text escaped); the CSV files are UTF-8, because they copy printed text exactly.
"""
from __future__ import annotations

import csv
import hashlib
import importlib.util
import json
import os
import random
import shutil
from pathlib import Path

from . import WAREHOUSE, facts

REPO = WAREHOUSE.parent
KEY_COLUMNS = ("accession", "context_id", "report_date")
FILES = ("finding.json", "rows.csv", "value_before.csv", "page.json", "tags.json", "rows_to_read.csv", "form.json", "README.txt")
FINDING_KEYS = ("finding_id", "check", "cik", "report_date", "summary", "field", "reason_or_group", "kind")

# Encoding (ruling, Task 6 fix round 1): the three CSV files (rows.csv, value_before.csv, rows_to_read.csv) are written UTF-8, not
# ASCII. They copy printed text from filings (non-ASCII in 314 observation rows, 69,584 document rows and 3,415 footnotes of the
# 2026-12-18 build), and the agent must quote or match that text byte for byte; escaping it would change it. Every other file of the
# folder is ASCII (JSON escapes non-ASCII as \uXXXX, which a JSON reader turns back into the same text).
CSV_ENCODING = "utf-8"


def _inside(path: Path, root: Path) -> bool:
    a, b = os.path.normcase(os.path.realpath(path)), os.path.normcase(os.path.realpath(root))
    try:
        return os.path.commonpath([a, b]) == b
    except ValueError:  # another drive
        return False


def draw(rows: list[dict], fair_values: dict, batch_id: str, finding_id: str, settings: dict) -> list[dict]:
    """C3's draw. rows: finding rows (accession, context_id, report_date); fair_values: (accession, context_id) -> fair value.
    All rows when there are at most settings["c3_read_all_up_to"]; else the settings["c3_largest"] largest by fair value at the
    latest report date (a row with no fair value counts as the smallest; ties by key), plus settings["c3_random"] drawn from the
    rest with random.Random(int(sha256(batch_id|finding_id)[:16], 16)). Sorted by (accession, context_id)."""
    ordered = sorted(rows, key=lambda r: (r["accession"], r["context_id"]))
    if len(ordered) <= settings["c3_read_all_up_to"]:
        return ordered
    latest = max(r["report_date"] for r in ordered)

    def fair(r):
        v = fair_values.get((r["accession"], r["context_id"]))
        return float("-inf") if v is None else float(v)

    at_latest = sorted((r for r in ordered if r["report_date"] == latest), key=lambda r: (-fair(r), r["accession"], r["context_id"]))
    largest = at_latest[:settings["c3_largest"]]
    taken = {(r["accession"], r["context_id"]) for r in largest}
    rest = [r for r in ordered if (r["accession"], r["context_id"]) not in taken]
    seed = int(hashlib.sha256(f"{batch_id}|{finding_id}".encode("utf-8")).hexdigest()[:16], 16)
    picked = random.Random(seed).sample(rest, min(settings["c3_random"], len(rest)))
    return sorted(largest + picked, key=lambda r: (r["accession"], r["context_id"]))


def _form(finding_id: str) -> dict:
    """The empty fix package: package.template (Task 7). Until that module exists, the version 1 form of the plan with nothing
    filled in. An import error inside an existing package module is raised, not hidden."""
    if importlib.util.find_spec(__package__ + ".package") is None:
        return {"form_version": 1, "finding_id": finding_id, "outcome": None, "fix": None, "close": None, "notes": ""}
    from . import package
    return package.template(finding_id)


def _readme(finding_id: str, n_keys: int, n_no_before: int, n_unobserved: int) -> str:
    """n_keys: the finding's positions; n_no_before: those with no line in value_before.csv; n_unobserved: those of them that are
    not among the fund's observation rows (rows.csv shows only their keys)."""
    text = (
        "Case folder for finding %s. finding.json: the finding. rows.csv: its position rows from the fund's baseline build, one "
        "line each, with every column of the observation. value_before.csv: the value a warehouse correction would replace, per "
        "row and field, written as a fix line's old value must be ('(empty)' where nothing is read); a row or field with no line "
        "has no known value before and cannot be corrected by a warehouse correction yet. page.json: the printed row of each "
        "position, its headings and footnotes. tags.json: the filed tags of each row and how each field was read. "
        "rows_to_read.csv: the rows you must read in the filing. form.json: the empty fix package; write your answer to "
        "package.json in this folder, the only file you may write. Read only inside this folder. `request` is the only way to "
        "more material: more rows of a filing of this fund, text of its filings, or its other rows in the baseline build."
        " The three .csv files are UTF-8 (printed text is copied exactly); the .json files are ASCII with \\uXXXX escapes."
        % finding_id)
    if n_keys == 0:
        text += (" This finding has no position rows: rows.csv, value_before.csv and rows_to_read.csv hold their header only, and "
                 "page.json and tags.json are empty.")
    elif n_no_before:
        text += (" %d of the %d positions of this finding have no line in value_before.csv, so none of their fields can be set "
                 "by a warehouse correction" % (n_no_before, n_keys))
        if n_unobserved:
            text += ("; %d of those are not among the fund's observation rows, and rows.csv shows only their keys"
                     % n_unobserved)
        text += (". The value before is stated only for published positions; an empty value_before.csv is not a sign that "
                 "nothing was read, and a fix for these positions cannot be a correction line.")
    return text + "\n"


def _write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, indent=1, default=str) + "\n", encoding="ascii")


def _write_csv(path: Path, columns: list[str], rows: list[dict]) -> None:
    with open(path, "w", newline="", encoding=CSV_ENCODING) as fh:
        w = csv.DictWriter(fh, fieldnames=columns, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def build(baseline_db, finding_id, out_dir, *, batch_id, settings) -> Path:
    """Writes the case folder of finding_id into out_dir and returns it. out_dir must not exist and must lie outside the repository.
    The folder is written under a temporary name beside it and renamed when complete, so a failure leaves no half folder."""
    out = Path(out_dir)
    if _inside(out, REPO):
        raise ValueError(f"case folder {out} must be outside the repository {REPO}")
    if out.exists():
        raise ValueError(f"case folder {out} already exists")
    con = facts.open_db(baseline_db)
    try:
        f = facts.finding(con, finding_id)
        if f is None:
            raise ValueError(f"no such finding: {finding_id}")
        rows = facts.finding_rows(con, finding_id)
        keys = sorted({(r["accession"], r["context_id"]) for r in rows})
        columns = facts.observation_columns(con)
        observed = {(o["accession"], o["context_id"]): o for o in facts.observation_full(con, f["cik"], keys)}
        pages = facts.rows_page(con, keys)
        tags = facts.rows_tags(con, keys)
        reads = facts.rows_field_read(con, keys)
        known = facts.rows_value_before(con, keys)
    finally:
        con.close()

    merged = []
    for r in rows:
        line = dict(r)
        line.update({k: v for k, v in observed.get((r["accession"], r["context_id"]), {}).items() if k not in KEY_COLUMNS})
        merged.append(line)
    before = [{"accession": a, "context_id": c, "field": fld, "value_before": v}
              for a, c in keys for fld, v in sorted(known[(a, c)].items())]
    drawn = draw(rows, {k: o.get("fair_value") for k, o in observed.items()}, batch_id, finding_id, settings)

    temp = out.with_name(out.name + ".partial")
    if temp.exists():
        raise ValueError(f"{temp} exists: an earlier build of this case folder failed; remove it first")
    temp.mkdir(parents=True)
    try:
        _write_json(temp / "finding.json", {k: f.get(k) for k in FINDING_KEYS})
        _write_csv(temp / "rows.csv", list(KEY_COLUMNS) + [c for c in columns if c not in KEY_COLUMNS], merged)
        _write_csv(temp / "value_before.csv", ["accession", "context_id", "field", "value_before"], before)
        _write_json(temp / "page.json", {f"{a}|{c}": pages[(a, c)] for a, c in keys})
        _write_json(temp / "tags.json", {f"{a}|{c}": {"tags": tags[(a, c)], "field_read": reads[(a, c)]} for a, c in keys})
        _write_csv(temp / "rows_to_read.csv", list(KEY_COLUMNS), drawn)
        _write_json(temp / "form.json", _form(finding_id))
        no_before = [k for k in keys if not known[k]]
        readme = _readme(finding_id, len(keys), len(no_before), sum(1 for k in no_before if k not in observed))
        (temp / "README.txt").write_text(readme, encoding="ascii")
        temp.rename(out)
    except BaseException:
        shutil.rmtree(temp, ignore_errors=True)
        raise
    return out
