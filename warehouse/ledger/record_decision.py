"""Record one decision in the warehouse ledger, or verify the store. The ONLY writer of warehouse/ledger/decisions/ and
warehouse/ledger/decision_hashes.txt. The contract is warehouse/ledger/README.md.

Usage (from the repository root; no dbt may be running, the script opens the database read-only):

  warehouse\\.venv\\Scripts\\python.exe warehouse\\ledger\\record_decision.py record --finding-id <id> --kind proposal
      --by agent:<run id> --reason "<probable cause and proposed kind of fix>" [--evidence "<rows or page>"]
      [--class <proposed class>]
  ... record --finding-id <id> --kind disposition --class as_filed --by owner --evidence "<page citation or query>"
      --reason "<why>"
  ... record --finding-id <id> --kind fix_recorded --fix-ref <commit or rule id> --by owner --reason "<what was fixed>"
  ... record --finding-id <id> --kind check_repair_request --by owner --reason "<how the check misfires>"
  ... verify          (checks the store against its hash list and every line against the contract; writes nothing;
                       exit 1 on a problem)

Options of record: --at YYYY-MM-DD (default today), --dry-run (validate and print the line, write nothing),
--db (default warehouse/target/warehouse.duckdb, the last build), --store and --hashes (default the real store).

What it does: prints when the database it reads was last written (a stale build gives stale numbers; the script cannot
tell whether the build matches the models), reads the finding from table main.ledger_finding of the last build (it must exist there), copies its
check, cik and seen into the decision (seen is never typed by hand), validates the decision against the contract
(kinds and classes from seeds ledger_decision_kind.csv and ledger_disposition_class.csv), verifies the whole store
first (a store that fails verification is never appended to), then appends one JSON line to
decisions/<YYYY-MM of at>.jsonl and its hash to decision_hashes.txt. decision_id is sha256 over the fields in FIELDS
joined by the unit separator (chr 31), a missing field as the empty text; macro ledger_decision_hash computes the same in
dbt. Nothing is ever edited: a changed mind is a new decision. ASCII output only.

--by is SELF-DECLARED. The script checks its form, and that an agent:<run id> records only proposals, but it cannot
tell who is calling: anyone who runs it can write --by owner. The store records judgement; it does not authenticate it.
An agent harness (task T9) must fix --by to agent:<run id> itself and never let the agent choose it; a deterministic
check's check:<name> likewise comes from the harness that runs the check, not from an argument a person types.

judges:<run id> (two agreeing judges; the harness sets it) may record only a disposition or a fix_recorded, only for a
(check, outcome) pair switched on in seed ledger_judge_check on the decision's date (outcome close for a disposition, fix
for a fix_recorded), may not close a finding whose kind is not disposable or disposable_citation, and may not record a fix
on a finding whose kind is not fix_only or disposable_citation (build() refuses both;
tests/ledger_judge_disposition_kind.sql catches a line written by hand).
append() takes the store folder and the hash list as required arguments (no defaults): the real store is reached only
through main(). pytests/test_ledger.py fails when any other script imports this module, outside the CI fixture
generator and the CI runner.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import os
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
WAREHOUSE = HERE.parent
STORE = HERE / "decisions"
HASHES = HERE / "decision_hashes.txt"
DB = WAREHOUSE / "target" / "warehouse.duckdb"
SEEDS = WAREHOUSE / "seeds"

# The hashed fields, in hash order. A line holds exactly these keys plus decision_id.
FIELDS = ("finding_id", "check", "cik", "kind", "class", "fix_ref", "by", "at", "seen", "evidence", "reason")
LINE_KEYS = frozenset(FIELDS) | {"decision_id"}
BY = re.compile(r"owner|(agent|check|judges):[A-Za-z0-9._-]+")
DATE = re.compile(r"\d{4}-\d{2}-\d{2}")
# A judges decision kind and the outcome of seed ledger_judge_check it needs; the finding kinds on which judges may record a fix.
JUDGE_OUTCOME = {"disposition": "close", "fix_recorded": "fix"}
JUDGE_FIX_KINDS = ("fix_only", "disposable_citation")


def _seed_column(name: str, column: str, seeds: Path = SEEDS) -> list[str]:
    with open(seeds / name, encoding="utf-8", newline="") as fh:
        return [row[column] for row in csv.DictReader(fh)]


def kinds(seeds: Path = SEEDS) -> list[str]:
    return _seed_column("ledger_decision_kind.csv", "kind", seeds)


def classes(seeds: Path = SEEDS) -> list[str]:
    return _seed_column("ledger_disposition_class.csv", "class", seeds)


def content_hash(decision: dict) -> str:
    """sha256 of the fields in FIELDS joined by chr(31); None is the empty text."""
    text = "\x1f".join("" if decision.get(f) is None else str(decision[f]) for f in FIELDS)
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def judge_checks(at: str, seeds: Path = SEEDS) -> list[tuple[str, str]]:
    """The (check, outcome) pairs two agreeing judges may record on a date, outcome close (a disposition) or fix (a
    fix_recorded) (seed ledger_judge_check; the owner adds a line)."""
    with open(seeds / "ledger_judge_check.csv", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    for r in rows:
        if r["outcome"] not in ("fix", "close"):
            raise ValueError("ledger_judge_check: outcome of %s must be fix or close: %r" % (r["check"], r["outcome"]))
        for column in ("switched_on", "switched_off"):
            value = r[column]
            if column == "switched_off" and not value:
                continue
            try:
                if not DATE.fullmatch(value):
                    raise ValueError
                dt.date.fromisoformat(value)
            except ValueError:
                raise ValueError("ledger_judge_check: %s of %s is not a date YYYY-MM-DD: %r" % (column, r["check"], value))
        if r["switched_off"] and r["switched_off"] <= r["switched_on"]:
            raise ValueError("ledger_judge_check: switched_off of %s must be after switched_on" % r["check"])
    return [(r["check"], r["outcome"]) for r in rows
            if r["switched_on"] <= at and (not r["switched_off"] or at < r["switched_off"])]


def validate(decision: dict, kind_list: list[str], class_list: list[str], judge_list: list[tuple[str, str]] | None = None) -> list[str]:
    """The contract's rules on one decision (without the finding lookup). An empty list means valid. judge_list is the
    (check, outcome) pairs judges may record on the decision's date; None reads it from the seed."""
    errs = []
    kind = decision.get("kind")
    cls = decision.get("class")
    by = decision.get("by") or ""
    if kind not in kind_list:
        errs.append("kind must be one of " + ", ".join(kind_list))
    if kind == "disposition" and not cls:
        errs.append("a disposition needs a class")
    if cls is not None and cls not in class_list:
        errs.append("class must be one of " + ", ".join(class_list))
    if cls is not None and kind not in ("disposition", "proposal"):
        errs.append("a class is allowed only on a disposition or a proposal")
    if kind == "disposition" and not (decision.get("evidence") or "").strip():
        errs.append("a disposition needs evidence (a page citation or a query name)")
    if kind == "fix_recorded" and not (decision.get("fix_ref") or "").strip():
        errs.append("a fix_recorded needs fix_ref (the commit or the rule id)")
    if kind != "fix_recorded" and decision.get("fix_ref") is not None:
        errs.append("fix_ref is allowed only on a fix_recorded")
    if not BY.fullmatch(by):
        errs.append("by must be owner, agent:<run id>, check:<name> or judges:<run id>")
    if by.startswith("agent:") and kind != "proposal":
        errs.append("an agent may only record a proposal")
    if by.startswith("judges:"):
        if kind not in ("disposition", "fix_recorded"):
            errs.append("judges may only record a disposition or a fix_recorded")
        pair = (decision.get("check"), JUDGE_OUTCOME.get(kind))
        if kind in JUDGE_OUTCOME and pair not in (judge_checks(decision.get("at") or "") if judge_list is None else judge_list):
            errs.append("judges are not switched on for this check and outcome")
    at = decision.get("at") or ""
    try:
        if not DATE.fullmatch(at):
            raise ValueError
        dt.date.fromisoformat(at)
    except ValueError:
        errs.append("at must be a date YYYY-MM-DD")
    for field in ("finding_id", "check", "cik", "seen"):
        if not decision.get(field):
            errs.append(field + " is missing")
    if not (decision.get("reason") or "").strip():
        errs.append("reason is missing")
    if decision.get("finding_id") and decision.get("check") and \
            not str(decision["finding_id"]).startswith(str(decision["check"]) + ":"):
        errs.append("finding_id is not prefixed by its check")
    for field in FIELDS:
        value = decision.get(field)
        if value is not None and not isinstance(value, str):
            errs.append(field + " must be text")
        # totals T12 (T8 review minor 6): the hash joins the fields with chr(31); a field holding it could move a boundary
        if isinstance(value, str) and "\x1f" in value:
            errs.append(field + " must not contain the unit separator (chr 31)")
    return errs


def read_store(store: Path = STORE, hashes: Path = HASHES) -> tuple[list[dict], list[str]]:
    """Every decision line (file name order, then line order) and the recorded hash list."""
    lines = []
    if store.exists():
        for path in sorted(store.glob("*.jsonl")):
            with open(path, encoding="utf-8", newline="") as fh:
                for number, raw in enumerate(fh, 1):
                    if raw.strip():
                        entry = json.loads(raw)
                        entry["_where"] = "%s:%d" % (path.name, number)
                        lines.append(entry)
    recorded = []
    if hashes.exists():
        recorded = [h.strip() for h in hashes.read_text(encoding="utf-8").splitlines() if h.strip()]
    return lines, recorded


def verify(store: Path = STORE, hashes: Path = HASHES, seeds: Path = SEEDS) -> list[str]:
    """The append-only checks (the same as tests/ledger_decision_hash_recorded.sql), and the contract's rules on every
    line (validate(); totals T12, T8 review minor 2: a hand-written agent disposition with a correct hash is caught here,
    not only by the dbt test). An empty list means intact."""
    lines, recorded = read_store(store, hashes)
    problems = []
    seen_ids = set()
    recorded_set = set(recorded)
    kind_list, class_list = kinds(seeds), classes(seeds)
    for entry in lines:
        where = entry.pop("_where")
        if set(entry) != LINE_KEYS:
            problems.append("%s: keys are not the contract's" % where)
        judge_list = judge_checks(entry.get("at") or "", seeds) if str(entry.get("by")).startswith("judges:") else None
        for err in validate(entry, kind_list, class_list, judge_list):
            problems.append("%s: %s" % (where, err))
        did = entry.get("decision_id")
        if did != content_hash(entry):
            problems.append("%s: content does not match its hash (edited in place)" % where)
        if did not in recorded_set:
            problems.append("%s: hash not recorded" % where)
        if did in seen_ids:
            problems.append("%s: decision_id on two lines" % where)
        seen_ids.add(did)
    for h in sorted(recorded_set - seen_ids):
        problems.append("recorded hash has no line (a line was deleted): %s" % h)
    if len(recorded) != len(recorded_set):
        problems.append("a hash is recorded twice")
    return problems


def finding_from_db(finding_id: str, db: Path = DB) -> dict | None:
    """check, cik and seen of a finding of the last build, or None when the build did not produce it."""
    import duckdb
    con = duckdb.connect(str(db), read_only=True)
    try:
        row = con.execute("""
            select f."check", f.cik, f.seen, a.kind
            from main.ledger_finding f
            left join main.ledger_finding_attribute a using (finding_id)
            where f.finding_id = ?
        """, [finding_id]).fetchone()
    finally:
        con.close()
    return None if row is None else {"check": row[0], "cik": row[1], "seen": row[2], "kind": row[3]}


def line_text(decision: dict) -> str:
    """The JSON line of a decision: every field of FIELDS plus decision_id, keys sorted, ASCII, no newline inside."""
    entry = {f: decision.get(f) for f in FIELDS}
    entry["decision_id"] = content_hash(entry)
    return json.dumps(entry, sort_keys=True, ensure_ascii=True)


def append(decision: dict, store: Path, hashes: Path, kind_list: list[str] | None = None,
           class_list: list[str] | None = None) -> dict:
    """Validate, verify the store, then append the line and its hash. Returns the line as written. Raises ValueError and
    writes nothing when anything is wrong. One writer at a time (a lock file beside the hash list). store and hashes
    have no default: the real store is written only through main()."""
    errs = validate(decision, kinds() if kind_list is None else kind_list, classes() if class_list is None else class_list)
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
        text = line_text(decision)
        entry = json.loads(text)
        _, recorded = read_store(store, hashes)
        if entry["decision_id"] in recorded:
            raise ValueError("nothing recorded: the same decision is already recorded: " + entry["decision_id"])
        store.mkdir(parents=True, exist_ok=True)
        with open(store / (entry["at"][:7] + ".jsonl"), "a", encoding="utf-8", newline="\n") as fh:
            fh.write(text + "\n")
        with open(hashes, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(entry["decision_id"] + "\n")
        return entry
    finally:
        os.close(fd)
        os.remove(str(lock))


def build(finding_id: str, kind: str, by: str, reason: str, finding: dict | None, *, cls: str | None = None,
          evidence: str | None = None, fix_ref: str | None = None, at: str | None = None) -> dict:
    """A decision from the arguments and the finding as the last build produced it (check, cik, seen copied)."""
    if finding is None:
        raise ValueError("nothing recorded: finding %s is not in the last build's ledger_finding" % finding_id)
    if by.startswith("judges:") and kind == "disposition" and finding.get("kind") not in ("disposable", "disposable_citation"):
        raise ValueError("nothing recorded: judges may not close a finding of kind %s" % finding.get("kind"))
    if by.startswith("judges:") and kind == "fix_recorded" and finding.get("kind") not in JUDGE_FIX_KINDS:
        raise ValueError("nothing recorded: judges may not record a fix on a finding of kind %s" % finding.get("kind"))
    if kind == "disposition" and finding.get("kind") not in ("disposable", "disposable_citation", "owner"):
        raise ValueError("nothing recorded: disposition not allowed for finding kind %s" % finding.get("kind"))
    return {"finding_id": finding_id, "check": finding["check"], "cik": finding["cik"], "kind": kind, "class": cls,
            "fix_ref": fix_ref, "by": by, "at": at or dt.date.today().isoformat(), "seen": finding["seen"],
            "evidence": evidence, "reason": reason}


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True)
    rec = sub.add_parser("record")
    rec.add_argument("--finding-id", required=True)
    rec.add_argument("--kind", required=True)
    rec.add_argument("--by", required=True,
                     help="owner, agent:<run id>, check:<name> or judges:<run id>. SELF-DECLARED, not authenticated: the harness "
                          "sets agent:<run id> and judges:<run id> itself")
    rec.add_argument("--reason", required=True)
    rec.add_argument("--class", dest="cls")
    rec.add_argument("--evidence")
    rec.add_argument("--fix-ref")
    rec.add_argument("--at")
    rec.add_argument("--dry-run", action="store_true")
    for p in (rec, sub.add_parser("verify")):
        p.add_argument("--store", type=Path, default=STORE)
        p.add_argument("--hashes", type=Path, default=HASHES)
    rec.add_argument("--db", type=Path, default=DB)
    args = ap.parse_args(argv)

    if args.command == "verify":
        problems = verify(args.store, args.hashes)
        lines, recorded = read_store(args.store, args.hashes)
        for p in problems:
            print("PROBLEM " + p)
        print("store %s: %d lines, %d recorded hashes, %d problems" % (args.store, len(lines), len(recorded), len(problems)))
        return 1 if problems else 0

    # totals T12 (T8 review minor 5): seen is copied from this database; a stale build gives stale numbers. Say how old it is.
    if args.db.exists():
        print("build read: %s, last written %s" % (args.db, dt.datetime.fromtimestamp(args.db.stat().st_mtime)
                                                  .isoformat(sep=" ", timespec="seconds")))
    try:
        decision = build(args.finding_id, args.kind, args.by, args.reason, finding_from_db(args.finding_id, args.db),
                         cls=args.cls, evidence=args.evidence, fix_ref=args.fix_ref, at=args.at)
        if args.dry_run:
            errs = validate(decision, kinds(), classes())
            if errs:
                raise ValueError("not valid: " + "; ".join(errs))
            print("dry run, nothing written: " + line_text(decision))
            return 0
        entry = append(decision, args.store, args.hashes)
    except ValueError as exc:
        print(str(exc))
        return 1
    print("recorded %s for %s (%s)" % (entry["decision_id"], entry["finding_id"], entry["kind"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
