"""The request server of the investigating agent (slice 7 Part 2, spec 6.1 and 6.3). The agent has no other way to more material
than a request; each request is checked against an allow-list, answered from the fund's own filings and baseline rows, and written
with its answer to served_dir/NNN.json (the trace). An in-process function: no socket, no network.

    serve(request, *, cik, accessions_allowed, baseline_db, filed_dir, served_dir) -> dict

Kinds (the keys are exactly these, none missing, none extra):
    filing_rows   accession, row_from, row_to           document rows of one filing, read from the filed layer's
                                                        cik=<cik>/accession=<a>/document_row.parquet (at most 200)
    filing_text   accession, contains                   text blocks and footnotes holding the text (at most 20)
    fund_rows     report_date [, issuer_contains]       the fund's observation rows in the baseline build (at most 200)
Every refusal is {"refused": "<why>"}. A capped answer carries "truncated": true when there was more than the cap. An accession is
served only when it is in accessions_allowed (all the fund's filings, not only the finding's) and is a folder under
filed_dir/cik=<cik>; cik must be ten digits and accessions_allowed a collection of texts (one text is refused). A request that fails
while it is answered is traced with its error and the original error is raised (a failure of that trace is added to it as a note).
An accession reaches a path only after it matches ^[A-Za-z0-9_.-]+$ and is not '.' or '..'.
"""
from __future__ import annotations

import datetime
import json
import re
from pathlib import Path

from . import facts

MAX_ROWS = 200
MAX_TEXT = 20
KINDS = {
    "filing_rows": ({"kind", "accession", "row_from", "row_to"}, set()),
    "filing_text": ({"kind", "accession", "contains"}, set()),
    "fund_rows": ({"kind", "report_date"}, {"issuer_contains"}),
}
_ACCESSION = re.compile(r"^[A-Za-z0-9_.-]+$")
_DATE = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}")
_CIK = re.compile(r"[0-9]{10}")


def _refuse(why: str) -> dict:
    return {"refused": why}


def _whole(value) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _fund_filing(filed_dir, cik, accession) -> Path:
    return Path(filed_dir) / f"cik={cik}" / f"accession={accession}"


def _check(request, cik, accessions_allowed, filed_dir) -> str | None:
    """Why the request is refused, or None."""
    if not isinstance(request, dict):
        return "the request must be an object"
    kind = request.get("kind")
    if not isinstance(kind, str) or kind not in KINDS:
        return f"unknown kind {kind!r}; the kinds are {sorted(KINDS)}"
    required, optional = KINDS[kind]
    keys = set(request)
    if required - keys:
        return f"missing keys {sorted(required - keys)} for {kind}"
    if keys - required - optional:
        return f"unknown keys {sorted(map(str, keys - required - optional))} for {kind}"
    if "accession" in request:
        acc = request["accession"]
        if (not isinstance(acc, str) or not _ACCESSION.fullmatch(acc) or acc in (".", "..") or acc not in accessions_allowed
                or not _fund_filing(filed_dir, cik, acc).is_dir()):
            return "that accession is not one of this fund's filings"
    if kind == "filing_rows":
        a, b = request["row_from"], request["row_to"]
        if not (_whole(a) and _whole(b)):
            return "row_from and row_to must be whole numbers"
        if b < a:
            return "row_to must not be below row_from"
    if kind == "filing_text":
        if not isinstance(request["contains"], str) or not request["contains"].strip():
            return "contains must be non-empty text"
    if kind == "fund_rows":
        date = request["report_date"]
        if not isinstance(date, str) or not _DATE.fullmatch(date):
            return "report_date must be YYYY-MM-DD"
        try:
            datetime.date.fromisoformat(date)
        except ValueError:
            return "report_date must be a real date"
        if not isinstance(request.get("issuer_contains", ""), str):
            return "issuer_contains must be text"
    return None


def _capped(key: str, got: list, cap: int) -> dict:
    """The answer with at most cap items and truncated true when there were more (the query is asked for cap + 1)."""
    return {key: got[:cap], "truncated": len(got) > cap}


def _answer(request, cik, baseline_db, filed_dir) -> dict:
    kind = request["kind"]
    if kind == "filing_rows":
        parquet = _fund_filing(filed_dir, cik, request["accession"]) / "document_row.parquet"
        if not parquet.is_file():
            return _refuse("that filing has no document rows")
        got = facts.filed_document_rows(parquet, request["row_from"], request["row_to"], MAX_ROWS + 1)
        return _capped("rows", got, MAX_ROWS)
    con = facts.open_db(baseline_db)
    try:
        if kind == "filing_text":
            return _capped("matches", facts.filing_text(con, request["accession"], request["contains"], MAX_TEXT + 1), MAX_TEXT)
        got = facts.fund_rows(con, cik, request["report_date"], request.get("issuer_contains", ""), MAX_ROWS + 1)
        return _capped("rows", got, MAX_ROWS)
    finally:
        con.close()


_TRACE_NAME = re.compile(r"([0-9]+)\.json")
_TRACE_TRIES = 1000


def _trace(served_dir: Path, request, answer: dict) -> Path:
    """Writes request and answer to the next free served_dir/NNN.json (3 digits at least, more past 999). The file is created
    exclusively: a name another serve took first is skipped, never overwritten."""
    served_dir.mkdir(parents=True, exist_ok=True)
    text = json.dumps({"request": request, "answer": answer}, indent=1, default=str) + "\n"  # ensure_ascii: an ASCII file
    numbers = [int(m.group(1)) for m in (_TRACE_NAME.fullmatch(p.name) for p in served_dir.iterdir()) if m]
    n = 1 + max(numbers or [0])
    for _ in range(_TRACE_TRIES):
        path = served_dir / f"{n:03d}.json"
        try:
            with open(path, "x", encoding="ascii") as fh:
                fh.write(text)
            return path
        except FileExistsError:
            n += 1
    raise RuntimeError(f"no free trace name in {served_dir} after {_TRACE_TRIES} tries")


def serve(request, *, cik, accessions_allowed, baseline_db, filed_dir, served_dir) -> dict:
    """Answers one request from the allow-list, writes request and answer to served_dir/NNN.json, returns the answer."""
    allowed = None
    if accessions_allowed is not None and not isinstance(accessions_allowed, (str, bytes)):
        try:
            allowed = list(accessions_allowed)
        except TypeError:  # not a collection (a number, say): refused below like a text
            allowed = None
    if not isinstance(cik, str) or not _CIK.fullmatch(cik):
        why = "the fund's cik must be ten digits"
    elif allowed is None or not all(isinstance(a, str) for a in allowed):
        why = "accessions_allowed must be a collection of accession texts, not one text"
    else:
        why = _check(request, cik, set(allowed), filed_dir)
    if why:
        answer = _refuse(why)
    else:
        try:
            answer = _answer(request, cik, baseline_db, filed_dir)
        except Exception as exc:
            try:
                _trace(Path(served_dir), request, {"error": f"{type(exc).__name__}: {exc}"})
            except Exception as trace_exc:  # noqa: BLE001 - the original error is the one raised
                exc.add_note(f"the trace of this request could not be written: {type(trace_exc).__name__}: {trace_exc}")
            raise
    _trace(Path(served_dir), request, answer)
    return answer
