"""Text slice totals T9: re-read the raw replies of a block run (proposals/*.raw.txt) with the current parser.

A reply the parser now accepts is written as proposals/<unit>_<order>.json (validated by valid_block_reply); its raw file is
kept beside it, renamed to .raw.accepted.txt, so the resume rule of propose_rules.py no longer skips the unit as unanswered and
nothing is sent twice. Replies still rejected stay as .raw.txt. No request is sent; no key is read.

--check (2026-12-01, review 2 minor 6) writes and renames nothing. It re-parses every saved raw reply (.raw.txt and
.raw.accepted.txt) with the current parser and says whether the outcome is the saved one: a .raw.accepted.txt must parse to
the object in its .json, a .raw.txt must still be rejected. Replies accepted at send time were saved only as the parsed object
(no raw text kept), so they cannot be re-checked from their raw text; they are counted apart.

Usage: python reparse_block_raw.py <run_folder> [--check]
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from block_proposal_contract import parse_block_reply, valid_block_reply  # noqa: E402


def outcome(text):
    """(object, None) when the current parser and contract accept the reply, else (None, why)."""
    parsed, why = parse_block_reply(text)
    if parsed is None:
        return None, why
    bad = valid_block_reply(parsed)
    if bad is not None:
        return None, bad
    return parsed, None


def check(run):
    """Compares the current parser's outcome with the saved one. Writes nothing. Returns counts."""
    proposals = Path(run) / "proposals"
    counts = {"same": 0, "different": 0, "saved_without_raw": 0}
    for raw in sorted(proposals.glob("*.raw.accepted.txt")):
        stem = raw.name[: -len(".raw.accepted.txt")]
        parsed, why = outcome(raw.read_text(encoding="utf-8"))
        saved_path = proposals / f"{stem}.json"
        saved = json.loads(saved_path.read_text(encoding="utf-8")) if saved_path.exists() else None
        if parsed is not None and parsed == saved:
            counts["same"] += 1
        else:
            counts["different"] += 1
            print(f"DIFFERENT: {stem} was accepted, now {why or 'another object'}")
    for raw in sorted(proposals.glob("*.raw.txt")):
        if raw.name.endswith(".raw.accepted.txt"):
            continue
        stem = raw.name[: -len(".raw.txt")]
        parsed, why = outcome(raw.read_text(encoding="utf-8"))
        if parsed is None:
            counts["same"] += 1
        else:
            counts["different"] += 1
            print(f"DIFFERENT: {stem} was rejected, now accepted")
    raws = {p.name.split(".raw")[0] for p in proposals.glob("*.raw*.txt")}
    counts["saved_without_raw"] = sum(1 for p in proposals.glob("*.json") if p.stem not in raws)
    return counts


def reparse(run):
    """Writes the newly accepted replies as .json and renames their raw file. Returns (accepted, still rejected)."""
    proposals = Path(run) / "proposals"
    accepted = still = 0
    for raw in sorted(proposals.glob("*.raw.txt")):
        if raw.name.endswith(".raw.accepted.txt"):
            continue
        stem = raw.name[: -len(".raw.txt")]
        parsed, why = outcome(raw.read_text(encoding="utf-8"))
        if parsed is None:
            still += 1
            print(f"still rejected: {stem} ({why})")
            continue
        (proposals / f"{stem}.json").write_text(json.dumps(parsed, indent=1, ensure_ascii=False), encoding="utf-8")
        raw.rename(proposals / f"{stem}.raw.accepted.txt")
        accepted += 1
    return accepted, still


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("run_folder", type=Path)
    ap.add_argument("--check", action="store_true", help="report only: write and rename nothing")
    args = ap.parse_args(argv)
    if args.check:
        c = check(args.run_folder)
        print("check, nothing written: raw replies same %(same)d, different %(different)d; "
              "accepted replies saved without raw text (not re-checkable) %(saved_without_raw)d" % c)
        return 1 if c["different"] else 0
    accepted, still = reparse(args.run_folder)
    print(f"accepted {accepted}, still rejected {still}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
