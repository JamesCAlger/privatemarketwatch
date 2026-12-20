"""A judge's case folder (slice 7 Part 2, spec 6.1 and 6.2, plan Task 12): what one judge is shown for one known-answer case,
built by plain code from an allow-list of fields. Plain code; no model is called.

    build(case, out_dir, *, order, with_page=True) -> Path    writes case.json, case.md and answer_form.json into out_dir
    change_from_package(pkg) -> dict                          the change section of a fix package (fix or close flattened)

The sharing rule (spec 6.1): a judge sees the finding, its rows, the printed page, the tags, the current change (values, quote,
rows read) and the gate facts of the current attempt (what changed, new findings). It never sees the investigating agent's notes
or reasoning, the signature result, failed gates, attempt counts, the other judge, or the answer.

How it is enforced: an ALLOW-LIST at every level, never a block-list. build copies only the keys named in the constants below,
section by section and down to the last nested object; an unknown key anywhere is dropped, not passed through, and a value of the
wrong shape where a plain value (text, number, true/false, null) or a list is expected is dropped too. A section named in `order`
must be one of ALLOWED and present in the case, and must be an object (finding, change, gate_facts) or a list (rows, page, tags).

    sections        ALLOWED = finding, rows, page, tags, change, gate_facts
    finding         FINDING_KEYS (the agent's case folder finding.json keys)
    rows[]          ROW_KEYS: the position key, cik, every field of the observation, fields_unresolved (a list)
    page[]          PAGE_KEYS: accession, context_id, table_index, row_index, cells (a list), headings[] (HEADING_KEYS),
                    footnotes[] (FOOTNOTE_KEYS)
    tags[]          TAG_KEYS: a filed tag (concept ... scale) or a field read (field, value_filed, printed_text, unit, decimals)
    change          outcome (CHANGE_OUTCOMES), then by outcome: fix FIX_CHANGE_KEYS (lines[] with LINE_KEYS, no via; each
                    line's quote with QUOTE_KEYS); close CLOSE_CHANGE_KEYS (class, quote with QUOTE_KEYS, rows_read[] with
                    ROW_READ_KEYS, no note); check_misfires and cannot_tell: the outcome only. A fix never shows closure parts
                    and a closure never shows fix lines. Rule entries, code_change and notes are never shown.
    gate_facts      GATE_FACTS_KEYS: changed_fields[] (CHANGED_FIELD_KEYS, before and after with VALUE_KEYS), new_findings (a
                    list of finding ids)

Known limit: free text the investigating agent wrote. An allow-list stops a forbidden KEY, not forbidden words inside an allowed
value. The allowed fields that carry free text the agent wrote are the quote text (quote.text of each fix line and of a closure,
1 to 2,000 characters, which the gates check against the filing) and a fix line's new value (the value it claims; for a text
field such as an issuer name, up to 2,000 characters of its choosing). The other agent-written fields are short keys that the
gates check against the build (accession, context_id, field, old, quote.where, quote.index of at most 40 characters), a seed class,
and true/false. The notes (top level, rows_read[].note) never appear. Everything else is a fact the plain code read from a build.

Two more things the caller must keep out: the case_id is written as given, so it must be opaque (an id such as "w3" or
"right_07" tells the judge the answer); and the case's material must be the current attempt's only.

case.md is rendered from the same filtered content as case.json (one filter, two renderings): a "# case <case_id>" line, then
per section a "## <name>" heading and the section's content as a JSON block. Files are UTF-8; printed text is kept exactly.
out_dir must lie outside the repository (resolved paths, case ignored on Windows) and must not exist or be empty: a judge never
sees a previous judge's folder.
"""
from __future__ import annotations

import copy
import json
import os
import re
from pathlib import Path

from . import WAREHOUSE

REPO = WAREHOUSE.parent

ALLOWED = ("finding", "rows", "page", "tags", "change", "gate_facts")

FINDING_KEYS = ("finding_id", "check", "cik", "report_date", "summary", "field", "reason_or_group", "kind")
# Every field of the observation (macros/observation.sql, observation_field_list); a pytest fails when a field is added there and
# not here, because the judge would silently stop seeing it.
OBSERVATION_FIELDS = (
    "fair_value", "cost", "principal_amount", "principal_amount_usd", "shares", "pct_of_net_assets", "interest_rate",
    "interest_rate_cash", "pik_rate", "spread", "maturity_date", "interest_rate_kind", "principal_amount_currency", "cost_currency",
    "principal_fx_rate", "maturity_precision", "issuer", "instrument_text", "asset_category", "lien_position", "instrument_type",
    "asset_class", "exposure_type", "index_classification", "industry_text", "industry_filled", "gics_sector",
    "gics_industry_group", "gics_sub_industry", "nonaccrual_status", "non_qualifying", "commitment_status")
ROW_KEYS = ("accession", "context_id", "report_date", "cik") + OBSERVATION_FIELDS + ("fields_unresolved",)
PAGE_KEYS = ("accession", "context_id", "table_index", "row_index", "cells", "headings", "footnotes")
HEADING_KEYS = ("row_index", "text")
FOOTNOTE_KEYS = ("footnote_key", "label", "text")
TAG_KEYS = ("accession", "context_id", "concept", "value_text", "value_numeric", "unit_id", "decimals", "displayed_text", "scale",
            "field", "value_filed", "printed_text", "unit")
CHANGE_OUTCOMES = ("fix", "close", "check_misfires", "cannot_tell")
FIX_CHANGE_KEYS = ("outcome", "lines")
CLOSE_CHANGE_KEYS = ("outcome", "class", "quote", "rows_read")
LINE_KEYS = ("accession", "context_id", "field", "old", "new", "quote")
QUOTE_KEYS = ("accession", "where", "index", "text")
ROW_READ_KEYS = ("accession", "context_id", "fits")
GATE_FACTS_KEYS = ("changed_fields", "new_findings")
CHANGED_FIELD_KEYS = ("accession", "context_id", "report_date", "field", "before", "after")
VALUE_KEYS = ("value", "value_num", "value_date", "status")

FILES = ("case.json", "case.md", "answer_form.json")
ANSWER_FORM = {"answer": None, "cited_text": ""}
_CASE_ID = re.compile(r"[A-Za-z0-9_.:-]{1,80}")

# --- the allow-list as shapes: SCALAR (text, number, true/false, null), SCALARS (a list of them), {key: shape}, [shape] -----------
SCALAR = "scalar"
SCALARS = "scalars"


def _obj(keys, **nested):
    return {k: nested.get(k, SCALAR) for k in keys}


_QUOTE = _obj(QUOTE_KEYS)
_VALUE = _obj(VALUE_KEYS)
_SHAPES = {
    "finding": _obj(FINDING_KEYS),
    "rows": [_obj(ROW_KEYS, fields_unresolved=SCALARS)],
    "page": [_obj(PAGE_KEYS, cells=SCALARS, headings=[_obj(HEADING_KEYS)], footnotes=[_obj(FOOTNOTE_KEYS)])],
    "tags": [_obj(TAG_KEYS)],
    "gate_facts": _obj(GATE_FACTS_KEYS, changed_fields=[_obj(CHANGED_FIELD_KEYS, before=_VALUE, after=_VALUE)],
                       new_findings=SCALARS),
}
_CHANGE_SHAPES = {
    "fix": _obj(FIX_CHANGE_KEYS, lines=[_obj(LINE_KEYS, quote=_QUOTE)]),
    "close": _obj(CLOSE_CHANGE_KEYS, quote=_QUOTE, rows_read=[_obj(ROW_READ_KEYS)]),
    "check_misfires": _obj(("outcome",)),
    "cannot_tell": _obj(("outcome",)),
}
_DROP = object()


def _is_scalar(value) -> bool:
    return value is None or isinstance(value, (str, bool, int, float))


def _keep(value, shape):
    """value filtered by shape; _DROP where value does not have the shape."""
    if shape == SCALAR:
        return value if _is_scalar(value) else _DROP
    if shape == SCALARS:
        return [v for v in value if _is_scalar(v)] if isinstance(value, list) else _DROP
    if isinstance(shape, list):
        if not isinstance(value, list):
            return _DROP
        kept = (_keep(v, shape[0]) for v in value)
        return [v for v in kept if v is not _DROP]
    if not isinstance(value, dict):
        return _DROP
    out = {}
    for key, sub in shape.items():
        if key in value:
            kept = _keep(value[key], sub)
            if kept is not _DROP:
                out[key] = kept
    return out


def _section(name, value):
    if name == "change":
        if not isinstance(value, dict):
            raise ValueError("judge case: section change must be an object")
        outcome = value.get("outcome")
        if outcome not in CHANGE_OUTCOMES:
            raise ValueError("judge case: change outcome %r is not one of %s" % (outcome, ", ".join(CHANGE_OUTCOMES)))
        return _keep(value, _CHANGE_SHAPES[outcome])
    shape = _SHAPES[name]
    kept = _keep(value, shape)
    if kept is _DROP:
        raise ValueError("judge case: section %s must be %s" % (name, "a list" if isinstance(shape, list) else "an object"))
    return kept


def change_from_package(pkg: dict) -> dict:
    """The change section of a fix package (package.py's form): the outcome, with the fix's lines or the closure's class, quote
    and rows_read beside it (rule entries, code_change and notes are not carried). Nested keys are copied as they are; build
    filters them (via and note never reach a judge)."""
    if not isinstance(pkg, dict) or pkg.get("outcome") not in CHANGE_OUTCOMES:
        raise ValueError("change_from_package: not a package with a known outcome")
    out = {"outcome": pkg["outcome"]}
    part = pkg.get(pkg["outcome"]) if pkg["outcome"] in ("fix", "close") else None
    if isinstance(part, dict):
        keys = FIX_CHANGE_KEYS if pkg["outcome"] == "fix" else CLOSE_CHANGE_KEYS
        out.update({k: copy.deepcopy(part[k]) for k in keys if k != "outcome" and k in part})
    return out


def content(case: dict, *, order: tuple, with_page: bool = True) -> dict:
    """The filtered content written to case.json: {"case_id", "sections": [{"name", "content"}]} in order (page left out when
    with_page is False). Raises ValueError for an order naming a section outside ALLOWED or twice, an empty order, a section of
    order missing from the case or of the wrong shape, an unknown change outcome, or a case_id that is not short plain text."""
    if not isinstance(case, dict):
        raise ValueError("judge case: the case must be an object")
    order = tuple(order)
    if not order:
        raise ValueError("judge case: order names no section")
    unknown = [n for n in order if n not in ALLOWED]
    if unknown:
        raise ValueError("judge case: order names %s, outside the allow-list %s" % (unknown, ", ".join(ALLOWED)))
    if len(set(order)) != len(order):
        raise ValueError("judge case: order names a section twice: %s" % (order,))
    case_id = case.get("case_id")
    if not isinstance(case_id, str) or not _CASE_ID.fullmatch(case_id):
        raise ValueError("judge case: case_id %r must be 1 to 80 letters, digits or _.:-" % (case_id,))
    sections = []
    for name in order:
        if name == "page" and not with_page:
            continue
        if name not in case:
            raise ValueError("judge case: section %s is in order but not in the case" % name)
        sections.append({"name": name, "content": _section(name, case[name])})
    return {"case_id": case_id, "sections": sections}


def _dumps(value, indent=1) -> str:
    return json.dumps(value, indent=indent, ensure_ascii=False, allow_nan=False)


def render_md(data: dict) -> str:
    """case.md from the content of case.json, and only from it."""
    parts = ["# case %s\n\n" % data["case_id"]]
    for s in data["sections"]:
        parts.append("## %s\n```json\n%s\n```\n\n" % (s["name"], _dumps(s["content"])))
    return "".join(parts)


def _inside(path: Path, root: Path) -> bool:
    """package.py's _inside, copied: importing package reads seed files at import time, so it is not imported here."""
    a, b = os.path.normcase(os.path.realpath(path)), os.path.normcase(os.path.realpath(root))
    try:
        return os.path.commonpath([a, b]) == b
    except ValueError:  # another drive
        return False


def build(case: dict, out_dir, *, order: tuple, with_page: bool = True) -> Path:
    """Writes case.json, case.md and answer_form.json for one judge into out_dir and returns it. Everything is checked before
    anything is written; see the module docstring for the allow-list and the refusals."""
    data = content(case, order=order, with_page=with_page)
    case_json = _dumps(data) + "\n"
    case_md = render_md(json.loads(case_json))
    out = Path(out_dir)
    if _inside(out, REPO):
        raise ValueError("judge case folder %s must be outside the repository %s" % (out, REPO))
    if out.exists():
        if not out.is_dir():
            raise ValueError("judge case folder %s exists and is not a folder" % out)
        if any(out.iterdir()):
            raise ValueError("judge case folder %s is not empty: a judge never sees an earlier folder" % out)
    out.mkdir(parents=True, exist_ok=True)
    (out / "case.json").write_text(case_json, encoding="utf-8", newline="\n")
    (out / "case.md").write_text(case_md, encoding="utf-8", newline="\n")
    (out / "answer_form.json").write_text(_dumps(ANSWER_FORM) + "\n", encoding="utf-8", newline="\n")
    return out
