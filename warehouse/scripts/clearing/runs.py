"""Where a clearing batch keeps its records (slice 7 Part 2 spec 3.2): the run record under runs/ (committed with a batch) and
the scratch copies under target/scratch/ (never committed).

    runs/<batch>/events.jsonl                          the event log (events.py)
    runs/<batch>/<finding dir>/attempt_<n>/            one attempt's record
    target/scratch/<batch>/<cik>/baseline|rebuild      a fund's baseline or rebuilt database
    target/scratch/<batch>/<cik>/trial/<finding dir>/attempt_<n>   one trial build
"""
from __future__ import annotations

import re
from pathlib import Path

from . import WAREHOUSE

RUNS = WAREHOUSE / "runs"
SCRATCH = WAREHOUSE / "target" / "scratch"
_FINDING = re.compile(r"[A-Za-z0-9_.\-:]+")
_KINDS = ("baseline", "rebuild", "trial")
_RESERVED = {"CON", "PRN", "AUX", "NUL"} | {"COM%d" % i for i in range(1, 10)} | {"LPT%d" % i for i in range(1, 10)}


def _windows_safe(name, what):
    """A folder name Windows can create: no reserved device name (with or without an extension), no trailing dot or space."""
    if name.endswith((".", " ")) or name.split(".")[0].upper() in _RESERVED:
        raise ValueError("%s %r is a reserved Windows name or ends in a dot or space" % (what, name))
    return name


def finding_dir_name(finding_id) -> str:
    """check:id -> check__id (a colon is not a valid folder character on Windows). Any other character outside
    [A-Za-z0-9_.-:] is a ValueError, as is a name made of dots only (a path step)."""
    s = str(finding_id)
    if not _FINDING.fullmatch(s) or set(s) <= {"."}:
        raise ValueError("finding id %r has a character outside [A-Za-z0-9_.-:]" % s)
    name = s.replace(":", "__")
    if ".." in name:
        raise ValueError("finding id %r holds '..'" % s)
    return _windows_safe(name, "finding id")


def _part(value, what) -> str:
    s = str(value)
    if not re.fullmatch(r"[A-Za-z0-9_.\-]+", s) or ".." in s or set(s) <= {"."}:
        raise ValueError("%s %r is not a plain folder name" % (what, s))
    return _windows_safe(s, what)


def batch_dir(batch_id, root=RUNS) -> Path:
    return Path(root) / _part(batch_id, "batch id")


def attempt_dir(batch_id, finding_id, attempt, root=RUNS) -> Path:
    return batch_dir(batch_id, root) / finding_dir_name(finding_id) / ("attempt_%d" % int(attempt))


def scratch_dir(batch_id, cik, kind, finding_id=None, attempt=None) -> Path:
    """target/scratch/<batch_id>/<cik>/<kind>; kind trial adds <finding dir>/attempt_<n> and needs both."""
    if kind not in _KINDS:
        raise ValueError("kind %r is not one of %s" % (kind, _KINDS))
    base = SCRATCH / _part(batch_id, "batch id") / _part(cik, "cik")
    if kind != "trial":
        if finding_id is not None or attempt is not None:
            raise ValueError("finding_id and attempt belong to kind 'trial' only")
        return base / kind
    if finding_id is None or attempt is None:
        raise ValueError("kind 'trial' needs finding_id and attempt")
    return base / "trial" / finding_dir_name(finding_id) / ("attempt_%d" % int(attempt))
