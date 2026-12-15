"""The ledger's status file: docs/ledger_status.md, written from the last build. Slice 6 S9 (plan S9, spec 2.7).

    python scripts/ledger_status.py            # write docs/ledger_status.md
    python scripts/ledger_status.py --check    # exit 1 when the file on disk differs from what would be written

Run from warehouse/ with .venv\\Scripts\\python.exe, after a build, with no dbt running (the database is opened read-only).
pytests/test_ledger_status.py runs --check; it skips when target/warehouse.duckdb is absent (CI has no real-data build).

What is read:
- from the build (target/warehouse.duckdb): ledger_queue (every finding with its state, kind, size and next step),
  int_side_observation_finding (the side observations to confirm), int_unresolved_reason (rows in unexplained),
  int_observation (published positions with an unresolved field) and the seed table class_value_rule (what signing a rule sets);
- from files: docs/s10a_owner_items.csv (owner items read from documents, not from the build) and the warehouse's wrapper
  copies wrappers/<cik>.json (entity_name, for fund names; production's fund dimension is not read).

The file is deterministic: no run time is written. It names the build it read by the number of findings, the latest report
date and the md5 of the sorted finding ids. Fair value orders the queue; it is not a measure of error. ASCII, LF.
"""
from __future__ import annotations

import csv
import hashlib
import json
import re
import sys
import textwrap
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[1]
DB = WAREHOUSE / "target" / "warehouse.duckdb"
OUT = WAREHOUSE / "docs" / "ledger_status.md"
ITEMS = WAREHOUSE / "docs" / "s10a_owner_items.csv"
WRAPPERS = WAREHOUSE / "wrappers"
WIDTH = 120
STATES = ("open", "proposed", "disposed", "reopened", "check_repair_requested", "fix_recorded", "resolved", "not_produced")
KINDS = ("owner", "to_confirm", "fix_only", "disposable", "disposable_citation", None)
NEXT = ("owner", "agent", "none")
NUMBER = re.compile(r"\d[\d,]*(?:\.\d+)?")

QUEUE_SQL = """
select finding_id, "check", cik, field, reason_or_group, kind, positions, latest_report_date, fair_value_latest, fair_value_all,
       size_null_reason, state, closed, produced, proposals, next_step
from main.ledger_queue
"""
SIDE_SQL = """
select finding_id, cik, cast(raised_at as varchar), raised_by, rows_text, what, evidence, proposed_query
from main.int_side_observation_finding
"""
UNEXPLAINED_SQL = """
select count(*), count(distinct accession || '|' || context_id)
from main.int_unresolved_reason where reason_id = 'unexplained'
"""
UNRESOLVED_SQL = "select count(*) filter (where len(fields_unresolved) > 0), count(*) from main.int_observation"
RULES_SQL = "select rule_key, field, effect from main.class_value_rule"


def read_build(db: Path = DB) -> dict:
    import duckdb
    con = duckdb.connect(str(db), read_only=True)
    try:
        cols = ["finding_id", "check", "cik", "field", "reason_or_group", "kind", "positions", "latest_report_date",
                "fair_value_latest", "fair_value_all", "size_null_reason", "state", "closed", "produced", "proposals", "next_step"]
        queue = [dict(zip(cols, r)) for r in con.execute(QUEUE_SQL).fetchall()]
        side_cols = ["finding_id", "cik", "raised_at", "raised_by", "rows_text", "what", "evidence", "proposed_query"]
        side = [dict(zip(side_cols, r)) for r in con.execute(SIDE_SQL).fetchall()]
        unexplained = con.execute(UNEXPLAINED_SQL).fetchone()
        unresolved = con.execute(UNRESOLVED_SQL).fetchone()
        rules = con.execute(RULES_SQL).fetchall()
    finally:
        con.close()
    return {"queue": queue, "side": side, "unexplained": unexplained, "unresolved": unresolved, "rules": rules}


def read_items(path: Path = ITEMS) -> list[dict]:
    with open(path, encoding="utf-8", newline="") as fh:
        return list(csv.DictReader(fh))


def fund_names(wrappers: Path = WRAPPERS) -> dict[str, str]:
    names = {}
    for path in sorted(wrappers.glob("[0-9]*.json")):
        names[path.stem] = json.loads(path.read_text(encoding="utf-8")).get("entity_name") or ""
    return names


def ascii_text(text) -> str:
    return "" if text is None else " ".join(str(text).split()).encode("ascii", "replace").decode("ascii")


def musd(value) -> str:
    return "-" if value is None else "{:,.1f}".format(float(value) / 1e6)


def first_number(text: str) -> float:
    """The first number written in a text (commas allowed), or -1 when there is none. A rough sort key only: units differ."""
    m = NUMBER.search(text or "")
    return float(m.group(0).replace(",", "")) if m else -1.0


def short_check(check: str) -> str:
    name = check[4:] if check.startswith("int_") else check
    return name[:-8] if name.endswith("_finding") else name


def wrap(text: str, first: str, rest: str) -> list[str]:
    return textwrap.wrap(ascii_text(text), width=WIDTH, initial_indent=first, subsequent_indent=rest,
                         break_long_words=True, break_on_hyphens=False) or [first.rstrip()]


def table(header: list[str], rows: list[list], numeric: bool = True) -> list[str]:
    out = ["| " + " | ".join(header) + " |",
           "|" + "|".join("---" if i == 0 or not numeric else "---:" for i in range(len(header))) + "|"]
    out += ["| " + " | ".join(str(c) for c in row) + " |" for row in rows]
    return out


def owner_items(items: list[dict]) -> list[dict]:
    """The open and unclear items that are not already a ledger finding, open first, then by the first number of rows_behind
    (largest first), then by id."""
    keep = [i for i in items if i["state"] in ("open", "unclear") and not i["in_ledger"].strip().lower().startswith("yes")]
    return sorted(keep, key=lambda i: (0 if i["state"] == "open" else 1, -first_number(i["rows_behind"]), i["item_id"]))


def render(build: dict, items: list[dict], names: dict[str, str]) -> str:
    queue = build["queue"]
    produced = sorted(q["finding_id"] for q in queue if q["produced"])
    dates = [q["latest_report_date"] for q in queue if q["latest_report_date"] is not None]
    ids_md5 = hashlib.md5(",".join(produced).encode("utf-8")).hexdigest()
    open_rows = [q for q in queue if not q["closed"]]
    lines = [
        "# Ledger status",
        "",
        "Generated by `scripts/ledger_status.py` from the last build (`target/warehouse.duckdb`, read-only). Do not edit by hand:",
        "run `.venv\\Scripts\\python.exe scripts\\ledger_status.py` from `warehouse/` after a build. `pytests/test_ledger_status.py`",
        "runs `--check` and fails when this file is out of date; it skips when the database is absent (as in CI).",
        "",
        "Build read: %d findings produced, %d ledger state rows, latest report date %s," % (
            len(produced), len(queue), max(dates).isoformat() if dates else "-"),
        "md5 of the sorted finding ids %s." % ids_md5,
        "",
        "Fair value (USD millions, one decimal) orders the queue. It is not a measure of error. Zero open findings would not mean",
        "the data is correct: no check here sees a wrong value on the right row, or errors that offset each other.",
        "",
        "## Totals",
        "",
        "Findings by state (the ledger's state vocabulary; a decision on a finding no longer produced counts here too):",
        "",
    ]
    lines += table(["State", "Findings"], [[s, sum(1 for q in queue if q["state"] == s)] for s in STATES])
    lines += ["", "Findings by kind (`-`: no kind; none expected since the older sources took theirs from seed finding_kind_older):", ""]
    lines += table(["Kind", "All", "Open"], [[k or "-", sum(1 for q in queue if q["kind"] == k),
                                            sum(1 for q in open_rows if q["kind"] == k)] for k in KINDS])
    lines += ["", "Findings by next step (`owner`: kind owner or to_confirm, or a proposal waits; `agent`: fix_only, or no",
              "proposal yet; `none`: closed):", ""]
    lines += table(["Next", "Findings"], [[n, sum(1 for q in queue if q["next_step"] == n)] for n in NEXT])
    disposed_groups = sum(1 for q in queue if q["state"] == "disposed" and q["kind"] is not None)
    ux_values, ux_positions = build["unexplained"]
    un_positions, all_positions = build["unresolved"]
    lines += [
        "",
        "- Rows in `unexplained` (reason of last resort of `int_unresolved_reason`): %d values on %d positions." % (ux_values,
                                                                                                          ux_positions),
        "- Published positions with any unresolved field: %d of %d." % (un_positions, all_positions),
        "- Groups closed by a disposition on a reason or group: %d%s." % (
            disposed_groups, " (no decision is recorded yet)" if disposed_groups == 0 else ""),
        "- Rows left over, with the reason each resisted: none yet (no clearing pass has run).",
        "",
        "## Waiting on the owner",
        "",
        "### (a) Rules waiting for a signature (kind owner, from the build)",
        "",
        "One line per pending-rule finding (fund and rule key), largest fair value first. Signing a key applies the rule to every",
        "fund; a \"not signed\" ruling is recorded as a disposition.",
        "",
    ]
    sets = {}
    for key, field, effect in sorted(build["rules"]):
        sets.setdefault(key, []).append("%s %s" % (field, effect))
    pending = sorted((q for q in open_rows if q["kind"] == "owner"),
                     key=lambda q: (q["fair_value_latest"] is None, -(q["fair_value_latest"] or 0), q["finding_id"]))
    for q in pending:
        text = "%s, %s %s: sets %s. %s positions; FV latest %s (%s), all %s. State %s." % (
            q["reason_or_group"], q["cik"], names.get(q["cik"], ""), "; ".join(sets.get(q["reason_or_group"], ["?"])),
            q["positions"] if q["positions"] is not None else "-", musd(q["fair_value_latest"]),
            q["latest_report_date"].isoformat() if q["latest_report_date"] else "-", musd(q["fair_value_all"]), q["state"])
        lines += wrap(text, "- ", "  ")
    if not pending:
        lines.append("None.")
    shown = owner_items(items)
    lines += [
        "",
        "### (b) Owner items from documents (not from the build)",
        "",
        "From `docs/s10a_owner_items.csv`, read from documents on 2026-12-14; nothing in it is computed from the build and its",
        "counts may be stale. Shown: the %d items open or unclear whose `in_ledger` does not start with \"yes\" (an item already"
        % len(shown),
        "behind a ledger finding is in (a) or the queue). Open first, then unclear; within each, by the first number its rows",
        "give, largest first (units differ: positions, rows, issuers; the order is rough).",
        "",
    ]
    for i in shown:
        lines += wrap("[%s] %s (%s; %s): %s" % (i["state"], i["item_id"], i["kind"], i["source_file"], i["question"]), "- ", "  ")
        lines += wrap("rows: " + (i["rows_behind"] or "-"), "    ", "      ")
        lines += wrap("yes: " + (i["yes_changes"] or "-"), "    ", "      ")
        lines += wrap("no: " + (i["no_changes"] or "-"), "    ", "      ")
    side = sorted(build["side"], key=lambda s: (s["raised_at"] or "", s["finding_id"]))
    lines += [
        "",
        "### (c) Side observations to confirm (kind to_confirm, from the build)",
        "",
        "Seen while working on something else; not findings until a query written by another agent than the raiser confirms them",
        "(`ledger/record_observation.py confirm`), or someone rejects them with a reason. No size: an unconfirmed observation",
        "has no reliable row count.",
        "",
    ]
    for s in side:
        lines += wrap("%s (raised %s by %s; cik %s): %s" % (s["finding_id"], s["raised_at"], s["raised_by"], s["cik"], s["what"]),
                      "- ", "  ")
        if s["rows_text"]:
            lines += wrap("rows: " + s["rows_text"], "    ", "      ")
        lines += wrap("evidence: " + s["evidence"], "    ", "      ")
        if s["proposed_query"]:
            lines += wrap("proposed query: " + s["proposed_query"], "    ", "      ")
    if not side:
        lines.append("None.")
    ordered = sorted(open_rows, key=lambda q: (q["fair_value_latest"] is None, -(q["fair_value_latest"] or 0), q["finding_id"]))
    ciks = sorted({q["cik"] for q in ordered if re.fullmatch(r"\d{10}", q["cik"] or "")})
    lines += [
        "",
        "## The queue",
        "",
        "%d open findings (every state but disposed and resolved), largest fair value on the finding's own latest date first;" % len(ordered),
        "findings with no size last. Two lines each: rank, fair value latest and all dates, fund, check, kind, rows (positions),",
        "state and next step; then the reason or group, the field and the finding id. Fund names are the entity names of the",
        "warehouse's wrapper copies. A side observation may name several funds (CIKs joined by ';') or none.",
        "",
    ]
    lines += table(["CIK", "Fund"], [[c, names.get(c, "-") or "-"] for c in ciks], numeric=False)
    lines += ["", "```", "%5s %9s %10s  %-10s  %-26s %-19s %5s  %-12s %s" % (
        "#", "FV latest", "FV all", "cik", "check", "kind", "rows", "state", "next")]
    for n, q in enumerate(ordered, 1):
        lines.append(("%5d %9s %10s  %-10s  %-26s %-19s %5s  %-12s %s" % (
            n, musd(q["fair_value_latest"]), musd(q["fair_value_all"]), ascii_text(q["cik"]), short_check(q["check"]),
            q["kind"] or "-", "-" if q["positions"] is None else q["positions"], q["state"], q["next_step"])).rstrip())
        lines += wrap("%s | %s | %s" % (q["reason_or_group"] or "-", q["field"] or "-", q["finding_id"]), " " * 6, " " * 8)
    lines += ["```", ""]
    return "\n".join(lines)


def build_text(db: Path = DB, items: Path = ITEMS, wrappers: Path = WRAPPERS) -> str:
    return render(read_build(db), read_items(items), fund_names(wrappers))


def main(argv: list[str]) -> int:
    if not DB.exists():
        print("no build: %s does not exist" % DB)
        return 1
    text = build_text()
    if "--check" in argv:
        current = OUT.read_bytes().decode("utf-8") if OUT.exists() else ""
        if current != text:
            print("docs/ledger_status.md would change: run python scripts/ledger_status.py from warehouse/")
            return 1
        print("docs/ledger_status.md is current")
        return 0
    OUT.write_bytes(text.encode("ascii"))
    print("wrote docs/ledger_status.md")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
