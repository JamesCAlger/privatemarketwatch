"""The event log of the clearing loop (slice 7 Part 2 spec 3.2): one JSON line per segment per attempt in
<batch dir>/events.jsonl, written only through write_event / segment. Field names follow OpenTelemetry GenAI where one exists.

Nothing here calls a model or estimates a cost: the token and dollar fields stay null unless the caller sets them from an API's own
usage figures (cost_usd also needs the served model). Times are UTC ISO text with a Z. seconds_waiting is null when it was not
measured and a number (0.0 included) when it was; a reader must treat null as unknown, never as 0.

Robustness (fix round 1):
  - the lock file <batch dir>/events.jsonl.lock holds {"pid", "created"}; a lock older than STALE_LOCK_SECONDS whose pid is not alive
    is taken over, and each takeover is one line in <batch dir>/events.jsonl.takeovers ({"at", "old_pid", "old_created", "new_pid"}).
    The takeovers file is the record; the event rows carry no extra field.
  - a last line left without a newline (a killed writer) is terminated before the next append, so the new event is intact; the broken
    line stays in the file and read_events_report names it.
  - segment() times with the monotonic clock; ended_at is started_at plus the elapsed time, so a wall clock that steps cannot make
    ended_at precede started_at.
"""
from __future__ import annotations

import hashlib
import json
import math
import os
import sys
import time
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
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
_TOKEN_FIELDS = ("gen_ai.usage.input_tokens", "gen_ai.usage.output_tokens", "usage.cache_read_input_tokens",
                 "usage.cache_creation_input_tokens")
_LOCK_WAIT = 30.0
STALE_LOCK_SECONDS = 60.0  # a lock this old whose writer is gone is taken over
# keys segment() sets itself: a caller may not set them on the dict it yields
_OWN_KEYS = ("event_id", "batch_id", "segment", "name", "cik", "finding_id", "attempt", "code_commit", "started_at", "ended_at",
             "seconds_working")


class ClearingError(Exception):
    """A failure with a class from ERROR_CLASSES (timeout, usage_limit, ...), written to the event row by segment()."""

    def __init__(self, error_class, detail=""):
        super().__init__("%s: %s" % (error_class, detail) if detail else str(error_class))
        self.error_class = error_class
        self.detail = detail


def _wall() -> datetime:
    return datetime.now(timezone.utc)


def _fmt(dt) -> str:
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _parse(text, field) -> datetime:
    try:
        return datetime.fromisoformat(str(text).replace("Z", "+00:00"))
    except ValueError:
        raise ValueError("%s %r is not UTC ISO text with a Z" % (field, text))


def _event_id(line) -> str:
    body = {k: v for k, v in line.items() if k != "event_id"}
    return hashlib.sha256(json.dumps(body, sort_keys=True, ensure_ascii=True).encode("ascii")).hexdigest()[:16]


def _number(value, field, integer=False):
    if value is None:
        return None
    if isinstance(value, bool) or not isinstance(value, (int, float)) or (integer and not isinstance(value, int)):
        raise ValueError("%s must be %s, not %r" % (field, "a whole number" if integer else "a number", value))
    if not math.isfinite(value) or value < 0:
        raise ValueError("%s must be a finite number of 0 or more, not %r" % (field, value))
    return value


def _pid_alive(pid) -> bool:
    if not isinstance(pid, int) or pid <= 0:
        return False
    if os.name == "nt":
        import ctypes
        k32 = ctypes.windll.kernel32
        handle = k32.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            return k32.GetLastError() == 5  # access denied: it exists
        try:
            code = ctypes.c_ulong()
            return bool(k32.GetExitCodeProcess(handle, ctypes.byref(code))) and code.value == 259  # STILL_ACTIVE
        finally:
            k32.CloseHandle(handle)
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def _stale_lock(lock):
    """(text, pid, created) of a lock that may be taken over, else None."""
    try:
        text = Path(lock).read_text(encoding="ascii", errors="replace")
        mtime = os.path.getmtime(lock)
    except OSError:
        return None
    pid, created = None, mtime
    try:
        data = json.loads(text)
        pid, created = data.get("pid"), float(data.get("created"))
    except (ValueError, TypeError, AttributeError):
        pass
    if time.time() - created <= STALE_LOCK_SECONDS or _pid_alive(pid):
        return None
    return text, pid, created


def _take_over(lock, takeovers) -> bool:
    found = _stale_lock(lock)
    if found is None:
        return False
    text, pid, created = found
    try:
        if Path(lock).read_text(encoding="ascii", errors="replace") != text:
            return False
        moved = Path(str(lock) + ".stale.%d" % os.getpid())
        os.replace(lock, moved)
    except OSError:
        return False
    try:
        os.unlink(moved)
    except OSError:
        pass
    record = {"at": _fmt(_wall()), "old_pid": pid, "old_created": created, "new_pid": os.getpid()}
    with open(takeovers, "ab") as f:
        f.write((json.dumps(record, sort_keys=True) + "\n").encode("ascii"))
    return True


def _acquire(lock, takeovers) -> int:
    deadline = time.monotonic() + _LOCK_WAIT
    while True:
        try:
            fd = os.open(str(lock), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.write(fd, json.dumps({"pid": os.getpid(), "created": time.time()}).encode("ascii"))
            return fd
        except (FileExistsError, PermissionError):  # Windows: PermissionError while a delete is pending
            if _take_over(lock, takeovers):
                continue
            if time.monotonic() > deadline:
                raise ValueError("nothing written: %s is held (another writer, or a stale lock)" % lock)
            time.sleep(0.02)


def _release(fd, lock):
    os.close(fd)
    for _ in range(100):
        try:
            os.unlink(lock)
            return
        except FileNotFoundError:
            return
        except PermissionError:
            time.sleep(0.02)
    os.unlink(lock)


def write_event(batch_dir, **fields) -> dict:
    """Validate and append one event line to <batch_dir>/events.jsonl (under a lock file); returns the line written.
    seconds_waiting is null unless given (never defaulted to 0) and may not exceed the elapsed time; seconds_working is
    ended - started - seconds_waiting (never negative) unless given."""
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
    for k in _TOKEN_FIELDS:
        _number(line[k], k, integer=True)
    _number(line["cost_usd"], "cost_usd")
    if line["cost_usd"] is not None and not line["gen_ai.response.model"]:
        raise ValueError("cost_usd needs gen_ai.response.model (the served model)")
    elapsed = (ended - started).total_seconds()
    waiting = _number(line["seconds_waiting"], "seconds_waiting")
    if waiting is not None and waiting > elapsed + 0.002:
        raise ValueError("seconds_waiting %r is longer than the elapsed time %r" % (waiting, elapsed))
    working = _number(line["seconds_working"], "seconds_working")
    if working is None:
        line["seconds_working"] = round(max(0.0, elapsed - (waiting or 0.0)), 3)
    line["event_id"] = _event_id(line)
    data = (json.dumps(line, sort_keys=True, ensure_ascii=True) + "\n").encode("ascii")
    bdir = Path(batch_dir)
    bdir.mkdir(parents=True, exist_ok=True)
    path, lock = bdir / FILE_NAME, bdir / (FILE_NAME + ".lock")
    fd = _acquire(lock, bdir / (FILE_NAME + ".takeovers"))
    try:
        if path.exists() and path.stat().st_size > 0:
            with open(path, "rb") as f:
                f.seek(-1, os.SEEK_END)
                if f.read(1) != b"\n":
                    data = b"\n" + data  # a broken last line: end it first, so this event is intact
        with open(path, "ab") as f:
            f.write(data)
    finally:
        _release(fd, lock)
    return line


class _Extra(dict):
    """The dict segment() yields: refuses at once a key that segment() sets itself or that is no event field."""

    def __setitem__(self, key, value):
        if key in _OWN_KEYS:
            raise ValueError("segment() sets %r itself: pass it as an argument, not in the yielded dict" % key)
        if key not in FIELDS:
            raise ValueError("unknown field: %r" % key)
        super().__setitem__(key, value)

    def update(self, *a, **k):
        for key, value in dict(*a, **k).items():
            self[key] = value

    def __ior__(self, other):
        self.update(other)
        return self

    def setdefault(self, key, default=None):
        if key not in self:
            self[key] = default
        return self[key]


@contextmanager
def segment(batch_dir, *, batch_id, segment, name=None, cik=None, finding_id=None, attempt=None, code_commit=None):
    """Time one segment and write its event on exit. Yields a dict the caller fills (outcome, seconds_waiting, tokens, model
    names, cost_usd, prompt_sha256, ...). On an exception it writes outcome 'error' with the exception's error_class attribute
    (else 'exception') and re-raises the ORIGINAL exception (a failure to write the error row is added to it as a note, or
    printed to stderr). A normal exit with no outcome set is a ValueError. Durations use the monotonic clock."""
    extra = _Extra()
    start = _wall()
    t0 = time.monotonic()

    def _times():
        elapsed = time.monotonic() - t0
        return _fmt(start), _fmt(start + timedelta(seconds=elapsed)), elapsed

    def _write(elapsed, s, e, **more):
        waiting = extra.get("seconds_waiting")
        row = {k: v for k, v in extra.items() if k not in ("outcome", "error_class", "error_detail", "seconds_working")}
        row.update(more)
        working = None if waiting is None or not isinstance(waiting, (int, float)) else max(0.0, elapsed - waiting)
        if working is None:
            working = elapsed
        return write_event(batch_dir, batch_id=batch_id, segment=segment, name=name, cik=cik, finding_id=finding_id,
                           attempt=attempt, code_commit=code_commit, started_at=s, ended_at=e,
                           seconds_working=round(working, 3), **row)

    try:
        yield extra
    except BaseException as exc:
        s, e, elapsed = _times()
        eclass = getattr(exc, "error_class", None)
        if eclass not in ERROR_CLASSES:
            eclass = "exception"
        detail = (getattr(exc, "detail", None) or str(exc) or type(exc).__name__)
        detail = str(detail).encode("ascii", "replace").decode("ascii")[:500]
        try:
            _write(elapsed, s, e, outcome="error", error_class=eclass, error_detail=detail)
        except Exception as werr:  # noqa: BLE001 - the original exception must survive
            msg = "event row for segment %r was not written: %s" % (segment, str(werr).encode("ascii", "replace").decode("ascii"))
            if hasattr(exc, "add_note"):
                exc.add_note(msg)
            else:
                print(msg, file=sys.stderr)
        raise
    s, e, elapsed = _times()
    if "outcome" not in extra:
        raise ValueError("segment %r: the yielded dict has no outcome" % segment)
    _write(elapsed, s, e, outcome=extra["outcome"], error_class=extra.get("error_class"), error_detail=extra.get("error_detail"))


def read_events_report(batch_dir):
    """(rows, bad_lines): every good line of <batch_dir>/events.jsonl as a dict in file order, and the 1-based numbers of the lines
    that are not a JSON object (a broken or unreadable line). Blank lines are skipped. Never raises on file content."""
    path = Path(batch_dir) / FILE_NAME
    if not path.exists():
        return [], []
    rows, bad = [], []
    for n, raw in enumerate(path.read_bytes().split(b"\n"), start=1):
        if not raw.strip():
            continue
        try:
            obj = json.loads(raw.decode("ascii"))
        except (ValueError, UnicodeDecodeError):
            bad.append(n)
            continue
        if isinstance(obj, dict):
            rows.append(obj)
        else:
            bad.append(n)
    return rows, bad


def read_events(batch_dir) -> list:
    """The good rows of <batch_dir>/events.jsonl as dicts, in file order (no file: []). Broken lines are skipped, not raised;
    read_events_report names them."""
    return read_events_report(batch_dir)[0]


def missing(events, expected) -> list:
    """The (segment, name, finding_id, attempt) tuples of expected that no event row has, in the order given."""
    have = {(e.get("segment"), e.get("name"), e.get("finding_id"), e.get("attempt")) for e in events}
    return [tuple(x) for x in expected if tuple(x) not in have]
