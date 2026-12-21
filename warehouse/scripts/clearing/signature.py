"""The signature test of the clearing loop (slice 7 Part 2, plan Task 11 and decisions 23 and 24). Plain code; no model is called.

After a fix package has passed the fix gates, eight yes/no questions decide whether it needs the owner's signature (any yes) or may
go to the judges alone (every answer no). The questions encode past owner rulings on dangerous kinds of fix. A wrong no lets a risky
fix through without the owner; a wrong yes only costs the owner's time. So when in doubt the answer is yes:

    A question NEVER answers no on input it could not measure (controller amendment 1). A fact it needs that is missing (no trial
    database, a row with no printed row, a query that returns nothing where something must exist, a setting that is missing or not
    the right type) answers yes with evidence {"unmeasured": "<what was missing>"}; a question that raises answers yes with the
    error in its evidence. signature_test runs every question even when one raises.

    Q1 q1_changes_code      the package changes code: a code_change, or a changed file other than the fund's corrections file and
                            wrapper
    Q2 q2_other_funds       the package can reach another fund: a changed file other than the fund's two, a correction row or rule
                            entry of another fund, or a rule entry that names a filing that is not the fund's
    Q3 q3_not_printed       a new value is not printed on its row (decision 23): not on the printed row, its headings or footnotes,
                            the row's filed tags or the row's field reads, under the scales of SCALES
    Q4 q4_empties_filed     a value is emptied whose field read holds a filed value or a printed text (beyond the plan: or whose
                            value is printed on its row by question 3's test); a field with no read is unmeasured
    Q5 q5_other_field       a new value equals the baseline value of another field of its row and the field's own read does not
                            show it (the all-in rate set from the PIK rate); a number counts as shown only at the field's own
                            place in its printed text (own_place; owner ruling 2026-12-21), so "11.00% (12.50% PIK)" shows 11 for
                            the all-in rate, not 12.5
    Q6 q6_published_moved   published rows are added or removed, or a report date's published fair value moves by more than the
                            setting fund_value_tolerance (an amount, not a share)
    Q7 q7_unsure            a changed row rests on a rule or reason marked unsure, or the package cites a ruling of the setting
                            unsure_rulings
    Q8 q8_large_share       the changed rows are worth more than the setting signature_fair_value_share of the fund's published fair
                            value at the latest report date of the baseline (and, beyond the plan, of their own report date)

Questions 3, 4 and 5 judge VALUE changes only (controller amendment 2): a changed field whose value, numeric value or date value
differs. A change of status alone (the published field table copies a field's status onto linked rows) has no new value: they skip
it and list it under status_only. Questions 7 and 8 count every changed row, status-only ones included.

Every fact comes through facts.py; this module names no table. Dates are YYYY-MM-DD text (facts casts them in SQL).
"""
from __future__ import annotations

import functools
import json
import re
from dataclasses import dataclass, field
from pathlib import Path

from . import facts
from .gates_fix import field_key as _key, plain_key as _plain_key, sorted_keys as _sorted_keys

KEY_CAP = 20  # Q6 lists at most this many added and removed published keys (with the totals)
VALUE_TOLERANCE = 1e-9  # an exact number (a filed tag, a filed value, another field's value) equals within this, relative

SCALES = (1.0, 0.01, 100.0, 0.001, 1000.0, 1000000.0)
NUMBER = re.compile(r"\(?-?\$?\d[\d,]*(?:\.\d+)?\)?")


_MONTH = r"(?:jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\.?"
DATE_TEXT = re.compile(
    r"\b\d{4}-\d{1,2}-\d{1,2}\b"                       # 2030-01-31
    r"|\b\d{1,2}/\d{1,2}/\d{2,4}\b"                    # 01/31/2030
    r"|\b%s\s+\d{1,2}(?:st|nd|rd|th)?,?\s+\d{4}\b"     # January 31, 2030
    r"|\b\d{1,2}\s+%s,?\s+\d{4}\b"                     # 31 January 2030
    r"|\b%s\s+\d{4}\b" % (_MONTH, _MONTH, _MONTH),     # January 2030
    re.IGNORECASE)


def printed_numbers(texts, strip_dates=True):
    """(number, half_unit) of each number printed in texts; half_unit is half of the last printed digit (0.5 for "1,250", 0.005 for
    "4.50"). With strip_dates, a printed date is not read as amounts (its year, month and day are not numbers on the row)."""
    out = []
    for text in texts:
        text = text or ""
        if strip_dates:
            text = DATE_TEXT.sub(" ", text)
        for token in NUMBER.findall(text):
            negative = token.startswith("(") and token.endswith(")") or "-" in token
            digits = token.strip("()$-").replace(",", "")
            value = float(digits)
            decimals = len(digits.split(".")[1]) if "." in digits else 0
            out.append((-value if negative else value, 0.5 * 10 ** -decimals))
    return out


def is_printed_number(value, texts):
    """Decision 23: value equals a printed number times one of SCALES within half a printed unit, half of the last printed digit
    as printed, NOT multiplied by the scale (the plan's code multiplied it). The gap is half_unit * min(scale, 1): a scale
    under 1 only ever narrows it, so no value matches that the plan's code refused. Printed dates are not read as amounts.
    Worked: "1,250" matches 1,250,000 (thousands) and 1,250,000.4, not 1,250,400; "1" matches 1,000,000 +- 0.5, not 1,400,000;
    "12" does not match 11,600."""
    for number, half_unit in printed_numbers(texts):
        for scale in SCALES:
            if abs(number * scale - value) <= half_unit * min(scale, 1.0) + 1e-9 * max(1.0, abs(value)):
                return True
    return False


def own_place(printed_text, value_filed) -> list[str]:
    """The printed text at a field's own place in its read's printed text (owner ruling 2026-12-21, account item 5), as a list of
    texts for is_printed_number. One cell can print two rates ("11.00% (12.50% PIK)"); the field's own number is the one its
    filed value reads as (0.11 reads as 11.00 in percent). A text with at most one number (dates not counted) is the field's own
    whole, as before. A text with more than one number and no filed value, or no number the filed value reads as, gives no
    place ([]): the field's own number is not known, so nothing there counts as showing a value (the question then answers
    yes, never no, on what it could not place)."""
    if not printed_text:
        return []
    tokens = NUMBER.findall(DATE_TEXT.sub(" ", printed_text))
    if len(tokens) <= 1:
        return [printed_text]
    if value_filed is None:
        return []
    return [t for t in tokens if is_printed_number(value_filed, [t])]


def is_printed_number_loose(value, texts):
    """The plan's original match (half unit times the scale, dates read as numbers). Used only where a looser match makes a
    question answer yes more often (question 4's printed-on-the-row branch): tightening question 3 must not make question 4
    answer no where it answered yes."""
    for number, half_unit in printed_numbers(texts, strip_dates=False):
        for scale in SCALES:
            if abs(number * scale - value) <= half_unit * scale + 1e-9 * max(1.0, abs(value)):
                return True
    return False


def normal_text(value) -> str:
    """Spaces collapsed and case lowered (decision 23)."""
    return " ".join(str(value).split()).lower()


def is_printed_text(value, texts) -> bool:
    """value, spaces and case normalised, appears in one of texts. An empty value appears nowhere."""
    v = normal_text(value)
    return bool(v) and any(v in normal_text(t) for t in texts if t is not None)


def equals_exact(value, numbers) -> bool:
    """value equals one of numbers (exact values: a filed tag, a filed value) times one of SCALES, within VALUE_TOLERANCE relative.
    No half-unit: an exact value has no printed precision to widen it."""
    for n in numbers:
        if n is None:
            continue
        for scale in SCALES:
            if abs(n * scale - value) <= VALUE_TOLERANCE * max(1.0, abs(value), abs(n * scale)):
                return True
    return False


# --- the context and the question wrapper -------------------------------------------------------------------------------------

@dataclass
class SigContext:
    pkg: dict
    changes: dict | None           # package.to_changes; None when the package did not convert
    changed_files: list
    cik: str
    base_db: Path
    trial_db: Path | None          # None when the trial build failed
    settings: dict
    _cache: dict = field(default_factory=dict, repr=False, compare=False)


class Unmeasured(Exception):
    """A fact a question needs is missing: the question answers yes with evidence {"unmeasured": <message>}."""


def _ascii(text) -> str:
    return str(text).encode("ascii", "replace").decode("ascii")


def question(qid: str, text: str):
    """Names a question function and makes it total: an Unmeasured or any other exception becomes answer True. The result is
    {"question": "<qid> <text>", "answer": bool, "evidence": dict}."""
    def mark(fn):
        @functools.wraps(fn)
        def run(ctx):
            label = f"{qid} {text}"
            try:
                answer, evidence = fn(ctx)
                if not isinstance(answer, bool) or not isinstance(evidence, dict):
                    raise TypeError(f"{qid} returned {type(answer).__name__}, {type(evidence).__name__}")
            except Unmeasured as exc:
                return {"question": label, "answer": True, "evidence": {"unmeasured": _ascii(exc)}}
            except Exception as exc:  # noqa: BLE001 - a question that raises answers yes (amendment 1)
                detail = _ascii(f"{type(exc).__name__}: {exc}")
                return {"question": label, "answer": True, "evidence": {"unmeasured": "the question raised", "error": detail}}
            return {"question": label, "answer": answer, "evidence": evidence}
        run.question_id = qid
        return run
    return mark


# --- shared facts -------------------------------------------------------------------------------------------------------------

def _own_files(cik) -> set[str]:
    return {f"corrections/{cik}.csv", f"wrappers/{cik}.json"}


def _fix(ctx) -> dict:
    pkg = ctx.pkg if isinstance(ctx.pkg, dict) else {}
    fix = pkg.get("fix")
    return fix if isinstance(fix, dict) else {}


def _setting(ctx, name, kinds):
    value = (ctx.settings or {}).get(name) if isinstance(ctx.settings, dict) else None
    if isinstance(value, bool) or not isinstance(value, kinds):
        raise Unmeasured(f"the setting {name} is {value!r}, not a {' or '.join(k.__name__ for k in kinds)}")
    return value


def _need_trial(ctx) -> None:
    if ctx.trial_db is None:
        raise Unmeasured("no trial database: the trial build failed")


def _changed(ctx) -> list[dict]:
    """facts.changed_fields of the fund (cached on ctx). Unmeasured when there is no trial database or nothing changed: a fix
    package that changes no published field has nothing measured to judge."""
    _need_trial(ctx)
    if "changed" not in ctx._cache:
        ctx._cache["changed"] = facts.changed_fields(ctx.base_db, ctx.trial_db, ctx.cik)
    if not ctx._cache["changed"]:
        raise Unmeasured("no published field changed between the baseline and the trial")
    return ctx._cache["changed"]


def _has_value(side) -> bool:
    return any(side.get(k) is not None for k in ("value", "value_num", "value_date"))


def value_changed(row) -> bool:
    """The changed field's value, numeric value or date value differs (amendment 2); False for a change of status alone."""
    b, a = row["before"], row["after"]
    return any(b.get(k) != a.get(k) for k in ("value", "value_num", "value_date"))


def _split(changed) -> tuple[list[dict], list]:
    """(value changes, sorted keys of status-only changes)."""
    values = [r for r in changed if value_changed(r)]
    status_only = _sorted_keys(_key(r) for r in changed if not value_changed(r))
    return values, status_only


def _number(value):
    """value as a float, or None when it is not a number (a bool is not a number)."""
    if value is None or isinstance(value, bool):
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def new_value(side):
    """('number', float) or ('text', str) of a field's published value; None when it has no value. A date is matched as text."""
    if side.get("value_num") is not None:
        return "number", float(side["value_num"])
    if side.get("value_date") is not None:
        return "text", str(side["value_date"])
    if side.get("value") is None:
        return None
    n = _number(side["value"])
    return ("number", n) if n is not None else ("text", str(side["value"]))


def _row_keys(rows) -> list[tuple]:
    return sorted({(str(r["accession"]), str(r["context_id"])) for r in rows})


def _own_read(reads: dict, fld: str):
    """The field read of an observation field: the read of the same name, else the tagged form (interest_rate is read as
    interest_rate_tag). None when the field has no read."""
    return reads.get(fld) if fld in reads else reads.get(f"{fld}_tag")


# --- the questions ------------------------------------------------------------------------------------------------------------

@question("Q1", "changes SQL, a macro, a check, a reason, a tolerance, a ceiling, a pin or a generator script")
def q1_changes_code(ctx):
    changes = ctx.changes
    code = _fix(ctx).get("code_change") or (changes or {}).get("code_change")
    if code:
        return True, {"code_change": True}
    if changes is None:
        raise Unmeasured("the package did not convert to changes")
    files = [str(f) for f in ctx.changed_files or []]
    if not files and (changes.get("corrections") or changes.get("rule_entries")):
        raise Unmeasured("the package has changes but no changed file was recorded")
    other = sorted(f for f in files if f not in _own_files(ctx.cik))
    return bool(other), {"code_change": False, "changed_files": files, "outside_the_funds_two_files": other,
                         "rule_entries": len(changes.get("rule_entries") or [])}


_TEN_DIGITS = re.compile(r"(?<!\d)\d{10}(?!\d)")


@question("Q2", "can reach more than one fund")
def q2_other_funds(ctx):
    cik = str(ctx.cik)
    changes = ctx.changes
    if changes is None:
        raise Unmeasured("the package did not convert to changes")
    files = [str(f) for f in ctx.changed_files or []]
    if not files and (changes.get("corrections") or changes.get("rule_entries")):
        raise Unmeasured("the package has changes but no changed file was recorded")
    reasons = []
    shared = sorted(f for f in files if f not in _own_files(cik))
    reasons += [f"changed file {f} is not one of the fund's two files" for f in shared]
    con = facts.open_db(ctx.base_db)
    try:
        accessions = set(facts.report_dates(con, cik))
    finally:
        con.close()
    if not accessions:
        raise Unmeasured(f"the baseline holds no filing of fund {cik}")
    for i, r in enumerate(changes.get("corrections") or []):
        if str(r.get("cik")) != cik:
            reasons.append(f"correction {i} is of fund {r.get('cik')}")
        if str(r.get("source_file")) != f"{cik}.csv":
            reasons.append(f"correction {i} names the file {r.get('source_file')}")
        if r.get("accession") not in accessions:
            reasons.append(f"correction {i} names the filing {r.get('accession')}, not one of the fund's")
    for i, e in enumerate(changes.get("rule_entries") or []):
        if not isinstance(e, dict):
            reasons.append(f"rule entry {i} is not an object")
            continue
        if e.get("accession") and e["accession"] not in accessions:
            reasons.append(f"rule entry {i} names the filing {e['accession']}, not one of the fund's")
        rest = json.dumps({k: v for k, v in e.items() if k != "accession"}, sort_keys=True, default=str)
        others = sorted(set(_TEN_DIGITS.findall(rest)) - {cik})
        if others:
            reasons.append(f"rule entry {i} names {', '.join(others)}")
    return bool(reasons), {"reasons": reasons, "changed_files": files}


def _printed_sources(page, tags, reads) -> tuple[list, list]:
    """(texts, exact numbers) of one row: the printed row's cells, its headings and footnotes, the tags' displayed and text
    values and the reads' printed texts (texts); the tags' numbers and the reads' filed values (exact numbers)."""
    texts = list(page.get("cells") or [])
    texts += [h.get("text") for h in page.get("headings") or []]
    texts += [f.get("text") for f in page.get("footnotes") or []]
    texts += [t.get("displayed_text") for t in tags]
    texts += [t.get("value_text") for t in tags if _number(t.get("value_text")) is None]
    texts += [r.get("printed_text") for r in reads.values()]
    numbers = [_number(t.get("value_numeric")) for t in tags] + [_number(t.get("value_text")) for t in tags]
    numbers += [_number(r.get("value_filed")) for r in reads.values()]
    return [t for t in texts if t], [n for n in numbers if n is not None]


def _printed(kind_value, texts, numbers, loose=False) -> bool:
    kind, v = kind_value
    if kind == "number":
        match = is_printed_number_loose if loose else is_printed_number
        return match(v, texts) or equals_exact(v, numbers)
    return is_printed_text(v, texts)


def _base_row_facts(ctx, keys) -> tuple[dict, dict, dict]:
    con = facts.open_db(ctx.base_db)
    try:
        return facts.rows_page(con, keys), facts.rows_tags(con, keys), facts.rows_field_read(con, keys)
    finally:
        con.close()


@question("Q3", "a new published value is not printed")
def q3_not_printed(ctx):
    values, status_only = _split(_changed(ctx))
    with_value = [r for r in values if new_value(r["after"]) is not None]
    emptied = _sorted_keys(_key(r) for r in values if new_value(r["after"]) is None)
    if not with_value:
        return False, {"not_printed": [], "printed": [], "emptied_q4_judges": emptied, "status_only": status_only}
    pages, tags, reads = _base_row_facts(ctx, _row_keys(with_value))
    not_printed, printed, unmeasured = [], [], []
    for r in with_value:
        k = (str(r["accession"]), str(r["context_id"]))
        item = {"key": _plain_key(_key(r)), "value": new_value(r["after"])[1]}
        if pages[k]["row_index"] is None:
            unmeasured.append(dict(item, why="the row has no printed row"))
            continue
        texts, numbers = _printed_sources(pages[k], tags[k], reads[k])
        (printed if _printed(new_value(r["after"]), texts, numbers) else not_printed).append(item)
    evidence = {"not_printed": not_printed, "printed": printed, "emptied_q4_judges": emptied, "status_only": status_only}
    if unmeasured:
        evidence["unmeasured"] = unmeasured
    return bool(not_printed or unmeasured), evidence


@question("Q4", "empties a value that is filed or printed")
def q4_empties_filed(ctx):
    values, status_only = _split(_changed(ctx))
    emptied = [r for r in values if _has_value(r["before"]) and not _has_value(r["after"])]
    if not emptied:
        return False, {"emptied": [], "status_only": status_only}
    pages, tags, reads = _base_row_facts(ctx, _row_keys(emptied))
    filed, not_filed, unmeasured = [], [], []
    for r in emptied:
        k = (str(r["accession"]), str(r["context_id"]))
        read = _own_read(reads[k], r["field"])
        item = {"key": _plain_key(_key(r)), "before": r["before"]["value"]}
        if read is None:
            unmeasured.append(dict(item, why="the field has no read on its row"))
        elif read.get("value_filed") is not None or (read.get("printed_text") or "").strip():
            filed.append(dict(item, value_filed=read.get("value_filed"), printed_text=read.get("printed_text")))
        elif _printed(new_value(r["before"]), *_printed_sources(pages[k], tags[k], reads[k]), loose=True):
            # beyond the plan: the read holds nothing, but the value emptied is printed on its row (a value read from the page)
            filed.append(dict(item, value_filed=None, printed_text=None, printed_on_the_row=True))
        else:
            not_filed.append(item)
    evidence = {"emptied_filed_or_printed": filed, "emptied_not_filed": not_filed, "status_only": status_only}
    if unmeasured:
        evidence["unmeasured"] = unmeasured
    return bool(filed or unmeasured), evidence


def _same_value(kind_value, other_side) -> bool:
    other = new_value(other_side)
    if other is None:
        return False
    kind, v = kind_value
    if kind == "number":
        return other[0] == "number" and equals_exact(v, [other[1]])
    return other[0] == "text" and normal_text(v) == normal_text(other[1]) and bool(normal_text(v))


@question("Q5", "fills a field from a different field")
def q5_other_field(ctx):
    values, status_only = _split(_changed(ctx))
    with_value = [r for r in values if new_value(r["after"]) is not None]
    if not with_value:
        return False, {"filled_from": [], "status_only": status_only}
    keys = _row_keys(with_value)
    con = facts.open_db(ctx.base_db)
    try:
        fields = facts.rows_fields(con, keys)
        reads = facts.rows_field_read(con, keys)
    finally:
        con.close()
    hits, unmeasured = [], []
    for r in with_value:
        k = (str(r["accession"]), str(r["context_id"]))
        if not fields[k]:
            unmeasured.append({"key": _plain_key(_key(r)), "why": "the row has no field in the baseline"})
            continue
        kv = new_value(r["after"])
        sources = sorted(f for f, side in fields[k].items() if f != r["field"] and _same_value(kv, side))
        if not sources:
            continue
        read = _own_read(reads[k], r["field"])
        own, place = False, None
        if read is not None:
            filed = _number(read.get("value_filed"))
            numbers = [filed] if filed is not None else []
            if kv[0] == "number":
                # owner ruling 2026-12-21 (account item 5): the number at the field's own place in its printed text
                place = own_place(read.get("printed_text"), filed)
                own = is_printed_number(kv[1], place) or equals_exact(kv[1], numbers)
            else:
                texts = [read.get("printed_text")] if read.get("printed_text") else []
                own = _printed(kv, texts, numbers) or is_printed_text(kv[1], [read.get("value_filed")])
        if not own:
            hit = {"key": _plain_key(_key(r)), "value": kv[1], "equals_baseline_of": sources,
                   "own_read": None if read is None else {"value_filed": read.get("value_filed"),
                                                          "printed_text": read.get("printed_text")}}
            if place is not None:
                hit["own_place"] = place
            hits.append(hit)
    evidence = {"filled_from": hits, "status_only": status_only}
    if unmeasured:
        evidence["unmeasured"] = unmeasured
    return bool(hits or unmeasured), evidence


def _capped(keys) -> dict:
    keys = _sorted_keys(keys)
    return {"keys": keys[:KEY_CAP], "total": len(keys)}


@question("Q6", "adds or removes published rows, or moves published fair value")
def q6_published_moved(ctx):
    _need_trial(ctx)
    tolerance = _setting(ctx, "fund_value_tolerance", (int, float))
    b, t = facts.open_db(ctx.base_db), None
    try:
        t = facts.open_db(ctx.trial_db)
        b_keys, t_keys = facts.published_keys(b, ctx.cik), facts.published_keys(t, ctx.cik)
        b_fv, t_fv = facts.published_fair_value(b, ctx.cik), facts.published_fair_value(t, ctx.cik)
    finally:
        b.close()
        if t is not None:
            t.close()
    if not b_keys or not b_fv:
        raise Unmeasured(f"the baseline publishes no row or fair value of fund {ctx.cik}")
    moved, unmeasured = [], []
    for date in sorted(set(b_fv) | set(t_fv)):
        before, after = b_fv.get(date), t_fv.get(date)
        if before is None or after is None:
            unmeasured.append({"report_date": date, "baseline": before, "trial": after})
        elif abs(after - before) > tolerance:
            moved.append({"report_date": date, "baseline": before, "trial": after, "moved": after - before})
    evidence = {"added": _capped(t_keys - b_keys), "removed": _capped(b_keys - t_keys), "fair_value_moved": moved,
                "tolerance": tolerance}
    if unmeasured:
        evidence["unmeasured"] = unmeasured
    return bool(t_keys != b_keys or moved or unmeasured), evidence


def _rule_ids(text) -> list[str]:
    return [p.strip() for p in str(text).split(";") if p.strip()] if text is not None else []


@question("Q7", "rests on a class, rule or ruling marked unsure")
def q7_unsure(ctx):
    rulings = _setting(ctx, "unsure_rulings", (list,))
    cited = []
    text = json.dumps(ctx.pkg, sort_keys=True, default=str)
    for rid in rulings:
        if not isinstance(rid, str) or not rid.strip():
            raise Unmeasured(f"the setting unsure_rulings holds {rid!r}, not an id")
        if re.search(r"(?<![A-Za-z0-9_])%s(?![A-Za-z0-9_])" % re.escape(rid), text):
            cited.append(rid)
    changed = _changed(ctx)
    keys = _row_keys(changed)
    con = facts.open_db(ctx.trial_db)
    try:
        fields = facts.rows_fields(con, keys)
        ids = sorted({i for k in keys for side in fields[k].values() for i in _rule_ids(side.get("rule_id"))})
        unsure = sorted(facts.unsure_rules(con, ids))
    finally:
        con.close()
    rows_unsure, reasons, unmeasured = [], [], []
    for k in keys:
        if not fields[k]:
            unmeasured.append({"key": list(k), "why": "the changed row has no field in the trial"})
            continue
        for fld, side in sorted(fields[k].items()):
            hit = sorted(set(_rule_ids(side.get("rule_id"))) & set(unsure))
            if hit:
                rows_unsure.append({"key": [k[0], k[1], fld], "rules": hit})
            if side.get("reason") and "unsure" in str(side["reason"]).lower():
                reasons.append({"key": [k[0], k[1], fld], "reason": side["reason"]})
    evidence = {"unsure_rules": rows_unsure, "unsure_reasons": reasons, "cited_unsure_rulings": cited, "rule_ids_read": len(ids)}
    if unmeasured:
        evidence["unmeasured"] = unmeasured
    return bool(rows_unsure or reasons or cited or unmeasured), evidence


@question("Q8", "changes rows worth more than signature_fair_value_share of the fund's latest fair value")
def q8_large_share(ctx):
    share = _setting(ctx, "signature_fair_value_share", (int, float))
    changed = _changed(ctx)
    keys = _row_keys(changed)
    con = facts.open_db(ctx.base_db)
    try:
        fund = facts.published_fair_value(con, ctx.cik)
        rows = {(str(r["accession"]), str(r["context_id"])): r for r in facts.observation_rows(con, ctx.cik, keys)}
    finally:
        con.close()
    if not fund:
        raise Unmeasured(f"the baseline publishes no fair value of fund {ctx.cik}")
    latest = max(fund)
    unmeasured = []
    by_date: dict[str, float] = {}
    for k in keys:
        r = rows.get(k)
        if r is None or r.get("fair_value") is None or r.get("report_date") is None:
            unmeasured.append({"key": list(k), "why": "the changed row has no fair value in the baseline"})
            continue
        by_date[r["report_date"]] = by_date.get(r["report_date"], 0.0) + abs(float(r["fair_value"]))
    shares = []
    for date in sorted(set(by_date) | {latest}):
        total = fund.get(date)
        if total is None or total == 0:
            if date == latest or date in by_date:
                unmeasured.append({"report_date": date, "why": "no published fair value of the fund on the date"})
            continue
        part = by_date.get(date, 0.0)
        shares.append({"report_date": date, "changed_fair_value": part, "fund_fair_value": total, "share": part / abs(total),
                       "latest": date == latest})
    over = [s for s in shares if s["share"] > share]
    evidence = {"latest_report_date": latest, "shares": shares, "over": [s["report_date"] for s in over], "setting": share}
    if unmeasured:
        evidence["unmeasured"] = unmeasured
    return bool(over or unmeasured), evidence


ALL = (q1_changes_code, q2_other_funds, q3_not_printed, q4_empties_filed, q5_other_field, q6_published_moved, q7_unsure,
       q8_large_share)


def signature_test(ctx) -> dict:
    """Every question of ALL on ctx, in order, each run even when another raises. {"needs_owner": any answer is yes, "answers":
    [each question's result]}. A question that does not return its result shape answers yes."""
    answers = []
    for fn in ALL:
        try:
            res = fn(ctx)
            if not isinstance(res, dict) or not isinstance(res.get("answer"), bool):
                raise TypeError(f"{getattr(fn, 'question_id', fn)} returned {res!r}")
        except Exception as exc:  # noqa: BLE001 - the wrapper catches already; this is the last guard
            res = {"question": getattr(fn, "question_id", getattr(fn, "__name__", "?")), "answer": True,
                   "evidence": {"unmeasured": "the question raised", "error": _ascii(f"{type(exc).__name__}: {exc}")}}
        answers.append(res)
    return {"needs_owner": any(a["answer"] for a in answers) or not answers, "answers": answers}
