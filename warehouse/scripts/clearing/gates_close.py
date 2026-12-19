"""The closure gates of the clearing loop (slice 7 Part 2, plan Task 10). Plain code; no model is called.

Task 9 wrote the two quote checks gate F9 uses; Task 10 adds CloseContext, the gates C1 to C6 and ALL.

    quote_is_real(con, quote, accessions) -> (ok, evidence)       C1's check
    quote_is_about_rows(con, quote, rows) -> (ok, evidence)       C2's check

con is a read-only connection to a build database (facts.open_db). A quote is {accession, where, index, text}.

These checks say only that the quote is real text of the filing (of at least QUOTE_MIN_CHARS characters that are not white space)
and that it is printed with the rows. Whether the quote supports the value a fix declares is NOT checked here: that is signature
question 3 (Task 11).
"""
from __future__ import annotations

import re

from . import facts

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


def quote_is_about_rows(con, quote, rows) -> tuple[bool, dict]:
    """True when (quote.accession, quote.where, quote.index) is a printed row, a heading or a linked footnote of one of rows
    ((accession, context_id) pairs, or dicts with those keys): facts.row_locations. No rows: False."""
    keys = sorted({(r["accession"], r["context_id"]) if isinstance(r, dict) else (r[0], r[1]) for r in rows})
    place = _place(quote)
    evidence = {"place": list(place), "rows": [list(k) for k in keys]}
    if not keys:
        evidence["why"] = "no rows to be about"
        return False, evidence
    locations = facts.row_locations(con, keys)
    if place not in locations:
        evidence["why"] = "the place is not a printed row, heading or linked footnote of the rows"
        evidence["locations"] = sorted(list(x) for x in locations)[:50]
        return False, evidence
    return True, evidence
