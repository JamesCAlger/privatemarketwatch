"""The event log of the clearing loop (slice 7 Part 2 spec 3.2): one JSON line per segment per attempt in
<batch dir>/events.jsonl, written only through write_event / segment. Field names follow OpenTelemetry GenAI where one exists.

Nothing here calls a model or estimates a cost: the token and dollar fields stay null unless the caller sets them from an API's own
usage figures. Times are UTC ISO text with a Z.
"""
from __future__ import annotations

import hashlib
import json
import os
import time
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path

SEGMENTS = ("pick", "baseline_build", "investigate", "trial_build", "gate", "signature", "judge", "route", "fund_rebuild",
            "full_build")
ERROR_CLASSES = ("timeout", "usage_limit", "unreadable_answer", "model_mismatch", "build_failed", "exception")
FIELDS = ("event_id", "batch_id", "cik", "finding_id", "attempt", "segment", "name", "started_at", "ended_at", "seconds_working",
          "seconds_waiting", "outcome", "error_class", "error_detail", "gen_ai.provider.name", "gen_ai.request.model",
          "gen_ai.response.model", "gen_ai.usage.input_tokens", "gen_ai.usage.output_tokens",
          "usage.cache_read_input_tokens", "usage.cache_creation_input_tokens", "cost_usd", "prompt_sha256", "code_commit")
FILE_NAME = "events.jsonl"
_REQUIRED = ("batch_id", "segment", "outcome", "started_at", "ended_at")
_LOCK_WAIT = 30.0


class ClearingError(Exception):
    """A failure with a class from ERROR_CLASSES (timeout, usage_limit, ...), written to the event row by segment()."""

    def __init__(self, error_class, detail=""):
        super().__init__("%s: %s" % (error_class, detail) if detail else str(error_class))
        self.error_class = error_class
        self.detail = detail


def _now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _parse(text, field) -> datetime:
    try:
        return datetime.fromisoformat(str(text).replace("Z", "+00:00"))
    except ValueError:
        raise ValueError("%s %r is not UTC ISO text with a Z" % (field, text))


def _event_id(line) -> str:
    body = {k: v for k, v in line.items() if k != "event_id"}
    return hashlib.sha256(json.dumps(body, sort_keys=True, ensure_ascii=True).encode("ascii")).hexdigest()[:16]


def write_event(batch_dir, **fields) -> dict:
    """Validate and append one event line to <batch_dir>/events.jsonl (under a lock file); returns the line written.
    seconds_working is ended - started - seconds_waiting (never negative) unless given; seconds_waiting defaults to 0.0."""
    unknown = sorted(set(fields) - set(FIELDS))
    if unknown:
        raise ValueError("unknown field(s): %s" % unknown)
    absent = [k for k in _REQUIRED if fields.get(k) in (None, "")]
    if absent:
        raise ValueError("required field(s) missing: %s" % absent)
    if fields["segment"] not in SEGMENTS:
        raise ValueError("segment %r is not one of %s" % (fields["segment"], SEGMENTS))
    outcome, eclass = fields["outcome"], fields.get("error_class")
    if (outcome == "error") != (eclass is not None):
        raise ValueError("error_class is set if and only if outcome is 'error' (outcome %r, error_class %r)" % (outcome, eclass))
    if eclass is not None and eclass not in ERROR_CLASSES:
        raise ValueError("error_class %r is not one of %s" % (eclass, ERROR_CLASSES))
    started, ended = _parse(fields["started_at"], "started_at"), _parse(fields["ended_at"], "ended_at")
    if ended < started:
        raise ValueError("ended_at is before started_at")
    line = {k: fields.get(k) for k in FIELDS}
    waiting = fields.get("seconds_waiting")
    line["seconds_waiting"] = 0.0 if waiting is None else float(waiting)
    if fields.get("seconds_working") is None:
        line["seconds_working"] = round(max(0.0, (ended - started).total_seconds() - line["seconds_waiting"]), 3)
    if line["seconds_working"] < 0 or line["seconds_waiting"] < 0:
        raise ValueError("seconds_working and seconds_waiting must not be negative")
    line["event_id"] = _event_id(line)
    text = json.dumps(line, sort_keys=True, ensure_ascii=True)
    bdir = Path(batch_dir)
    bdir.mkdir(parents=True, exist_ok=True)
    path, lock = bdir / FILE_NAME, bdir / (FILE_NAME + ".lock")
    deadline = time.monotonic() + _LOCK_WAIT
    while True:
        try:
            fd = os.open(str(lock), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            break
        except FileExistsError:
            if time.monotonic() > deadline:
                raise ValueError("nothing written: %s is held (another writer, or a stale lock)" % lock)
            time.sleep(0.05)
    try:
        with open(path, "a", encoding="ascii", newline="\n") as f:
            f.write(text + "\n")
    finally:
        os.close(fd)
        os.unlink(lock)
    return line


@contextmanager
def segment(batch_dir, *, batch_id, segment, name=None, cik=None, finding_id=None, attempt=None, code_commit=None):
    """Time one segment and write its event on exit. Yields a dict the caller fills (outcome, seconds_waiting, tokens, model
    names, cost_usd, prompt_sha256, ...). On an exception it writes outcome 'error' with the exception's error_class attribute
    (else 'exception') and re-raises. A normal exit with no outcome set is a ValueError."""
    extra: dict = {}
    started = _now()
    try:
        yield extra
    except BaseException as exc:
        eclass = getattr(exc, "error_class", None)
        if eclass not in ERROR_CLASSES:
            eclass = "exception"
        detail = (getattr(exc, "detail", None) or str(exc) or type(exc).__name__)
        detail = detail.encode("ascii", "replace").decode("ascii")[:500]
        row = {k: v for k, v in extra.items() if k not in ("outcome", "error_class", "error_detail")}
        write_event(batch_dir, batch_id=batch_id, segment=segment, name=name, cik=cik, finding_id=finding_id, attempt=attempt,
                    code_commit=code_commit, started_at=started, ended_at=_now(), outcome="error", error_class=eclass,
                    error_detail=detail, **row)
        raise
    write_event(batch_dir, batch_id=batch_id, segment=segment, name=name, cik=cik, finding_id=finding_id, attempt=attempt,
                code_commit=code_commit, started_at=started, ended_at=_now(), **extra)


def read_events(batch_dir) -> list:
    """Every line of <batch_dir>/events.jsonl as a dict, in file order; no file is an empty list."""
    path = Path(batch_dir) / FILE_NAME
    if not path.exists():
        return []
    return [json.loads(t) for t in path.read_text(encoding="ascii").splitlines() if t.strip()]


def missing(events, expected) -> list:
    """The (segment, name, finding_id, attempt) tuples of expected that no event row has, in the order given."""
    have = {(e.get("segment"), e.get("name"), e.get("finding_id"), e.get("attempt")) for e in events}
    return [tuple(x) for x in expected if tuple(x) not in have]
