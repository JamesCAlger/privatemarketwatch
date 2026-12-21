"""The closure gates of the clearing loop (slice 7 Part 2, plan Task 10). Plain code; no model is called.

A closure is an agent's claim that a finding is not an error: the data is as the filing prints it. The package's close part holds
the class, one quote of the filing and rows_read [{accession, context_id, fits, note}]. The gates below decide from the fund's
BASELINE build database (read only through facts), the package and C3's draw whether the claim may go on.

    quote_is_real(con, quote, accessions) -> (ok, evidence)       C1's check (also gate F9's)
    quote_is_about_rows(con, quote, rows) -> (ok, evidence)       C2's check for given rows (gate F9's)
    CloseContext(finding, pkg, base_db, drawn, batch_id, settings)

    C1 quote_is_real      the quote's accession is a filing of the finding's rows (and of the finding's fund) and its text, white
                          space runs made one space, is in the text at (accession, where, index)
    C2 quote_is_about     (accession, where, index) is a printed row, a heading or a linked footnote of a finding row, and of at
                          least one row that rows_read lists with fits true (else why quote_not_on_a_row_read); the evidence
                          names the place's kind, the finding rows it belongs to and shared_with_outside, the number of other
                          positions of the filing it belongs to (a fund-wide footnote is about hundreds of positions)
    C3 drawn_rows_read    every row of C3's draw (rows_to_read.csv of the case folder, written before the agent started) is in
                          rows_read; the draw is checked against the finding's rows first (a stale or edited draw fails), and
                          drawn again with the batch_id (required: without one C3 fails) and compared
    C4 rows_fit           every row of rows_read has fits exactly true (the JSON boolean)
    C5 kind_and_class     the finding's kind, read from the baseline database, is disposable or disposable_citation, and the
                          class is one of the disposition classes (package.DISPOSITION_CLASSES, read from the seed)
    C6 coverage_stated    rows_read is not empty and is a subset of the finding's rows; the evidence lists rows read and not read

The rule every gate keeps: a gate never reads as passed on input that was not measured. A missing or unreadable database, a finding
the database does not hold, a missing draw (drawn None) or a package with no close part gives fail. A finding with no position rows
gives not_applicable on C1 to C4 and C6 (C5 still runs): such a finding can never be closed by these gates, because not_applicable
never passes a closure (gates.all_passed). Rows are compared as exact text: no trimming, no case folding.

These checks say only that the quote is real text of the filing (of at least QUOTE_MIN_CHARS characters that are not white space),
that it is printed with the rows, and that the agent says it read the drawn rows and that they fit. Whether the quote shows the
finding is not an error is NOT checked here: that is the judges' question.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from pathlib import Path

from . import case_folder, facts, package
from .gates import GateResult, gate

_SPACE = re.compile(r"\s+")
QUOTE_MIN_CHARS = 2  # a quote needs at least this many characters that are not white space ("5%" is allowed, "5" is not)


def _squash(text: str) -> str:
    """Runs of white space made one space, ends trimmed."""
    return _SPACE.sub(" ", str(text)).strip()


def _place(quote) -> tuple:
    return (quote.get("accession"), quote.get("where"), str(quote.get("index")))


def quote_is_real(con, quote, accessions) -> tuple[bool, dict]:
    """True when quote.accession is one of accessions (the accessions of the rows the quote must be about) and quote.text, with
    runs of white space made one space, is a substring of the text at (accession, where, index) treated the same way. A place that
    does not exist, an empty quote text and an accession not among accessions are False; the evidence says which."""
    accessions = sorted({str(a) for a in accessions})
    acc, where, index = _place(quote)
    evidence = {"place": [acc, where, index], "accessions": accessions}
    if acc not in accessions:
        evidence["why"] = "the quote's accession is not among the accessions of the rows"
        return False, evidence
    text = _squash(quote.get("text") or "")
    if len(_SPACE.sub("", text)) < QUOTE_MIN_CHARS:
        evidence["why"] = f"the quote has fewer than {QUOTE_MIN_CHARS} characters that are not white space"
        return False, evidence
    try:
        found = facts.location_text(con, acc, where, index)
    except ValueError as exc:
        evidence["why"] = str(exc)
        return False, evidence
    if found is None:
        evidence["why"] = "no such place in the filing"
        return False, evidence
    if text not in _squash(found):
        evidence["why"] = "the quote text is not in the text at that place"
        evidence["place_text"] = str(found)[:2000]
        return False, evidence
    return True, evidence


LOCATION_ROWS_CAP = 20  # the evidence lists at most this many rows a quoted place belongs to (with the total)


def _location(con, place, rows) -> tuple[dict, set]:
    """(location_evidence, the set of given rows the place belongs to)."""
    acc, where, index = place
    keys = {(str(a), str(c)) for a, c in rows}
    positions = facts.location_positions(con, acc, where, index) if where in ("row", "footnote") else {}
    mine = sorted((acc, c) for c in positions if (acc, c) in keys)
    kinds = sorted({k for _, c in mine for k in positions[c]})
    if where == "text_block":
        kinds = ["text_block"]
    evidence = {"kind": kinds or ["none"], "rows_of_place": [list(k) for k in mine[:LOCATION_ROWS_CAP]],
                "rows_of_place_total": len(mine), "shared_with_outside": sum(1 for c in positions if (acc, c) not in keys)}
    return evidence, set(mine)


def location_evidence(con, place, rows) -> dict:
    """What the quoted place is, for the evidence: kind (the sorted kinds it has for the given rows: printed_row, heading, footnote;
    text_block for a text block; none when it belongs to none of them), rows_of_place (the given rows it belongs to, sorted, at most
    LOCATION_ROWS_CAP, with rows_of_place_total) and shared_with_outside (the number of the filing's other positions it belongs
    to). One query (facts.location_positions)."""
    return _location(con, place, rows)[0]


def quote_is_about_rows(con, quote, rows) -> tuple[bool, dict]:
    """True when (quote.accession, quote.where, quote.index) is a printed row, a heading or a linked footnote of one of rows
    ((accession, context_id) pairs, or dicts with those keys): facts.row_locations. No rows: False. The evidence also says what the
    place is (location_evidence); that never changes the answer."""
    keys = sorted({(r["accession"], r["context_id"]) if isinstance(r, dict) else (r[0], r[1]) for r in rows})
    place = _place(quote)
    evidence = {"place": list(place), "rows": [list(k) for k in keys]}
    if not keys:
        evidence["why"] = "no rows to be about"
        return False, evidence
    locations = facts.row_locations(con, keys)
    evidence.update(location_evidence(con, place, keys))
    if place not in locations:
        evidence["why"] = "the place is not a printed row, heading or linked footnote of the rows"
        evidence["locations"] = sorted(list(x) for x in locations)[:50]
        return False, evidence
    return True, evidence


# --- the closure gates ----------------------------------------------------------------------------------------------------------

DISPOSABLE_KINDS = ("disposable", "disposable_citation")
EVIDENCE_CAP = 50  # list fields of the evidence that can run to hundreds of rows show at most this many (with the total)


@dataclass
class CloseContext:
    finding: dict                     # at least finding_id; every fact a gate uses is read again from base_db
    pkg: dict
    base_db: Path
    drawn: list | None                # (accession, context_id) of the case folder's rows_to_read.csv; None: not read
    batch_id: str | None              # required: C3 draws again (case_folder.draw) and the draw must be the same; None or
                                      # empty fails C3 (a draw it was handed is never trusted without drawing it again)
    settings: dict = field(default_factory=dict)


@dataclass
class _Measured:
    """What the gates read from the baseline database for the finding. error is set when something was not measured."""
    error: str | None = None
    finding: dict | None = None
    rows: list = field(default_factory=list)      # [(accession, context_id)], sorted, distinct
    row_dates: list = field(default_factory=list)  # facts.finding_rows: accession, context_id, report_date
    fund_accessions: set = field(default_factory=set)
    locations: set = field(default_factory=set)
    fair_values: dict = field(default_factory=dict)


def _measure(ctx, *, locations=False, fund=False, fair_values=False) -> _Measured:
    """Reads the finding, its rows and what one gate asks for from ctx.base_db, in a few batched queries. Never raises for a
    database that is missing or does not hold the finding: error says so."""
    fid = (ctx.finding or {}).get("finding_id") if isinstance(ctx.finding, dict) else None
    if not isinstance(fid, str) or not fid:
        return _Measured(error="the context's finding has no finding_id")
    if ctx.base_db is None or not Path(ctx.base_db).is_file():
        return _Measured(error=f"no baseline database at {ctx.base_db}")
    con = facts.open_db(ctx.base_db)
    try:
        held = facts.finding(con, fid)
        if held is None:
            return _Measured(error=f"the finding {fid} is not in the baseline database")
        dated = facts.finding_rows(con, fid)
        m = _Measured(finding=held, row_dates=dated, rows=sorted({(r["accession"], r["context_id"]) for r in dated}))
        if locations and m.rows:
            m.locations = facts.finding_locations(con, fid)
        if fund and m.rows:
            m.fund_accessions = set(facts.report_dates(con, held["cik"]))
        if fair_values and m.rows:
            m.fair_values = {(o["accession"], o["context_id"]): o["fair_value"]
                             for o in facts.observation_rows(con, held["cik"], m.rows)}
        return m
    finally:
        con.close()


def _close(ctx) -> dict | None:
    pkg = ctx.pkg if isinstance(ctx.pkg, dict) else {}
    close = pkg.get("close")
    return close if isinstance(close, dict) else None


def _rows_read(ctx) -> tuple[list | None, list[str]]:
    """The close part's rows_read as given (None when it is not a list) and the errors of its entries: an entry that is not an
    object or whose accession or context_id is not text."""
    close = _close(ctx)
    rows = close.get("rows_read") if close is not None else None
    if not isinstance(rows, list):
        return None, ["the package has no close part with a rows_read list"]
    errors = []
    for i, r in enumerate(rows):
        if not isinstance(r, dict):
            errors.append(f"rows_read[{i}] is not an object")
        elif not isinstance(r.get("accession"), str) or not isinstance(r.get("context_id"), str):
            errors.append(f"rows_read[{i}] has no text accession and context_id")
    return rows, errors


def _key(r) -> tuple | None:
    if isinstance(r, dict) and isinstance(r.get("accession"), str) and isinstance(r.get("context_id"), str):
        return (r["accession"], r["context_id"])
    return None


def _listed(keys, cap=None) -> list[list]:
    out = [list(k) for k in sorted(keys)]
    return out if cap is None else out[:cap]


def _not_measured(gid, m) -> GateResult:
    return GateResult(gid, "fail", {"why": "not measured: " + m.error})


def _no_rows(gid, extra=None) -> GateResult:
    evidence = {"why": "the finding has no position rows: this gate does not apply, and a closure cannot pass it"}
    evidence.update(extra or {})
    return GateResult(gid, "not_applicable", evidence)


@gate("C1")
def c1_quote_is_real(ctx) -> GateResult:
    m = _measure(ctx, fund=True)
    if m.error:
        return _not_measured("C1", m)
    if not m.rows:
        return _no_rows("C1")
    close = _close(ctx)
    quote = close.get("quote") if close is not None else None
    if not isinstance(quote, dict):
        return GateResult("C1", "fail", {"why": "the package has no close quote"})
    # the finding's rows' filings, and only those of the finding's own fund (another fund's accession is refused)
    allowed = {a for a, _ in m.rows} & m.fund_accessions
    con = facts.open_db(ctx.base_db)
    try:
        ok, evidence = quote_is_real(con, quote, allowed)
    finally:
        con.close()
    return GateResult("C1", "pass" if ok else "fail", evidence)


@gate("C2")
def c2_quote_is_about(ctx) -> GateResult:
    m = _measure(ctx, locations=True)
    if m.error:
        return _not_measured("C2", m)
    if not m.rows:
        return _no_rows("C2")
    close = _close(ctx)
    quote = close.get("quote") if close is not None else None
    if not isinstance(quote, dict):
        return GateResult("C2", "fail", {"why": "the package has no close quote"})
    place = _place(quote)
    con = facts.open_db(ctx.base_db)
    try:
        located, of_place = _location(con, place, m.rows)
    finally:
        con.close()
    rows, _ = _rows_read(ctx)
    read_fitting = {_key(r) for r in rows or [] if _key(r) is not None and r.get("fits") is True}
    on_read = sorted(of_place & read_fitting)
    evidence = {"place": list(place), "finding_locations": len(m.locations), **located,
                "rows_read_of_place": _listed(on_read, LOCATION_ROWS_CAP)}
    if place not in m.locations:
        evidence["why"] = "the place is not a printed row, heading or linked footnote of a finding row"
        evidence["locations"] = _listed(m.locations, EVIDENCE_CAP)
        return GateResult("C2", "fail", evidence)
    if not on_read:
        evidence["why"] = "quote_not_on_a_row_read"
        evidence["detail"] = ("the place belongs only to finding rows that rows_read does not list as read with fits true")
        return GateResult("C2", "fail", evidence)
    return GateResult("C2", "pass", evidence)


@gate("C3")
def c3_drawn_rows_read(ctx) -> GateResult:
    m = _measure(ctx, fair_values=True)
    if m.error:
        return _not_measured("C3", m)
    if not isinstance(ctx.batch_id, str) or not ctx.batch_id:
        return GateResult("C3", "fail", {"why": "not measured: no batch_id, so the draw cannot be drawn again and compared"})
    if ctx.drawn is None:
        return GateResult("C3", "fail", {"why": "not measured: the case folder's draw (rows_to_read.csv) was not read"})
    drawn = [tuple(d) for d in ctx.drawn]
    if not m.rows:
        return _no_rows("C3", {"drawn": len(drawn)})
    errors = []
    finding_rows = set(m.rows)
    drawn_set = set(drawn)
    strangers = sorted(drawn_set - finding_rows)
    if not drawn_set:
        errors.append("the draw is empty but the finding has rows")
    if strangers:
        errors.append("the draw holds rows that are not the finding's: a stale or edited draw")
    read_all_up_to = (ctx.settings or {}).get("c3_read_all_up_to")
    if isinstance(read_all_up_to, bool) or not isinstance(read_all_up_to, int):
        errors.append(f"settings c3_read_all_up_to {read_all_up_to!r} is not a whole number")
    elif len(m.rows) <= read_all_up_to and drawn_set != finding_rows:
        errors.append(f"the finding has {len(m.rows)} rows (at most {read_all_up_to}): the draw must be every row")
    again = case_folder.draw(m.row_dates, m.fair_values, ctx.batch_id, m.finding["finding_id"], ctx.settings)
    again_set = {(r["accession"], r["context_id"]) for r in again}
    if again_set != drawn_set:
        errors.append("the draw is not the one the case folder makes for this batch and finding")
    rows, row_errors = _rows_read(ctx)
    errors += row_errors
    fits_of: dict[tuple, set] = {}
    for r in rows or []:
        k = _key(r)
        if k is not None:
            fits_of.setdefault(k, set()).add(repr(r.get("fits", "<missing>")))
    conflicting = sorted(k for k in drawn_set if len(fits_of.get(k, ())) > 1)
    if conflicting:
        errors.append("a drawn row is listed twice in rows_read with different fits")
    missing = sorted(drawn_set - set(fits_of))
    evidence = {"drawn": len(drawn_set), "finding_rows": len(m.rows), "drawn_not_read": _listed(missing),
                "drawn_not_finding_rows": _listed(strangers, EVIDENCE_CAP), "conflicting_fits": _listed(conflicting),
                "errors": errors}
    return GateResult("C3", "fail" if (errors or missing) else "pass", evidence)


@gate("C4")
def c4_rows_fit(ctx) -> GateResult:
    m = _measure(ctx)
    if m.error:
        return _not_measured("C4", m)
    if not m.rows:
        return _no_rows("C4")
    rows, errors = _rows_read(ctx)
    if rows is not None and not rows:
        errors.append("rows_read is empty")
    not_fitting = []
    for i, r in enumerate(rows or []):
        if not isinstance(r, dict) or "fits" not in r or r["fits"] is not True:  # exactly the JSON boolean true
            not_fitting.append({"index": i, "row": list(_key(r)) if _key(r) else None,
                                "fits": repr(r.get("fits", "<missing>")) if isinstance(r, dict) else None})
    evidence = {"rows_read": len(rows or []), "not_fitting": not_fitting[:EVIDENCE_CAP], "not_fitting_total": len(not_fitting),
                "errors": errors}
    return GateResult("C4", "fail" if (errors or not_fitting) else "pass", evidence)


@gate("C5")
def c5_kind_and_class(ctx) -> GateResult:
    m = _measure(ctx)
    if m.error:
        return _not_measured("C5", m)
    kind = m.finding.get("kind")  # the baseline database's, never the package's or the case folder's
    close = _close(ctx)
    cls = close.get("class") if close is not None else None
    errors = []
    if kind not in DISPOSABLE_KINDS:
        errors.append(f"the finding's kind {kind!r} is not one of {', '.join(DISPOSABLE_KINDS)}")
    if not isinstance(cls, str) or cls not in package.DISPOSITION_CLASSES:
        errors.append(f"class {cls!r} is not one of {', '.join(sorted(package.DISPOSITION_CLASSES))}")
    pkg_fid = ctx.pkg.get("finding_id") if isinstance(ctx.pkg, dict) else None
    if pkg_fid != m.finding["finding_id"]:
        errors.append(f"the package is for finding {pkg_fid!r}, not {m.finding['finding_id']!r}")
    evidence = {"kind": kind, "class": cls if isinstance(cls, str) else repr(cls), "errors": errors}
    return GateResult("C5", "fail" if errors else "pass", evidence)


@gate("C6")
def c6_coverage_stated(ctx) -> GateResult:
    m = _measure(ctx)
    if m.error:
        return _not_measured("C6", m)
    if not m.rows:
        return _no_rows("C6")
    rows, errors = _rows_read(ctx)
    if rows is not None and not rows:
        errors.append("rows_read is empty")
    read = {k for k in (_key(r) for r in rows or []) if k is not None}
    finding_rows = set(m.rows)
    strangers = sorted(read - finding_rows)
    if strangers:
        errors.append("rows_read lists rows that are not the finding's")
    read_ok = sorted(read & finding_rows)
    not_read = sorted(finding_rows - read)
    evidence = {"finding_rows": len(m.rows), "rows_read_count": len(read_ok), "rows_not_read_count": len(not_read),
                "rows_read": _listed(read_ok), "rows_not_read": _listed(not_read),
                "rows_read_not_finding_rows": _listed(strangers, EVIDENCE_CAP), "errors": errors}
    return GateResult("C6", "fail" if errors else "pass", evidence)


ALL = (c1_quote_is_real, c2_quote_is_about, c3_drawn_rows_read, c4_rows_fit, c5_kind_and_class, c6_coverage_stated)
BY_ID = {fn.gate_id: fn for fn in ALL}
