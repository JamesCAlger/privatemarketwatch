"""Write the CI fixture's small side-observations store (slice 6 S10c). Fixture data only: it writes ONLY into this folder
(ci/fixture/ledger/side_observations.jsonl and side_observation_hashes.txt), never the real store, and only when neither
file exists.

Usage (from the repository root):
  warehouse\\.venv\\Scripts\\python.exe warehouse\\ci\\fixture\\ledger\\make_side_observation_store.py

Two invented observations on fixture rows, each line through the record script's own validation and append
(record_observation.append), with its hash: one raised and left to_confirm (so the side-observation finding source has one
row in the fixture build), and one raised then rejected with a reason (it stays in the store and leaves the finding source).
tests/ci_fixture_expected_ledger.sql states the state the open one gets. The ids are hashes of the date, the raiser and
the text, so they do not change from build to build.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2]))

from ledger import record_observation as ro  # noqa: E402

STORE = HERE / "side_observations.jsonl"
HASHES = HERE / "side_observation_hashes.txt"
AT = "2026-12-15"
BY = "agent:fixture-run"

OPEN = ro.raised(BY, "0000000001", "Fixture: c-41's principal (1,210) is about ten times its fair value (120); a likely scale "
                 "error in the invented filing. Raised to exercise the side-observation finding source.",
                 "ci/README.md (the fixture's check findings)", rows="2026-03-31, one row: c-41", at=AT)
REJECTED = ro.raised(BY, "0000000002", "Fixture: c-2's cost is filed in euros; the fund may report in euros throughout. Raised "
                     "to exercise a rejection.", "ci/README.md (the fixture's check findings)", rows="2026-03-31, one row: c-2",
                     at=AT)


def main() -> int:
    if STORE.exists() or HASHES.exists():
        print("the fixture side-observations store exists; delete both files first (fixture data only)")
        return 1
    for entry in (OPEN, REJECTED, ro.rejected(REJECTED["observation_id"], "owner", "fixture: not an error, a rejection on "
                                                 "purpose", at=AT)):
        written = ro.append(entry, STORE, HASHES)
        print("recorded %s %s %s" % (written["line_id"][:12], written["state"], written["observation_id"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
