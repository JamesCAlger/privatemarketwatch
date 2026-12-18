"""The request server of the investigating agent (slice 7 Part 2, spec 6.1 and 6.3). The agent has no other way to more material
than a request; each request is checked against an allow-list, answered from the fund's own filings and baseline rows, and written
with its answer to served_dir/NNN.json (the trace).

    serve(request, *, cik, accessions_allowed, baseline_db, filed_dir, served_dir) -> dict

Kinds (the keys are exactly these, none missing, none extra):
    filing_rows   accession, row_from, row_to           document rows of one filing (at most 200)
    filing_text   accession, contains                   text blocks and footnotes holding the text (at most 20)
    fund_rows     report_date [, issuer_contains]       the fund's observation rows in the baseline build (facts.fund_rows) (at most 200)
Every refusal is {"refused": "<why>"}. accessions_allowed is all the fund's filings (the folders under filed_dir/cik=<cik>).
"""
from __future__ import annotations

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
_DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def _refuse(why: str) -> dict:
    return {"refused": why}


def _check(request, cik, accessions_allowed) -> str | None:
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
        return f"unknown keys {sorted(keys - required - optional)} for {kind}"
    if "accession" in request:
        acc = request["accession"]
        if not isinstance(acc, str) or not _ACCESSION.match(acc) or acc not in accessions_allowed:
            return "that accession is not one of this fund's filings"
    if kind == "filing_rows":
        a, b = request["row_from"], request["row_to"]
        if not all(isinstance(v, int) and not isinstance(v, bool) for v in (a, b)):
            return "row_from and row_to must be whole numbers"
        if b < a:
            return "row_to must not be below row_from"
    if kind == "filing_text":
        if not isinstance(request["contains"], str) or not request["contains"].strip():
            return "contains must be non-empty text"
    if kind == "fund_rows":
        if not isinstance(request["report_date"], str) or not _DATE.match(request["report_date"]):
            return "report_date must be YYYY-MM-DD"
        if not isinstance(request.get("issuer_contains", ""), str):
            return "issuer_contains must be text"
    return None


def _answer(request, cik, baseline_db, filed_dir) -> dict:
    kind = request["kind"]
    if kind == "filing_rows":
        parquet = Path(filed_dir) / f"cik={cik}" / f"accession={request['accession']}" / "document_row.parquet"
        if not parquet.is_file():
            return _refuse("that filing has no document rows")
        return {"rows": facts.filed_document_rows(parquet, request["row_from"], request["row_to"], MAX_ROWS)}
    con = facts.open_db(baseline_db)
    try:
        if kind == "filing_text":
            return {"matches": facts.filing_text(con, request["accession"], request["contains"], MAX_TEXT)}
        return {"rows": facts.fund_rows(con, cik, request["report_date"], request.get("issuer_contains", ""), MAX_ROWS)}
    finally:
        con.close()


def _trace(served_dir: Path, request, answer: dict) -> None:
    served_dir.mkdir(parents=True, exist_ok=True)
    n = 1 + max([int(p.stem) for p in served_dir.glob("[0-9][0-9][0-9].json")] or [0])
    text = json.dumps({"request": request, "answer": answer}, indent=1, default=str) + "\n"
    (served_dir / f"{n:03d}.json").write_text(text, encoding="ascii")


def serve(request, *, cik, accessions_allowed, baseline_db, filed_dir, served_dir) -> dict:
    """Answers one request from the allow-list, writes request and answer to served_dir/NNN.json, returns the answer."""
    why = _check(request, cik, accessions_allowed)
    answer = _refuse(why) if why else _answer(request, cik, baseline_db, filed_dir)
    _trace(Path(served_dir), request, answer)
    return answer
