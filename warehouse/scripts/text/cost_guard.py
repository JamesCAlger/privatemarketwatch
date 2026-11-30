"""Text slice C task C7: the running cost stop of propose_rules.py (every kind). Standard library only, so a test can drive it.

The prices are USD per million tokens (the figures the last line of propose_rules.py always used). CostGuard adds the tokens of each
finished request (under a lock: the workers share it) and says when the ceiling is reached; after that no further request is sent.
Requests already in flight when the ceiling is reached finish and are counted, so the final cost can pass the ceiling by at most
(workers x the cost of one request). The guard knows nothing about the API key or the model.
"""
import threading

INPUT_USD_PER_MTOK = 2.0
OUTPUT_USD_PER_MTOK = 10.0
CACHE_READ_USD_PER_MTOK = 0.10  # prompt caching (kind class): a cached system prompt read back
CACHE_WRITE_USD_PER_MTOK = 2.50  # 1.25 x input, the 5-minute cache write
DEFAULT_MAX_USD = 4.50


def cost_usd(tokens_in, tokens_out, cache_read=0, cache_write=0):
    """tokens_in is the UNCACHED input (the API's usage.input_tokens); cached tokens are counted apart."""
    return (tokens_in * INPUT_USD_PER_MTOK + tokens_out * OUTPUT_USD_PER_MTOK
            + cache_read * CACHE_READ_USD_PER_MTOK + cache_write * CACHE_WRITE_USD_PER_MTOK) / 1e6


class CostGuard:
    def __init__(self, max_usd=DEFAULT_MAX_USD, spent_usd=0.0):
        self.max_usd = float(max_usd)
        self.spent = float(spent_usd)  # includes what earlier invocations on the same run folder already cost
        self._lock = threading.Lock()

    def add(self, tokens_in, tokens_out, cache_read=0, cache_write=0):
        with self._lock:
            self.spent += cost_usd(tokens_in, tokens_out, cache_read, cache_write)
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
            total += cost_usd(int(r["in"] or 0), int(r["out"] or 0), int(r.get("cache_read") or 0), int(r.get("cache_write") or 0))
    return total
