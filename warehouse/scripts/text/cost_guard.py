"""Text slice C task C7: the running cost stop of propose_rules.py (every kind). Standard library only, so a test can drive it.

The prices are USD per million tokens (the figures the last line of propose_rules.py always used). CostGuard adds the tokens of each
finished request (under a lock: the workers share it) and says when the ceiling is reached; after that no further request is sent.
Requests already in flight when the ceiling is reached finish and are counted, so the final cost can pass the ceiling by at most
(workers x the cost of one request). The guard knows nothing about the API key or the model.
"""
import threading

INPUT_USD_PER_MTOK = 2.0
OUTPUT_USD_PER_MTOK = 10.0
DEFAULT_MAX_USD = 4.50


def cost_usd(tokens_in, tokens_out):
    return tokens_in * INPUT_USD_PER_MTOK / 1e6 + tokens_out * OUTPUT_USD_PER_MTOK / 1e6


class CostGuard:
    def __init__(self, max_usd=DEFAULT_MAX_USD, spent_usd=0.0):
        self.max_usd = float(max_usd)
        self.spent = float(spent_usd)  # includes what earlier invocations on the same run folder already cost
        self._lock = threading.Lock()

    def add(self, tokens_in, tokens_out):
        with self._lock:
            self.spent += cost_usd(tokens_in, tokens_out)
            return self.spent

    def reached(self):
        with self._lock:
            return self.spent >= self.max_usd


def spent_in_usage_csv(path):
    """USD already recorded in an earlier usage.csv of the run folder (0 if none)."""
    import csv
    import os
    if not os.path.exists(path):
        return 0.0
    total = 0.0
    with open(path, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f):
            total += cost_usd(int(r["in"] or 0), int(r["out"] or 0))
    return total
