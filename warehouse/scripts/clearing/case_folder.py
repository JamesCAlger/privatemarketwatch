"""The investigating agent's case folder for one finding (slice 7 Part 2, spec 6.1), built by plain code from the fund's baseline
build database. The folder holds the finding, its rows, the printed text and tags of those rows, the draw of rows C3 will check,
and the empty form; nothing else (no other fund, no earlier attempt, no gate output, no test answer, no judge answer).

    build(baseline_db, finding_id, out_dir, *, batch_id, settings) -> Path

Files written (the whole folder; later tasks depend on these names):
    finding.json      finding_id, check, cik, report_date, summary, field, reason_or_group, kind
    rows.csv          accession, context_id, report_date, then every other column of the observation row (facts.observation_full)
    value_before.csv  accession, context_id, field, value_before  (field = correction_field name)
    page.json         "<accession>|<context_id>" -> facts.row_page
    tags.json         "<accession>|<context_id>" -> {"tags": facts.row_tags, "field_read": facts.field_read}
    rows_to_read.csv  accession, context_id, report_date  (C3's draw)
    form.json         the empty fix package
    README.txt        what each file is, and that `request` is the only way to more material
"""
from __future__ import annotations

import csv
import hashlib
import json
import os
import random
from pathlib import Path

from . import WAREHOUSE, facts

REPO = WAREHOUSE.parent
KEY_COLUMNS = ("accession", "context_id", "report_date")
NO_VALUE_BEFORE = "(no value before: this position cannot be corrected by a warehouse correction yet)"
FILES = ("finding.json", "rows.csv", "value_before.csv", "page.json", "tags.json", "rows_to_read.csv", "form.json", "README.txt")


def _inside(path: Path, root: Path) -> bool:
    a, b = os.path.normcase(os.path.realpath(path)), os.path.normcase(os.path.realpath(root))
    try:
        return os.path.commonpath([a, b]) == b
    except ValueError:  # another drive
        return False


def draw(rows: list[dict], fair_values: dict, batch_id: str, finding_id: str, settings: dict) -> list[dict]:
    """C3's draw. rows: finding rows (accession, context_id, report_date); fair_values: (accession, context_id) -> fair value.
    All rows when there are at most settings["c3_read_all_up_to"]; else the settings["c3_largest"] largest by fair value at the
    latest report date, plus settings["c3_random"] drawn from the rest with random.Random(int(sha256(batch_id|finding_id)[:16], 16)).
    Sorted by (accession, context_id)."""
    ordered = sorted(rows, key=lambda r: (r["accession"], r["context_id"]))
    if len(ordered) <= settings["c3_read_all_up_to"]:
        return ordered
    latest = max(r["report_date"] for r in ordered)

    def fair(r):
        v = fair_values.get((r["accession"], r["context_id"]))
        return float("-inf") if v is None else v

    at_latest = sorted((r for r in ordered if r["report_date"] == latest), key=lambda r: (-fair(r), r["accession"], r["context_id"]))
    largest = at_latest[:settings["c3_largest"]]
    taken = {(r["accession"], r["context_id"]) for r in largest}
    rest = [r for r in ordered if (r["accession"], r["context_id"]) not in taken]
    seed = int(hashlib.sha256(f"{batch_id}|{finding_id}".encode("utf-8")).hexdigest()[:16], 16)
    picked = random.Random(seed).sample(rest, min(settings["c3_random"], len(rest)))
    return sorted(largest + picked, key=lambda r: (r["accession"], r["context_id"]))


def _form(finding_id: str) -> dict:
    """The empty fix package: Task 7's package.template when that module exists, else the version 1 form of the plan."""
    try:
        from . import package
    except ImportError:
        return {"form_version": 1, "finding_id": finding_id, "outcome": None,
                "fix": {"lines": [], "rule_entries": [], "code_change": None}, "close": None, "notes": ""}
    return package.template(finding_id)


def _readme(finding_id: str, n_rows: int) -> str:
    text = (
        "Case folder for finding %s. finding.json: the finding. rows.csv: its position rows from the fund's baseline build, one "
        "line each, with every column of the observation. value_before.csv: the value a warehouse correction would replace, per "
        "field (a position with no value-before cannot be corrected by a warehouse correction yet). page.json: the printed row, "
        "its headings and footnotes. tags.json: the filed tags of each row and how each field was read. rows_to_read.csv: rows "
        "you must read in the filing. form.json: the empty fix package; write your answer to package.json in this folder, the "
        "only file you may write. Read only inside this folder. `request` is the only way to more material: more rows of a filing "
        "of this fund, text of its filings, or its other rows in the baseline build." % finding_id)
    if n_rows == 0:
        text += " This finding has no position rows: rows.csv, value_before.csv, page.json, tags.json and rows_to_read.csv are empty."
    return text + "\n"


def _write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, indent=1, sort_keys=False) + "\n", encoding="ascii")


def build(baseline_db, finding_id, out_dir, *, batch_id, settings) -> Path:
    """Writes the case folder of finding_id into out_dir and returns it. out_dir must not exist and must lie outside the repository.
    A finding without position rows still builds (the row files are empty and README.txt says so)."""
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
        keys = [(r["accession"], r["context_id"]) for r in rows]
        observed = {(o["accession"], o["context_id"]): o for o in facts.observation_full(con, f["cik"], keys)}
        pages, tags, before = {}, {}, []
        for a, c in keys:
            name = f"{a}|{c}"
            pages[name] = facts.row_page(con, a, c)
            tags[name] = {"tags": facts.row_tags(con, a, c), "field_read": facts.field_read(con, a, c)}
            known = facts.value_before(con, a, c)
            if known:
                before += [{"accession": a, "context_id": c, "field": fld, "value_before": v} for fld, v in sorted(known.items())]
            else:
                before.append({"accession": a, "context_id": c, "field": "", "value_before": NO_VALUE_BEFORE})
    finally:
        con.close()
    fair_values = {k: o.get("fair_value") for k, o in observed.items()}
    drawn = draw(rows, fair_values, batch_id, finding_id, settings)

    out.mkdir(parents=True)
    _write_json(out / "finding.json", {k: f.get(k) for k in (
        "finding_id", "check", "cik", "report_date", "summary", "field", "reason_or_group", "kind")})
    extra = []
    for o in observed.values():
        extra += [k for k in o if k not in KEY_COLUMNS and k not in extra]
    merged = []
    for r in rows:
        line = dict(r)
        line.update({k: v for k, v in observed.get((r["accession"], r["context_id"]), {}).items() if k not in KEY_COLUMNS})
        merged.append(line)
    _write_csv(out / "rows.csv", list(KEY_COLUMNS) + extra, merged)
    _write_csv(out / "value_before.csv", ["accession", "context_id", "field", "value_before"], before)
    _write_json(out / "page.json", pages)
    _write_json(out / "tags.json", tags)
    _write_csv(out / "rows_to_read.csv", list(KEY_COLUMNS), drawn)
    _write_json(out / "form.json", _form(finding_id))
    (out / "README.txt").write_text(_readme(finding_id, len(rows)), encoding="ascii")
    return out


def _write_csv(path: Path, columns: list[str], rows: list[dict]) -> None:
    with open(path, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=columns, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
