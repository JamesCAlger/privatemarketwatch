"""The gate runner of the clearing loop (slice 7 Part 2, plan Task 9). Plain code; no model is called.

    GateResult(gate, result, evidence)        result is pass, fail or not_applicable; evidence a JSON-safe dict
    gate(gate_id)                             decorator: names a gate function (fn.gate_id)
    run_gates(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt, name_prefix="") -> list[GateResult]
    all_passed(results) -> bool               True only when every result is pass (not_applicable is not a pass)

run_gates runs every gate in order, also after a failure, and writes one event row per gate (segment "gate", name name_prefix +
the gate id, outcome the result). A gate that raises, or returns anything but a GateResult with one of RESULTS, is a fail with
evidence {"error": "<type>: <message>"} and its event row has outcome "error", error_class "exception". A gate never reads as passed
on input that was not measured: that is the gate functions' own rule (gates_fix.py, gates_close.py); here nothing turns into a pass.
"""
from __future__ import annotations

import dataclasses
from dataclasses import dataclass, field

from . import events

RESULTS = ("pass", "fail", "not_applicable")


@dataclass
class GateResult:
    gate: str
    result: str
    evidence: dict = field(default_factory=dict)

    def __post_init__(self):
        if self.result not in RESULTS:
            raise ValueError(f"gate {self.gate}: result {self.result!r} is not one of {', '.join(RESULTS)}")


def gate(gate_id: str):
    """Names a gate function: run_gates and the selection by id (gates_fix.select) read fn.gate_id."""
    def mark(fn):
        fn.gate_id = gate_id
        return fn
    return mark


def gate_id(fn) -> str:
    gid = getattr(fn, "gate_id", None)
    if not isinstance(gid, str) or not gid:
        raise ValueError(f"{fn!r} has no gate_id: name it with @gates.gate(...)")
    return gid


def _ascii(text) -> str:
    return str(text).encode("ascii", "replace").decode("ascii")


def run_gates(gate_functions, ctx, *, batch_dir, batch_id, cik, finding_id, attempt, name_prefix="") -> list[GateResult]:
    """Runs every gate function on ctx in order; one event row per gate. Returns the results in the same order."""
    ids = [gate_id(fn) for fn in gate_functions]  # every function is named before anything runs or is written
    results = []
    for fn, gid in zip(gate_functions, ids):
        with events.segment(batch_dir, batch_id=batch_id, segment="gate", name=name_prefix + gid, cik=cik,
                            finding_id=finding_id, attempt=attempt) as ev:
            try:
                res = fn(ctx)
                if not isinstance(res, GateResult):
                    raise TypeError(f"gate {gid} returned {type(res).__name__}, not a GateResult")
                if res.gate != gid:
                    raise ValueError(f"gate {gid} returned a result named {res.gate!r}")
                if res.result not in RESULTS:
                    raise ValueError(f"gate {gid} returned result {res.result!r}")
                ev["outcome"] = res.result
            except Exception as exc:  # noqa: BLE001 - a gate that raises is a failed gate, recorded, and the next gate runs
                detail = _ascii(f"{type(exc).__name__}: {exc}")
                res = GateResult(gid, "fail", {"error": detail})
                ev["outcome"] = "error"
                ev["error_class"] = "exception"
                ev["error_detail"] = detail[:500]
        results.append(res)
    return results


def as_dict(result: GateResult) -> dict:
    return dataclasses.asdict(result)


def all_passed(results) -> bool:
    """True only when results is not empty and every result (a GateResult or its dict) is 'pass'. not_applicable is not a pass
    (plan decision 5): a closure or fix with one not_applicable gate is not passed."""
    results = list(results or [])
    if not results:
        return False
    for r in results:
        value = r.result if isinstance(r, GateResult) else (r.get("result") if isinstance(r, dict) else None)
        if value != "pass":
            return False
    return True
