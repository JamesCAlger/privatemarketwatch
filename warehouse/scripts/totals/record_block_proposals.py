"""Totals slice T9: record the block-remediation agent's evaluated real proposals in the warehouse ledger, as `proposal` decisions.

A WRITER of the ledger store (listed in pytests/test_ledger.py's allow-list). It records ONLY proposals:
- the kind is fixed to proposal; make_decision refuses any other kind;
- `by` is fixed here to agent:<run id>, where the run id is the run folder's name. There is no --by option: the caller never chooses it
  (ledger/README.md: an agent harness sets by itself);
- only the lines of <run folder>/block_proposals.tsv (written by evaluate_block_proposals.py) where fwd and rev agree on the cause and
  the kind of fix are recorded; the rest are counted and left out.
Each decision goes through the record script's own validation and append (the finding must be in the last build's ledger_finding; the
store is verified before every append). A proposal decides nothing and changes no data. A line already recorded by this run (same finding
id, by, reason and evidence) is skipped, so a second invocation does not record it again under a new date.

Final fix wave (2026-12-01):
- A line is refused unless the bundle belongs to the finding and its printed total, sum and difference match the last
  build. Cited row indexes must appear in that bundle.
- ruling 24: a line whose agreed cause is `rounding` and whose bundle (<run folder>/bundles/real/<unit key>.json) shows a
  member row compacted (no cells) is HELD, not recorded: on that bundle shape the agent read 0 of 4 planted small value
  changes correctly, so its `rounding` is unconfirmed. A re-run with full rows (a new run folder) is recorded normally. A
  line with no bundle file is refused.
- review 2 important I1 (2026-12-01): the hold now applies to EVERY agreeing line whose bundle compacted a member row,
  whatever its cause (before: `rounding` only). In run 2026-11-30_block_run1 that holds 19 (rounding 10,
  row_missing_from_data 7, row_in_wrong_block 1, cannot_tell 1) and leaves 45 on full bundles. Nothing was measured for a
  claim made on rows the agent saw without cells. Every agreeing line now needs its bundle file; one without it is refused.
  Compaction is counted on member rows only; compacted total and neither rows do not hold a line.

Not run in task T9 part 1: the controller runs it after the paid run and after the owner has seen the evaluation.

Usage (from the repository root; no dbt may be running; opens the last build read-only):
  warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\totals\\record_block_proposals.py <run folder> [--dry-run] [--at YYYY-MM-DD]
ASCII output.
"""
import argparse
import csv
import json
import sys
from decimal import Decimal, InvalidOperation
from pathlib import Path
from export_block_bundles import unit_key

WAREHOUSE = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(WAREHOUSE))
from ledger import record_decision as rd  # noqa: E402

KIND = "proposal"
# a proposal may carry the class it proposes (ledger/README.md); only disposition_as_filed maps to one of the three classes
CLASS_OF_FIX = {"disposition_as_filed": "as_filed"}
# ruling 24 held only `rounding` on a compacted bundle; review 2 (2026-12-01) holds every cause on a compacted bundle


def read_bundle(run, row):
    """Load only the real bundle identified by the evaluated finding."""
    check, _, source_id = row["finding_id"].partition(":")
    if check != "int_block_finding" or not source_id or row["unit_key"] != unit_key(source_id):
        raise ValueError("refused: bundle unit key does not match the finding id")
    path = Path(run) / "bundles" / "real" / (row["unit_key"] + ".json")
    try:
        bundle = json.loads(path.read_text(encoding="utf-8"), parse_float=Decimal)
    except FileNotFoundError:
        raise ValueError("refused: no bundle file %s" % path.name) from None
    if not isinstance(bundle, dict) or not isinstance(bundle.get("rows"), list) or any(
        not isinstance(r, dict) or type(r.get("i")) is not int for r in bundle["rows"]
    ):
        raise ValueError("refused: malformed bundle rows")
    return bundle


def check_difference(row, finding):
    """Refuses a line whose difference (what the agent saw) is not the finding's difference in the last build."""
    try:
        seen = Decimal(json.loads(finding["seen"])["difference"])
        shown = Decimal(row["difference"])
    except (KeyError, TypeError, ValueError, InvalidOperation):
        raise ValueError("refused: the difference of %s cannot be compared with the finding's seen" % row.get("finding_id"))
    if seen != shown:
        raise ValueError("refused: the bundle's difference %s is not the finding's difference today %s" % (shown, seen))


def check_bundle(row, bundle, finding):
    """Check the evidence and its numbers against the live finding."""
    if finding is None:
        raise ValueError("nothing recorded: finding %s is not in the last build's ledger_finding" % row["finding_id"])
    seen = json.loads(finding["seen"])
    for shown_key, seen_key in (("printed_total", "filed_value"), ("our_sum", "our_sum"), ("difference", "difference")):
        try:
            shown = Decimal(bundle["block"][shown_key])
            current = Decimal(seen[seen_key])
            if not shown.is_finite() or not current.is_finite():
                raise ValueError
        except (KeyError, TypeError, ValueError, InvalidOperation):
            raise ValueError("refused: %s cannot be compared with the finding's seen" % shown_key) from None
        if shown != current:
            raise ValueError("refused: bundle %s %s differs from the finding today %s" % (shown_key, shown, current))
    shown_rows = {r["i"] for r in bundle["rows"]}
    for field in ("rows", "fwd_rows", "rev_rows"):
        text = row.get(field)
        if text and any(int(index) not in shown_rows for index in text.split(",")):
            raise ValueError("refused: %s cites a row absent from the bundle" % field)


def read_proposals(run):
    with open(Path(run) / "block_proposals.tsv", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE, escapechar="\\"))


def run_id_of(run):
    return Path(run).resolve().name


def make_decision(row, run_id, finding, kind=KIND, at=None):
    """One proposal decision from an evaluated line. Refuses any kind other than proposal and any line where the orders disagree."""
    if kind != KIND:
        raise ValueError("refused: this script records only proposals, not %s" % kind)
    if row.get("agree") != "yes" or not row.get("cause") or not row.get("fix_kind"):
        raise ValueError("refused: fwd and rev do not agree on %s" % row.get("finding_id"))
    if finding is not None:
        check_difference(row, finding)
    reason = "probable cause: %s; proposed kind of fix: %s; confidence %s; %s" % (
        row["cause"], row["fix_kind"], row["confidence"], row.get("fwd_reason") or "")
    evidence = "printed rows %s of block bundle %s (run %s, orders fwd and rev agree)" % (
        row.get("rows") or "none", row["unit_key"], run_id)
    return rd.build(row["finding_id"], KIND, "agent:" + run_id, reason.strip(), finding, cls=CLASS_OF_FIX.get(row["fix_kind"]),
                    evidence=evidence, at=at)


def already_recorded(decision, store, hashes):
    lines, _ = rd.read_store(store, hashes)
    keys = ("finding_id", "kind", "by", "reason", "evidence")
    return any(all(e.get(k) == decision.get(k) for k in keys) for e in lines)


def record(run, store, hashes, lookup, dry_run=False, at=None):
    """Record the agreeing proposals of a run folder. lookup(finding_id) gives the finding (check, cik, seen) or None. Returns counts."""
    run_id = run_id_of(run)
    counts = {"lines": 0, "not_agreeing": 0, "held_compact": 0, "recorded": 0, "already": 0, "refused": 0}
    for row in read_proposals(run):
        counts["lines"] += 1
        if row.get("agree") != "yes":
            counts["not_agreeing"] += 1
            continue
        try:
            bundle = read_bundle(run, row)
            if any(r.get("k") == "member" and "cells" not in r for r in bundle["rows"]):
                counts["held_compact"] += 1
                print("HELD %s: cause %s on a bundle with compacted member rows" % (row.get("finding_id"), row.get("cause")))
                continue
            finding = lookup(row["finding_id"])
            check_bundle(row, bundle, finding)
            decision = make_decision(row, run_id, finding, at=at)
            if already_recorded(decision, store, hashes):
                counts["already"] += 1
                continue
            if dry_run:
                errs = rd.validate(decision, rd.kinds(), rd.classes())
                if errs:
                    raise ValueError("not valid: " + "; ".join(errs))
                print("dry run, nothing written: " + rd.line_text(decision))
            else:
                entry = rd.append(decision, store, hashes)
                print("recorded %s for %s" % (entry["decision_id"], entry["finding_id"]))
            counts["recorded"] += 1
        except ValueError as exc:
            counts["refused"] += 1
            print("REFUSED %s: %s" % (row.get("finding_id"), exc))
    return counts


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("run_folder", type=Path)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--at")
    args = ap.parse_args(argv)
    counts = record(args.run_folder, rd.STORE, rd.HASHES, lambda fid: rd.finding_from_db(fid, rd.DB), args.dry_run, args.at)
    print("lines %(lines)d, orders disagree %(not_agreeing)d, held (compact bundle) %(held_compact)d, recorded %(recorded)d, already recorded %(already)d, "
          "refused %(refused)d" % counts + (" (dry run: nothing written)" if args.dry_run else ""))
    return 1 if counts["refused"] else 0


if __name__ == "__main__":
    sys.exit(main())
