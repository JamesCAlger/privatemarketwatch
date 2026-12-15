"""Record a side observation, confirm or reject one, or verify the store. Slice 6 S10c (owner ruling 2026-12-14 night:
"add to slice 6 on that basis"). The ONLY writer of ledger/side_observations.jsonl and ledger/side_observation_hashes.txt.
The contract is the section "Side observations" of ledger/README.md.

A side observation is something seen while working on something else: a value that looks wrong, a gap nobody checks. It
is not a finding. Until it is confirmed it sits in the ledger as one finding of kind to_confirm (no size: an unconfirmed
observation has no reliable row count). Confirmed or rejected, it leaves that finding source and stays in the store.

Usage (from warehouse/; no dbt may be running, confirm opens the last build read-only):

  .venv\\Scripts\\python.exe ledger\\record_observation.py raise --by orchestrator --cik 0001287750
      --what "<what was seen, plain words>" --evidence "<file or query path>" [--rows "<accession and context ids, or a
      description>"] [--query <a proposed confirming query path>] [--at YYYY-MM-DD]
  .venv\\Scripts\\python.exe ledger\\record_observation.py confirm --id <observation id> --by agent:<run id>
      --query scripts/<...>.sql [--reason "<note>"] [--db target/warehouse.duckdb]
  .venv\\Scripts\\python.exe ledger\\record_observation.py reject --id <observation id> --by <who> --reason "<why>"
  .venv\\Scripts\\python.exe ledger\\record_observation.py verify
  .venv\\Scripts\\python.exe ledger\\record_observation.py list

One JSON line per event, keys sorted, exactly the keys of FIELDS plus line_id. Lines are never edited: a confirmation or a
rejection is a new line that names the observation id. line_id is sha256 over FIELDS joined by the unit separator (chr 31),
a missing field as the empty text; the recorded list of line ids (side_observation_hashes.txt) is the order of record.
observation_id is the first 16 hex characters of sha256 over at, by and what of the raising line, joined by chr 31: the same
text raised by the same person on the same day is the same observation (and is refused as a repeat).

Confirmation in slice 6 is by a query only. The confirming query restates the observation as a condition on the data and
returns one row per match, keyed by accession and context_id or a unique text match_id. The script runs it read-only on the last
build, records its path and row count, and refuses: no query, a query that returns no row (reject instead), a confirmer who is the raiser (the query may
be written by an agent, but not by the one that raised the observation), and an observation that is not to_confirm.
Rejection requires a reason. by is self-declared, as in the decision store: nothing authenticates it.

append() takes the store and the hash list as required arguments (no defaults): the real store is written only through
main().
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import re
import sys
import threading
from pathlib import Path

HERE = Path(__file__).resolve().parent
WAREHOUSE = HERE.parent
STORE = HERE / "side_observations.jsonl"
HASHES = HERE / "side_observation_hashes.txt"
DB = WAREHOUSE / "target" / "warehouse.duckdb"

# The hashed fields, in hash order. A line holds exactly these keys plus line_id.
FIELDS = ("observation_id", "state", "at", "by", "cik", "rows", "what", "evidence", "query", "count", "reason")
LINE_KEYS = frozenset(FIELDS) | {"line_id"}
STATES = ("to_confirm", "confirmed", "rejected")
BY = re.compile(r"owner|orchestrator|(agent|check):[A-Za-z0-9._-]+")
CIK = re.compile(r"none|\d{10}(;\d{10})*")
DATE = re.compile(r"\d{4}-\d{2}-\d{2}")
QUERY_TIMEOUT = 120  # seconds


def _sha(parts) -> str:
    return hashlib.sha256("\x1f".join("" if p is None else str(p) for p in parts).encode("utf-8")).hexdigest()


def line_hash(entry: dict) -> str:
    return _sha(entry.get(f) for f in FIELDS)


def observation_id(at: str, by: str, what: str) -> str:
    return _sha([at, by, what])[:16]


def validate(entry: dict) -> list[str]:
    """The contract's rules on one line, without the store's history. An empty list means valid."""
    errs = []
    state = entry.get("state")
    if state not in STATES:
        errs.append("state must be one of " + ", ".join(STATES))
    if not BY.fullmatch(entry.get("by") or ""):
        errs.append("by must be owner, orchestrator, agent:<run id> or check:<name>")
    at = entry.get("at") or ""
    try:
        if not DATE.fullmatch(at):
            raise ValueError
        dt.date.fromisoformat(at)
    except ValueError:
        errs.append("at must be a date YYYY-MM-DD")
    for field in FIELDS:
        value = entry.get(field)
        if value is not None and not isinstance(value, str):
            errs.append(field + " must be text")
        if isinstance(value, str) and "\x1f" in value:
            errs.append(field + " must not contain the unit separator (chr 31)")
        if isinstance(value, str) and not value.strip():
            errs.append(field + " is empty text; leave it out instead")
    if not entry.get("observation_id"):
        errs.append("observation_id is missing")
    if state == "to_confirm":
        for field in ("cik", "what", "evidence"):
            if not (entry.get(field) or "").strip():
                errs.append("an observation needs " + field)
        if entry.get("cik") and not CIK.fullmatch(entry["cik"]):
            errs.append("cik must be a 10-digit CIK, several joined by ';', or none")
        for field in ("count", "reason"):
            if entry.get(field) is not None:
                errs.append(field + " is allowed only on a confirmation or a rejection")
        if entry.get("observation_id") and entry.get("what") and \
                entry["observation_id"] != observation_id(entry.get("at"), entry.get("by"), entry["what"]):
            errs.append("observation_id is not the hash of at, by and what")
    elif state in ("confirmed", "rejected"):
        for field in ("cik", "rows", "what", "evidence"):
            if entry.get(field) is not None:
                errs.append(field + " belongs on the raising line only")
        if state == "confirmed":
            if not (entry.get("query") or "").strip():
                errs.append("a confirmation needs the confirming query's path")
            if not re.fullmatch(r"[1-9][0-9]*", entry.get("count") or ""):
                errs.append("a confirmation needs the count of rows its query returned (one or more)")
        else:
            if not (entry.get("reason") or "").strip():
                errs.append("a rejection needs a reason")
            if entry.get("count") is not None or entry.get("query") is not None:
                errs.append("query and count belong on a confirmation")
    return errs


def read_store(store: Path = STORE, hashes: Path = HASHES) -> tuple[list[dict], list[str]]:
    lines = []
    if store.exists():
        with open(store, encoding="utf-8", newline="") as fh:
            for number, raw in enumerate(fh, 1):
                if raw.strip():
                    entry = json.loads(raw)
                    entry["_where"] = "%s:%d" % (store.name, number)
                    lines.append(entry)
    recorded = []
    if hashes.exists():
        recorded = [h.strip() for h in hashes.read_text(encoding="utf-8").splitlines() if h.strip()]
    return lines, recorded


def states(lines: list[dict], recorded: list[str]) -> dict[str, dict]:
    """observation_id -> {'raised': the raising line, 'state': the latest state, 'by': who set it}, lines taken in the
    order of the recorded list."""
    order = {h: i for i, h in enumerate(recorded)}
    out = {}
    for entry in sorted(lines, key=lambda e: order.get(e.get("line_id"), len(order))):
        oid = entry.get("observation_id")
        if entry.get("state") == "to_confirm":
            out.setdefault(oid, {"raised": entry, "state": "to_confirm", "by": entry.get("by")})
        elif oid in out:
            out[oid]["state"], out[oid]["by"] = entry.get("state"), entry.get("by")
    return out


def history_problems(lines: list[dict], recorded: list[str]) -> list[str]:
    """The rules that need the store's history: an observation raised once; a state change names a raised observation that
    is still to_confirm; a confirmer is not the raiser."""
    order = {h: i for i, h in enumerate(recorded)}
    problems, current = [], {}
    for entry in sorted(lines, key=lambda e: order.get(e.get("line_id"), len(order))):
        oid, state = entry.get("observation_id"), entry.get("state")
        where = entry.get("_where", oid)
        if state == "to_confirm":
            if oid in current:
                problems.append("%s: observation %s is raised twice" % (where, oid))
            current[oid] = {"state": "to_confirm", "raised_by": entry.get("by")}
        elif oid not in current:
            problems.append("%s: a %s line names observation %s, which was not raised before it" % (where, state, oid))
        elif current[oid]["state"] != "to_confirm":
            problems.append("%s: observation %s is already %s" % (where, oid, current[oid]["state"]))
        else:
            if state == "confirmed" and entry.get("by") == current[oid]["raised_by"]:
                problems.append("%s: observation %s is confirmed by its raiser %s" % (where, oid, entry.get("by")))
            current[oid]["state"] = state
    return problems


def verify(store: Path = STORE, hashes: Path = HASHES) -> list[str]:
    """The append-only checks and the contract on every line. An empty list means intact."""
    lines, recorded = read_store(store, hashes)
    problems, seen_ids, recorded_set = [], set(), set(recorded)
    for entry in lines:
        where = entry["_where"]
        clean = {k: v for k, v in entry.items() if k != "_where"}
        if set(clean) != LINE_KEYS:
            problems.append("%s: keys are not the contract's" % where)
        for err in validate(clean):
            problems.append("%s: %s" % (where, err))
        lid = clean.get("line_id")
        if lid != line_hash(clean):
            problems.append("%s: content does not match its hash (edited in place)" % where)
        if lid not in recorded_set:
            problems.append("%s: hash not recorded" % where)
        if lid in seen_ids:
            problems.append("%s: line_id on two lines" % where)
        seen_ids.add(lid)
    for h in sorted(recorded_set - seen_ids):
        problems.append("recorded hash has no line (a line was deleted): %s" % h)
    if len(recorded) != len(recorded_set):
        problems.append("a hash is recorded twice")
    problems += history_problems(lines, recorded)
    return problems


def line_text(entry: dict) -> str:
    clean = {f: entry.get(f) for f in FIELDS}
    clean["line_id"] = line_hash(clean)
    return json.dumps(clean, sort_keys=True, ensure_ascii=True)


def append(entry: dict, store: Path, hashes: Path) -> dict:
    """Validate the line, verify the store, check the line against the store's history, then append the line and its hash.
    Returns the line as written. Raises ValueError and writes nothing when anything is wrong."""
    errs = validate(entry)
    if errs:
        raise ValueError("nothing recorded: " + "; ".join(errs))
    lock = hashes.with_name(hashes.name + ".lock")
    try:
        fd = os.open(str(lock), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        raise ValueError("nothing recorded: another record is running (or a stale lock: %s)" % lock)
    try:
        problems = verify(store, hashes)
        if problems:
            raise ValueError("nothing recorded: the store fails verification: " + " | ".join(problems))
        text = line_text(entry)
        written = json.loads(text)
        lines, recorded = read_store(store, hashes)
        if written["line_id"] in recorded:
            raise ValueError("nothing recorded: the same line is already recorded: " + written["line_id"])
        written["_where"] = "new line"
        later = history_problems(lines + [written], recorded + [written["line_id"]])
        if later:
            raise ValueError("nothing recorded: " + " | ".join(later))
        written.pop("_where")
        store.parent.mkdir(parents=True, exist_ok=True)
        with open(store, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(text + "\n")
        with open(hashes, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(written["line_id"] + "\n")
        return written
    finally:
        os.close(fd)
        os.remove(str(lock))


def run_query(query: Path, db: Path) -> int:
    """The number of rows the query returns on the database, opened read-only; a 120-second timeout interrupts it."""
    import duckdb
    sql = query.read_text(encoding="utf-8").strip().rstrip(";")
    con = duckdb.connect(str(db), read_only=True)
    timer = threading.Timer(QUERY_TIMEOUT, con.interrupt)
    timer.start()
    try:
        detail = con.sql(sql)
        if detail is None:
            raise ValueError("nothing recorded: the query must return matching rows")
        columns = set(detail.columns)
        if {"accession", "context_id"} <= columns:
            keys = ("accession", "context_id")
        elif "match_id" in columns and detail.types[detail.columns.index("match_id")] == duckdb.sqltypes.VARCHAR:
            keys = ("match_id",)
        else:
            raise ValueError("nothing recorded: return accession and context_id or a text match_id per matching row")
        missing = " or ".join(f"nullif(trim({key}::varchar), '') is null" for key in keys)
        key_sql = ", ".join(keys)
        count, invalid, unique = detail.aggregate(
            f"count(*), count(*) filter (where {missing}), count(distinct ({key_sql}))"
        ).fetchone()
        if invalid or unique != count:
            raise ValueError("nothing recorded: each matching row needs a unique nonempty identifier")
        return count
    finally:
        timer.cancel()
        con.close()


def _query_path(query: Path) -> str:
    full = query.resolve()
    return full.relative_to(WAREHOUSE).as_posix() if full.is_relative_to(WAREHOUSE) else full.as_posix()


def raised(by: str, cik: str, what: str, evidence: str, rows: str | None = None, query: str | None = None,
           at: str | None = None) -> dict:
    at = at or dt.date.today().isoformat()
    return {"observation_id": observation_id(at, by, what), "state": "to_confirm", "at": at, "by": by, "cik": cik,
            "rows": rows, "what": what, "evidence": evidence, "query": query, "count": None, "reason": None}


def confirmed(oid: str, by: str, query: str, count: int, reason: str | None = None, at: str | None = None) -> dict:
    return {"observation_id": oid, "state": "confirmed", "at": at or dt.date.today().isoformat(), "by": by, "cik": None,
            "rows": None, "what": None, "evidence": None, "query": query, "count": str(count), "reason": reason}


def rejected(oid: str, by: str, reason: str, at: str | None = None) -> dict:
    return {"observation_id": oid, "state": "rejected", "at": at or dt.date.today().isoformat(), "by": by, "cik": None,
            "rows": None, "what": None, "evidence": None, "query": None, "count": None, "reason": reason}


def confirm(oid: str, by: str, query: Path | None, store: Path, hashes: Path, db: Path, reason: str | None = None,
            at: str | None = None) -> dict:
    """Refuse a confirmation with no query, by the raiser, of an observation not to_confirm, or whose query returns no
    row; otherwise run the query and record its path and count."""
    if query is None or not str(query).strip():
        raise ValueError("nothing recorded: a confirmation needs the confirming query (--query)")
    lines, recorded = read_store(store, hashes)
    current = states(lines, recorded).get(oid)
    if current is None:
        raise ValueError("nothing recorded: no observation %s in the store" % oid)
    if current["state"] != "to_confirm":
        raise ValueError("nothing recorded: observation %s is already %s" % (oid, current["state"]))
    if by == current["raised"].get("by"):
        raise ValueError("nothing recorded: %s raised observation %s and may not confirm it; another agent writes and runs "
                         "the confirming query" % (by, oid))
    if not Path(query).is_file():
        raise ValueError("nothing recorded: the query file %s does not exist" % query)
    if not Path(db).is_file():
        raise ValueError("nothing recorded: the database %s does not exist" % db)
    count = run_query(Path(query), Path(db))
    if count == 0:
        raise ValueError("nothing recorded: the query returned no row, so it confirms nothing; reject the observation "
                         "with a reason instead")
    return append(confirmed(oid, by, _query_path(Path(query)), count, reason, at), store, hashes)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True)
    r = sub.add_parser("raise")
    r.add_argument("--by", required=True, help="who saw it: orchestrator, owner, agent:<run id> or check:<name>")
    r.add_argument("--cik", required=True, help="a 10-digit CIK, several joined by ';', or none")
    r.add_argument("--what", required=True, help="what was seen, plain words")
    r.add_argument("--evidence", required=True, help="a file or query path")
    r.add_argument("--rows", help="accession and context ids, or a description, if known")
    r.add_argument("--query", help="a proposed confirming query path (optional; it does not confirm)")
    r.add_argument("--at")
    c = sub.add_parser("confirm")
    c.add_argument("--id", required=True)
    c.add_argument("--by", required=True)
    c.add_argument("--query", type=Path, help="the confirming query (required); run read-only on --db")
    c.add_argument("--reason")
    c.add_argument("--at")
    c.add_argument("--db", type=Path, default=DB)
    j = sub.add_parser("reject")
    j.add_argument("--id", required=True)
    j.add_argument("--by", required=True)
    j.add_argument("--reason", required=True)
    j.add_argument("--at")
    v = sub.add_parser("verify")
    lst = sub.add_parser("list")
    for p in (r, c, j, v, lst):
        p.add_argument("--store", type=Path, default=STORE)
        p.add_argument("--hashes", type=Path, default=HASHES)
    args = ap.parse_args(argv)

    if args.command == "verify":
        problems = verify(args.store, args.hashes)
        lines, recorded = read_store(args.store, args.hashes)
        for p in problems:
            print("PROBLEM " + p)
        print("store %s: %d lines, %d recorded hashes, %d problems" % (args.store, len(lines), len(recorded), len(problems)))
        return 1 if problems else 0
    if args.command == "list":
        lines, recorded = read_store(args.store, args.hashes)
        for oid, s in states(lines, recorded).items():
            print("%s %s %s %s: %s" % (oid, s["state"], s["raised"]["at"], s["raised"]["cik"], s["raised"]["what"]))
        return 0
    try:
        if args.command == "raise":
            entry = append(raised(args.by, args.cik, args.what, args.evidence, args.rows, args.query, args.at),
                           args.store, args.hashes)
        elif args.command == "confirm":
            if args.db.exists():
                print("build read: %s, last written %s" % (args.db, dt.datetime.fromtimestamp(args.db.stat().st_mtime)
                                                          .isoformat(sep=" ", timespec="seconds")))
            entry = confirm(args.id, args.by, args.query, args.store, args.hashes, args.db, args.reason, args.at)
        else:
            lines, recorded = read_store(args.store, args.hashes)
            if args.id not in states(lines, recorded):
                raise ValueError("nothing recorded: no observation %s in the store" % args.id)
            entry = append(rejected(args.id, args.by, args.reason, args.at), args.store, args.hashes)
    except ValueError as exc:
        print(str(exc))
        return 1
    print("recorded %s: observation %s %s%s" % (entry["line_id"], entry["observation_id"], entry["state"],
                                                 "" if entry.get("count") is None else " (%s rows)" % entry["count"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
