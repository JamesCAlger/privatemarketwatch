"""Text slice totals T9: re-read the raw replies of a block run (proposals/*.raw.txt) with the current parser.

A reply the parser now accepts is written as proposals/<unit>_<order>.json (validated by valid_block_reply); its raw file is
kept beside it, renamed to .raw.accepted.txt, so the resume rule of propose_rules.py no longer skips the unit as unanswered and
nothing is sent twice. Replies still rejected stay as .raw.txt. No request is sent; no key is read.

Usage: python reparse_block_raw.py <run_folder>
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from block_proposal_contract import parse_block_reply, valid_block_reply  # noqa: E402

proposals = Path(sys.argv[1]) / "proposals"
accepted = still = 0
for raw in sorted(proposals.glob("*.raw.txt")):
    stem = raw.name[: -len(".raw.txt")]
    parsed, why = parse_block_reply(raw.read_text(encoding="utf-8"))
    if parsed is None or valid_block_reply(parsed) is not None:
        still += 1
        print(f"still rejected: {stem} ({why or valid_block_reply(parsed)})")
        continue
    (proposals / f"{stem}.json").write_text(json.dumps(parsed, indent=1, ensure_ascii=False), encoding="utf-8")
    raw.rename(proposals / f"{stem}.raw.accepted.txt")
    accepted += 1
print(f"accepted {accepted}, still rejected {still}")
