"""The ledger-clearing loop's plain code (slice 7 Part 2). facts.py holds every query against a build database; settings.py the
thresholds (settings.json). Nothing here calls a model, records a decision or clears a finding."""
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[2]
