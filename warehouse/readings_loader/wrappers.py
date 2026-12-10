"""One wrapper's reading declarations as rule rows, correction rows and a not-loaded list."""
import csv
import json
import os
import re

from . import CORRECTION_COLUMNS, RULE_COLUMNS, LoadError, content_id

_ACCESSION = re.compile(r"\d{10}-\d{2}-\d{6}")
_DATE = r"\d{4}-\d{2}-\d{2}"
_DATED = re.compile(rf"^(?P<body>.*?)(?: from (?P<from>{_DATE}))?(?: to (?P<to>{_DATE}))?$")

FILER, SELECTED = 20, 30

# key -> (rule_class, target, action; '{}' takes the entry, selector column or '', parameter is the entry?)
_SIMPLE = {
    "filed_rate_reading": ("convention", "interest_rate", "rate_is_{}", "", False),
    "principal_usd_reference": ("convention", "principal_amount_usd", "to_usd", "", True),
    "foreign_unit_values": ("convention", "amount", "{}", "", False),
    "printed_margin_reading": ("convention", "spread", "printed_margin_{}", "", False),
    "cost_in_two_units": ("convention", "cost", "cost_{}", "", False),
    "reference_rate_columns": ("source", "reference_rate", "read_printed_column", "", True),
    "unspecified_reference_labels": ("vocabulary", "reference_rate", "label_is_unspecified", "", True),
    "equity_instrument_labels": ("vocabulary", "instrument_type", "label_is_equity", "", True),
    "printed_industry_labels": ("vocabulary", "industry", "label_is_industry", "", True),
    "detached_schedule_labels": ("scope", "scope", "detached_schedule", "", True),
    "reporting_entity_suffixes": ("scope", "scope", "set_scope_by_label_suffix", "sel_label", True),
    "reporting_entity_identifier_suffixes": ("scope", "scope", "set_scope_by_identifier_suffix", "sel_label", True),
    "cash_identifiers": ("scope", "is_cash", "set_is_cash", "sel_label", False),
    # slice 5 Task 4 (owner decision 5): 'adopt_adjacent' becomes the structural rule adopt_adjacent_rate_context,
    # built in int_rate_adjacent; any other entry names an action seeds/reading_action.csv does not list (build fails)
    "rate_only_contexts": ("convention", "interest_rate", "{}_rate_context", "", False),
}
_FILING_LISTS = {
    "units_tagged_as_par": ("shares", "units_tagged_as_par"),
    "bracketed_unsigned_values": ("amount", "bracketed_unsigned"),
}
_PROCEDURES = {"gics_industry_carry_back"}

# New-style fund rules (slice 2, Task 5): the top-level `reading_rules` list of the new pipeline's wrapper copy
# (warehouse/wrappers/<cik>.json). Each entry is an object; entry key -> rule column.
_RULE_SELECTORS = {
    "concept_namespace": "sel_concept_namespace", "concept_local": "sel_concept_local", "accession": "sel_accession",
    "axis": "sel_axis", "member": "sel_member", "label": "sel_label", "label_pattern": "sel_label_pattern",
    "feature": "sel_feature",
}
_RULE_KEYS = {"target", "action", "parameter", "valid_from", "valid_to", "evidence"} | set(_RULE_SELECTORS)
# Labels a rule's label_pattern must match (true) and must not match (false): the rule's own fixtures, kept beside it
# in the wrapper (slice 2 Task 6). They are not part of the rule, so not of its id.
_EXAMPLE_KEYS = {"label_examples_match": True, "label_examples_no_match": False}
# A namespace selector names one taxonomy: a literal scheme and host (the filer's own domain, or the standard
# taxonomy's), then a path in which '*' (glob) may stand for the dated part. Never a wildcard in the host, so a rule
# cannot reach another filer's taxonomy. The rule itself applies only to its own filer's filings.
_NAMESPACE_SELECTOR = re.compile(r"https?://[A-Za-z0-9.-]+\.[A-Za-z]{2,}/[A-Za-z0-9._/*-]*")
_CONCEPT_LOCAL = re.compile(r"[A-Za-z][A-Za-z0-9]*")


def _rule(cik, key, rule_class, target, action, parameter="", priority=FILER, **cols):
    row = {c: "" for c in RULE_COLUMNS}
    row.update(cik=cik, validity_basis="assumed_all_quarters", target=target, action=action,
               parameter=parameter, origin=f"wrapper:{key}", rule_class=rule_class, priority=priority)
    row.update(cols)
    if row["valid_from"] or row["valid_to"]:
        row["validity_basis"] = "stated"
    row["rule_id"] = content_id(row, RULE_COLUMNS, "rule_id")
    return row


def _correction(cik, key, accession, context_id, field, value, kind, **cols):
    row = {c: "" for c in CORRECTION_COLUMNS}
    row.update(cik=cik, accession=accession, context_id=context_id, field=field, value=value,
               kind=kind, store=f"wrapper:{key}", source_file=f"wrappers/{cik}.json")
    row.update(cols)
    row["correction_id"] = content_id(row, CORRECTION_COLUMNS, "correction_id")
    return row


def _text(cik, key, entry):
    if not isinstance(entry, str) or not entry.strip():
        raise LoadError(f"{cik} {key}: expected text, got {entry!r}")
    return entry.strip()


def _bad(cik, key, entry):
    return LoadError(f"{cik} {key}: cannot read entry {entry!r}")


def _accession(cik, key, entry):
    text = _text(cik, key, entry)
    if not _ACCESSION.fullmatch(text):
        raise _bad(cik, key, entry)
    return text


# A label pattern is a regular expression matched in full by DuckDB (RE2) against the first '|'-segment of a context's
# identifier label, lowercased, white space collapsed, case ignored. RE2 has no look-around and no back-references;
# a pattern using them would only fail inside the build, so they are refused here.
_RE2_UNSUPPORTED = re.compile(r"\(\?[=!<]|\\[1-9]")


def _label_pattern(cik, key, pattern):
    if not pattern:
        raise LoadError(f"{cik} {key}: label_pattern is empty")
    if _RE2_UNSUPPORTED.search(pattern):
        raise LoadError(f"{cik} {key}: label_pattern uses look-around or a back-reference (not in RE2): {pattern!r}")
    try:
        re.compile(pattern)
    except re.error as exc:
        raise LoadError(f"{cik} {key}: label_pattern is not a regular expression: {pattern!r} ({exc})") from None


def _examples(cik, key, entry, field):
    """The labels listed under an example key: a non-empty list of non-empty texts, or nothing."""
    if field not in entry:
        return []
    values = entry[field]
    if not isinstance(values, list) or not values or any(not isinstance(v, str) or not v.strip() for v in values):
        raise LoadError(f"{cik} {key}: {field} must be a non-empty list of labels in {entry!r}")
    if "label_pattern" not in entry and entry.get("action") != "label_split":
        raise LoadError(f"{cik} {key}: {field} needs a label_pattern in {entry!r}")
    return [v.strip() for v in values]


# Rule kind label_split (loader version 9, text slice L task L2): how one fund's identifier labels are cut into parts,
# in one format, between two dates. The parameter is an object:
#   pattern       matched in FULL against the whole label (DuckDB regexp_full_match, case as the pattern says); named
#                 groups are the parts it cuts out. No look-around, no back-reference (RE2 has none).
#   parts         the group names, in the order they sit in the label (every one a group of the pattern)
#   separators    the text that sits between parts (for example "," or "|"); each occurs in some must-match example
#   format        the format's name; two rules of one fund and format may not overlap in time
#   source_grade  checked, matches_few_rows, untested or owner (what the rule's cut has been shown to be)
# `head` stands for text the rule cannot cut further (Apollo: industry, brand and issuer, which task L3 cuts at the
# printed heading texts). The pattern is matched to the label's CORE text: the row number, the affiliation text and the
# marker phrase are cut out first by int_label (and a number int_label holds stays in the core), so a pattern has no
# group for them (controller ruling 13). `cases` (below) assert the cut of invented or real core texts.
LABEL_PARTS = ("head", "issuer", "instrument_text", "rate_text", "maturity_text")
# Controller ruling 13: the row number, the affiliation text and the marker belong to int_label alone. A rule's pattern
# describes the label's CORE text (those decorations already cut out) and has no group for them, named or unnamed digits.
_DECORATION_PARTS = ("row_number", "affiliation_marker", "marker")
_GRADES = ("checked", "matches_few_rows", "untested", "owner")
_LABEL_SPLIT_KEYS = {"pattern", "parts", "separators", "format", "source_grade", "cases"}
# Optional key head_cut (loader version 12, text slice L task L3 fix round 2), allowed only where the parts hold `head`:
#   {"not_a_name": [lower case words], "cases": [{"head": text, "h1": level 1 heading, "h0": level 0 heading or null,
#                                              "issuer": the issuer the cut gives or null, "h0_cut": whether level 0 is cut off,
#                                              optionally "known_wrong": true, the case asserts a cut known to be wrong}]}
# not_a_name: words (legal forms, generic words) that do not make a company name by themselves; the text left after a level 0
# heading is cut off only if it holds a word outside the list (macro label_head_cut). The cases are run by the dbt test
# label_head_cut_cases on the same macro; the loader checks their shape only.
_HEAD_CUT_KEYS = {"not_a_name", "cases"}
# Optional key cut (loader version 13, text slice L task L3 fix round 3, controller ruling 22): {separator, occurrence, instrument_words,
# tail_is_name}, the same object as the label_source cut. The rule's pattern is then the whole core (parts: issuer only); the
# issuer text is cut at the separator (first or last occurrence) into issuer and instrument_text where the tail holds an instrument
# word and does not match tail_is_name, and left whole otherwise (a refused cut leaves the tail in the issuer). The cases assert
# both: they need a case it cuts, one refused for no_instrument_word, one for tail_is_name and one with no separator.
# cases: [{"label": core text, "parts": {part: its text}}]. The label must fit the pattern and every part the pattern
# names must equal the case's text (a part the group did not match is left out of "parts"): the cut is asserted, not the fit.


def _label_split(cik, key, entry, e, listed):
    """Check one label_split entry (e: its stripped fields). Returns (format, valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    if not isinstance(param, dict) or not (_LABEL_SPLIT_KEYS <= set(param) <= _LABEL_SPLIT_KEYS | {"head_cut", "cut"}):
        raise LoadError(f"{cik} {key}: label_split parameter must be an object with exactly "
                        f"{', '.join(sorted(_LABEL_SPLIT_KEYS))} (and optionally head_cut, cut) in {entry!r}")
    if e["target"] != "label_split":
        raise LoadError(f"{cik} {key}: a label_split rule has target label_split in {entry!r}")
    if any(e.get(k) for k in _RULE_SELECTORS):
        raise LoadError(f"{cik} {key}: a label_split rule has no selector in {entry!r}")
    pattern, parts, seps = param["pattern"], param["parts"], param["separators"]
    fmt = param["format"]
    if not isinstance(fmt, str) or not fmt.strip():
        raise LoadError(f"{cik} {key}: label_split format is empty in {entry!r}")
    if param["source_grade"] not in _GRADES:
        raise LoadError(f"{cik} {key}: label_split source_grade must be one of {', '.join(_GRADES)} in {entry!r}")
    if not isinstance(pattern, str) or not pattern.strip():
        raise LoadError(f"{cik} {key}: label_split pattern is empty in {entry!r}")
    if _RE2_UNSUPPORTED.search(pattern):
        raise LoadError(f"{cik} {key}: label_split pattern uses look-around or a back-reference (not in RE2): {pattern!r}")
    try:
        compiled = re.compile(pattern)
    except re.error as exc:
        raise LoadError(f"{cik} {key}: label_split pattern is not a regular expression: {pattern!r} ({exc})") from None
    if (not isinstance(parts, list) or not parts or len(set(parts)) != len(parts)
            or any(p not in LABEL_PARTS for p in parts)):
        bad = [p for p in (parts if isinstance(parts, list) else []) if p in _DECORATION_PARTS]
        why = f" ({', '.join(bad)} belong to int_label, ruling 13)" if bad else ""
        raise LoadError(f"{cik} {key}: label_split parts must be a list of distinct names from "
                        f"{', '.join(LABEL_PARTS)}{why}")
    if "issuer" not in parts and "head" not in parts:
        raise LoadError(f"{cik} {key}: label_split parts must hold issuer (or head) in {entry!r}")
    if set(compiled.groupindex) != set(parts) or any(compiled.groupindex[p] != i + 1 for i, p in enumerate(parts)):
        raise LoadError(f"{cik} {key}: label_split parts must be the pattern's named groups, in order: "
                        f"{parts} against {sorted(compiled.groupindex)}")
    if compiled.groups != len(parts):
        raise LoadError(f"{cik} {key}: label_split pattern has a group that is not a part (use (?:...))")
    if not isinstance(seps, list) or not seps or any(not isinstance(s, str) or not s for s in seps):
        raise LoadError(f"{cik} {key}: label_split separators must be a non-empty list of texts in {entry!r}")
    if not e.get("valid_from"):
        raise LoadError(f"{cik} {key}: a label_split rule needs valid_from (a format has dates) in {entry!r}")
    if e.get("valid_to") and e["valid_to"] < e["valid_from"]:
        raise LoadError(f"{cik} {key}: valid_to is before valid_from in {entry!r}")
    if not listed["label_examples_match"] or not listed["label_examples_no_match"]:
        raise LoadError(f"{cik} {key}: a label_split rule needs label_examples_match and label_examples_no_match")
    for field, expected in _EXAMPLE_KEYS.items():
        for label in listed[field]:
            if bool(compiled.fullmatch(label)) is not expected:
                raise LoadError(f"{cik} {key}: example {label!r} in {field} contradicts the pattern {pattern!r}")
    for sep in seps:
        if sep.strip() and not any(sep.strip() in label for label in listed["label_examples_match"]):
            raise LoadError(f"{cik} {key}: no must-match example holds the separator {sep!r}")
    if "cut" in param:
        _check_cut_object(cik, key, entry, param["cut"], "label_split")
        if parts != ["issuer"]:
            raise LoadError(f"{cik} {key}: a label_split rule with a cut has the parts [issuer] (the pattern is the whole core) in {entry!r}")
    if "head_cut" in param:
        hc = param["head_cut"]
        if "head" not in parts:
            raise LoadError(f"{cik} {key}: head_cut needs a rule that names the part head in {entry!r}")
        words = hc.get("not_a_name") if isinstance(hc, dict) else None
        if (not isinstance(hc, dict) or set(hc) != _HEAD_CUT_KEYS or not isinstance(words, list) or not words
                or any(not isinstance(x, str) or not re.fullmatch(r"[a-z0-9]+", x) for x in words)
                or len(set(words)) != len(words)):
            raise LoadError(f"{cik} {key}: head_cut is {{not_a_name: distinct lower case words, cases}} in {entry!r}")
        hcases = hc["cases"]
        if not isinstance(hcases, list) or not hcases or any(
                not isinstance(c, dict) or (set(c) - {"known_wrong"}) != {"head", "h1", "h0", "issuer", "h0_cut"}
                or not isinstance(c.get("known_wrong", False), bool)
                or not isinstance(c["head"], str) or not isinstance(c["h1"], str) or not isinstance(c["h0_cut"], bool)
                for c in hcases):
            raise LoadError(f"{cik} {key}: head_cut cases are {{head, h1, h0, issuer, h0_cut}} in {entry!r}")
    cases = param["cases"]
    if not isinstance(cases, list) or not cases:
        raise LoadError(f"{cik} {key}: label_split cases must be a non-empty list in {entry!r}")
    cut_seen = set()
    for case in cases:
        if (not isinstance(case, dict) or set(case) != {"label", "parts"} or not isinstance(case["label"], str)
                or not isinstance(case["parts"], dict)):
            raise LoadError(f"{cik} {key}: a label_split case is {{label, parts}}: {case!r}")
        m = compiled.fullmatch(case["label"])
        if not m:
            raise LoadError(f"{cik} {key}: case {case['label']!r} does not fit the pattern")
        cut = {p: m.group(p) for p in parts if m.group(p) is not None}
        if "cut" in param:
            head, tail, refusal, _held = _source_cut(param["cut"], cut["issuer"])
            if tail is not None:
                cut = {"issuer": head, "instrument_text": tail}
            cut_seen.add("cut" if tail is not None else refusal or "no_separator")
        if cut != case["parts"]:
            raise LoadError(f"{cik} {key}: case {case['label']!r} is cut {cut}, the case says {case['parts']}")
    if "cut" in param and not {"cut", "no_instrument_word", "tail_is_name", "no_separator"} <= cut_seen:
        raise LoadError(f"{cik} {key}: a label_split rule with a cut needs a case it cuts, a case refused for "
                        f"no_instrument_word, one refused for tail_is_name and one with no separator (has {sorted(cut_seen)})")
    return fmt, e["valid_from"], e.get("valid_to", "")


# Rule kind label_source (loader version 10, text slice L task L4): where a fund's printed schedule table holds the issuer
# and the instrument, for one table signature (int_page_schedule.table_signature: the leaf column signatures joined by
# '|'), between two dates. The parameter is an object:
#   table_signature    the signature the rule is keyed on
#   issuer_column      the leaf signature (int_page_column.header_signature) of the column that holds the issuer; one of
#                      the signature's own columns
#   instrument_column  the leaf signature of the column that holds the instrument text, or null (the issuer cell may then
#                      print "Issuer <separator> Instrument": see cut)
#   carry              nearest_issuer_row (an empty issuer cell takes the issuer of the nearest row above it in the same
#                      schedule that has an issuer cell, if that row has tagged facts; a row without facts is a heading and
#                      gives nothing) or none
#   cut                null, or {separator, occurrence, instrument_words, tail_is_name}. Controller ruling 18 (task L4 fix round 1): the
#                      cut reads the cell alone, never the label. The cell is split at the first or last (occurrence) occurrence
#                      of the separator, a literal text. It is cut when head and tail are not empty, the tail holds an instrument
#                      word (instrument_words, a regular expression, matched anywhere, case ignored) and the tail does not match
#                      tail_is_name (a regular expression: a legal-form ending, or a closing bracket with no opening one, which
#                      says the tail is part of a company name). Refused otherwise: the whole cell is the issuer and the text after
#                      the separator is held beside the field (tail), with the reason (empty_part, no_instrument_word, tail_is_name).
#   source_grade       checked, matches_few_rows, untested or owner
#   cases              [{row: {leaf signature: cell text}, issuer, instrument}]: the issuer and the instrument the rule reads
#                      from that row (instrument null: none). For a rule with a cut each case also says `tail` (the held tail, or
#                      null) and `refusal` (the reason, or null), and the rule needs a case it cuts, a case refused for each reason
#                      it can give (no_instrument_word and tail_is_name) and a case with no separator.
_SOURCE_KEYS = {"table_signature", "issuer_column", "instrument_column", "carry", "cut", "source_grade", "cases"}
_SOURCE_CUT_KEYS = {"separator", "occurrence", "instrument_words", "tail_is_name"}
_SOURCE_CARRY = ("nearest_issuer_row", "none")


def _source_cut(cut, text):
    """(issuer, instrument, refusal, tail) the cut reads from a cell text (marks are not handled here). With no separator:
    (text, None, None, None). Refused: (text, None, reason, tail). Cut: (head, tail, None, None).
    Bracket guard (L11 A1; the same rule as macro label_dash_cut and int_page_name_cell): a tail that tail_is_name refuses only because
    the separator sat inside a bracket is cut anyway when the tail ends in ')', holds no other bracket, the head holds more '(' than ')',
    and the tail without the bracket holds an instrument word and does not match tail_is_name. The bracket goes back to the issuer:
    "A (B - Class A Units)" is (issuer "A (B)", instrument "Class A Units"); the issuer is then not a verbatim slice of the text.
    L11 fix round 1 (review M12): this runs on the raw text, footnote marks included, while the page (int_page_name_cell, macro page_name_read)
    and the label cut run the guard after removing the marks at the end. A cell "A (B - Class A Units) (3)" is therefore cut on the page and
    refused here (its tail does not end in ')'). No such cell is in a rule's cases or in the five funds' data today; the loader uses this
    function only to check a rule's own cases."""
    parts = text.split(cut["separator"])
    if len(parts) == 1:
        return text, None, None, None
    if cut["occurrence"] == "last":
        head, tail = cut["separator"].join(parts[:-1]).strip(), parts[-1].strip()
    else:
        head, tail = parts[0].strip(), cut["separator"].join(parts[1:]).strip()
    inner = tail[:-1].strip() if tail.endswith(")") else None
    moved = (bool(head) and inner and "(" not in inner and ")" not in inner and head.count("(") > head.count(")")
             and re.search(cut["instrument_words"], inner, re.I)
             and not (cut["tail_is_name"] and re.search(cut["tail_is_name"], inner, re.I)))
    if not head or not tail:
        refusal = "empty_part"
    elif not re.search(cut["instrument_words"], tail, re.I):
        refusal = "no_instrument_word"
    elif moved:
        return head + ")", inner, None, None
    elif cut["tail_is_name"] and re.search(cut["tail_is_name"], tail, re.I):
        refusal = "tail_is_name"
    else:
        return head, tail, None, None
    return text, None, refusal, tail


def _check_cut_object(cik, key, entry, cut, kind):
    """The shape of a cut object {separator, occurrence, instrument_words, tail_is_name} (label_source and label_split)."""
    if not isinstance(cut, dict) or set(cut) != _SOURCE_CUT_KEYS:
        raise LoadError(f"{cik} {key}: {kind} cut is null or {{{', '.join(sorted(_SOURCE_CUT_KEYS))}}}: {cut!r}")
    if cut["occurrence"] not in ("first", "last"):
        raise LoadError(f"{cik} {key}: {kind} cut occurrence must be first or last: {cut['occurrence']!r}")
    name = cut["tail_is_name"]
    if not isinstance(name, str) or not name.strip() or _RE2_UNSUPPORTED.search(name):
        raise LoadError(f"{cik} {key}: {kind} tail_is_name is empty or uses look-around: {name!r}")
    try:
        re.compile(name)
    except re.error as exc:
        raise LoadError(f"{cik} {key}: {kind} tail_is_name is not a regular expression ({exc})") from None
    if not isinstance(cut["separator"], str) or not cut["separator"].strip():
        raise LoadError(f"{cik} {key}: {kind} cut separator is empty in {entry!r}")
    words = cut["instrument_words"]
    if not isinstance(words, str) or not words.strip() or _RE2_UNSUPPORTED.search(words):
        raise LoadError(f"{cik} {key}: {kind} instrument_words is empty or uses look-around: {words!r}")
    try:
        re.compile(words)
    except re.error as exc:
        raise LoadError(f"{cik} {key}: {kind} instrument_words is not a regular expression ({exc})") from None

def _label_source(cik, key, entry, e):
    """Check one label_source entry (e: its stripped fields). Returns (table_signature, valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    if not isinstance(param, dict) or set(param) != _SOURCE_KEYS:
        raise LoadError(f"{cik} {key}: label_source parameter must be an object with exactly "
                        f"{', '.join(sorted(_SOURCE_KEYS))} in {entry!r}")
    if e["target"] != "label_source" or e["action"] != "label_source":
        raise LoadError(f"{cik} {key}: a label_source rule has target and action label_source in {entry!r}")
    if any(e.get(k) for k in _RULE_SELECTORS):
        raise LoadError(f"{cik} {key}: a label_source rule has no selector in {entry!r}")
    sig, issuer_col, instr_col = param["table_signature"], param["issuer_column"], param["instrument_column"]
    if not isinstance(sig, str) or not sig.strip():
        raise LoadError(f"{cik} {key}: label_source table_signature is empty in {entry!r}")
    columns = sig.split("|")
    if not isinstance(issuer_col, str) or issuer_col not in columns:
        raise LoadError(f"{cik} {key}: label_source issuer_column {issuer_col!r} is not a column of {sig!r}")
    if instr_col is not None and (not isinstance(instr_col, str) or instr_col not in columns or instr_col == issuer_col):
        raise LoadError(f"{cik} {key}: label_source instrument_column {instr_col!r} must be null or another column "
                        f"of {sig!r}")
    if param["carry"] not in _SOURCE_CARRY:
        raise LoadError(f"{cik} {key}: label_source carry must be one of {', '.join(_SOURCE_CARRY)} in {entry!r}")
    if param["source_grade"] not in _GRADES:
        raise LoadError(f"{cik} {key}: label_source source_grade must be one of {', '.join(_GRADES)} in {entry!r}")
    cut = param["cut"]
    if cut is not None:
        _check_cut_object(cik, key, entry, cut, "label_source")
        if instr_col is not None:
            raise LoadError(f"{cik} {key}: a label_source rule with a cut has no instrument_column (one cell is printed)")
    if not e.get("valid_from"):
        raise LoadError(f"{cik} {key}: a label_source rule needs valid_from (a table signature has dates) in {entry!r}")
    if e.get("valid_to") and e["valid_to"] < e["valid_from"]:
        raise LoadError(f"{cik} {key}: valid_to is before valid_from in {entry!r}")
    cases = param["cases"]
    if not isinstance(cases, list) or not cases:
        raise LoadError(f"{cik} {key}: label_source cases must be a non-empty list in {entry!r}")
    seen = set()
    want = {"row", "issuer", "instrument"} | ({"tail", "refusal"} if cut is not None else set())
    for case in cases:
        if (not isinstance(case, dict) or set(case) != want
                or not isinstance(case["row"], dict) or issuer_col not in case["row"]):
            raise LoadError(f"{cik} {key}: a label_source case is {{{', '.join(sorted(want))}}} (row with the issuer "
                            f"column): {case!r}")
        if any(c not in columns for c in case["row"]):
            raise LoadError(f"{cik} {key}: case row names a column that {sig!r} does not have: {case!r}")
        issuer, instrument = case["row"][issuer_col], None
        read = None
        if cut is not None:
            issuer, instrument, refusal, tail = _source_cut(cut, issuer)
            read = (issuer, instrument, tail, refusal)
            seen.add("cut" if instrument is not None else refusal or "no_separator")
        elif instr_col is not None:
            instrument = case["row"].get(instr_col)
        stated = (case["issuer"], case["instrument"]) + ((case["tail"], case["refusal"]) if cut is not None else ())
        if (read or (issuer, instrument)) != stated:
            raise LoadError(f"{cik} {key}: case {case['row']!r} reads {read or (issuer, instrument)}, the case says {stated}")
    if cut is not None and not {"cut", "no_instrument_word", "tail_is_name", "no_separator"} <= seen:
        raise LoadError(f"{cik} {key}: a label_source rule with a cut needs a case it cuts, a case refused for "
                        f"no_instrument_word, one refused for tail_is_name and one with no separator (has {sorted(seen)})")
    return sig, e["valid_from"], e.get("valid_to", "")


# Rule kind class_text (loader version 14, text slice C task C3): one printed text of one fund, mapped once to the three class
# fields. The parameter is an object with exactly these keys:
#   source           instrument_text (the published instrument text of a position) or heading (a heading text above it)
#   text             the match key: the printed text normalised as the page models normalise it, case-folded (instrument text:
#                    lower(name_norm); heading: page_heading_key, which also removes '(continued)', bracketed marks and white
#                    space). The dbt test class_text_rule_key_matches_printed checks it against text_printed with the same
#                    macros; this loader does not normalise text (no second definition).
#   text_printed     one verbatim spelling
#   category, lien, instrument_type   a value of seed class_category / class_lien / class_type, or "" (the text does not state it)
#   under_category   a list of class_category values: the rule fires only under a heading of one of them ([] = always). Only an
#                    instrument_text rule may have one
#   states_no_class  true for a text deliberately mapped to nothing (the three fields empty, note says why)
#   unsure_other     "" or the other candidate the mapper weighed (the text is on the owner's unsure list)
#   note             why, for a non-obvious mapping ("" allowed only where the mapping is plain)
#   issuer_kind      OPTIONAL key (task C3 fix round 1, controller ruling 11): "" or fund_vehicle. The text states that the issuer
#                    is a fund, joint venture or vehicle; it is a statement about the issuer, apart from the instrument's category
#                    (an industry heading "Investment Funds and Vehicles" states fund_vehicle and no category). company is never
#                    stated by a text: it is the default applied later. A missing key reads as "".
# A lien needs a category that takes one (class_category.takes_lien); a lien with no category is refused (ruling 10: in these
# lists only debt takes a lien, and a lien with no category cannot roll up).
# Two rules of one fund, source and text may not be in force at the same time under overlapping conditions (an empty condition
# overlaps every condition).
_CLASS_TEXT_KEYS = {"source", "text", "text_printed", "category", "lien", "instrument_type", "under_category",
                    "states_no_class", "unsure_other", "note"}
_CLASS_TEXT_OPTIONAL = {"issuer_kind"}
_CLASS_ISSUER_KINDS = ("", "fund_vehicle")
_CLASS_SOURCES = ("instrument_text", "heading")
# the three global value lists are read from the dbt project's seeds (one definition; the loader runs inside warehouse/)
_SEEDS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "seeds")
_CLASS_LISTS = None


def class_lists():
    """{'category': {value: takes_lien}, 'lien': {value: False}, 'instrument_type': {value: False}} from the three global seeds."""
    global _CLASS_LISTS
    if _CLASS_LISTS is None:
        out = {}
        for field, seed in (("category", "class_category"), ("lien", "class_lien"), ("instrument_type", "class_type")):
            with open(os.path.join(_SEEDS, f"{seed}.csv"), encoding="utf-8", newline="") as fh:
                out[field] = {r["value"]: (r.get("takes_lien") == "true") for r in csv.DictReader(fh)}
        _CLASS_LISTS = out
    return _CLASS_LISTS


def _class_text(cik, key, entry, e):
    """Check one class_text entry (e: its stripped fields). Returns (source, text, under_category, valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    if not isinstance(param, dict) or not (_CLASS_TEXT_KEYS <= set(param) <= _CLASS_TEXT_KEYS | _CLASS_TEXT_OPTIONAL):
        raise LoadError(f"{cik} {key}: class_text parameter must be an object with exactly "
                        f"{', '.join(sorted(_CLASS_TEXT_KEYS))} (and optionally issuer_kind) in {entry!r}")
    issuer_kind = param.get("issuer_kind", "")
    if not isinstance(issuer_kind, str) or issuer_kind not in _CLASS_ISSUER_KINDS:
        raise LoadError(f"{cik} {key}: class_text issuer_kind must be empty or fund_vehicle in {entry!r}")
    if e["target"] != "class_text" or e["action"] != "class_text":
        raise LoadError(f"{cik} {key}: a class_text rule has target and action class_text in {entry!r}")
    if any(e.get(k) for k in _RULE_SELECTORS):
        raise LoadError(f"{cik} {key}: a class_text rule has no selector in {entry!r}")
    if param["source"] not in _CLASS_SOURCES:
        raise LoadError(f"{cik} {key}: class_text source must be one of {', '.join(_CLASS_SOURCES)} in {entry!r}")
    for k in ("text", "text_printed"):
        if not isinstance(param[k], str) or not param[k].strip() or param[k] != param[k].strip():
            raise LoadError(f"{cik} {key}: class_text {k} must be a non-empty text without outer spaces in {entry!r}")
    if param["text"] != param["text"].lower():
        raise LoadError(f"{cik} {key}: class_text text is the case-folded key in {entry!r}")
    for k in ("unsure_other", "note"):
        if not isinstance(param[k], str):
            raise LoadError(f"{cik} {key}: class_text {k} must be a text in {entry!r}")
    lists = class_lists()
    for k in ("category", "lien", "instrument_type"):
        if not isinstance(param[k], str) or (param[k] and param[k] not in lists[k]):
            raise LoadError(f"{cik} {key}: class_text {k} {param[k]!r} is not a value of its list in {entry!r}")
    if param["lien"] and not param["category"]:
        raise LoadError(f"{cik} {key}: class_text lien {param['lien']!r} with no category (ruling 10) in {entry!r}")
    if param["lien"] and not lists["category"][param["category"]]:
        raise LoadError(f"{cik} {key}: class_text lien {param['lien']!r} on category {param['category']!r}, which takes no lien")
    under = param["under_category"]
    if (not isinstance(under, list) or len(set(under)) != len(under)
            or any(not isinstance(u, str) or u not in lists["category"] for u in under)):
        raise LoadError(f"{cik} {key}: class_text under_category must be a list of distinct category values in {entry!r}")
    if under and param["source"] != "instrument_text":
        raise LoadError(f"{cik} {key}: only an instrument_text rule may have under_category in {entry!r}")
    if under != sorted(under):
        raise LoadError(f"{cik} {key}: class_text under_category must be sorted in {entry!r}")
    if not isinstance(param["states_no_class"], bool):
        raise LoadError(f"{cik} {key}: class_text states_no_class must be true or false in {entry!r}")
    stated = any(param[k] for k in ("category", "lien", "instrument_type")) or bool(issuer_kind)
    if param["states_no_class"] and (stated or not param["note"].strip() or under):
        raise LoadError(f"{cik} {key}: a states_no_class rule has no value, no condition and a note in {entry!r}")
    if not param["states_no_class"] and not stated:
        raise LoadError(f"{cik} {key}: a class_text rule states a value or is states_no_class in {entry!r}")
    if e.get("valid_to") and e.get("valid_from") and e["valid_to"] < e["valid_from"]:
        raise LoadError(f"{cik} {key}: valid_to is before valid_from in {entry!r}")
    return param["source"], param["text"], under, e.get("valid_from", ""), e.get("valid_to", "")


# Rule kind block_layout (loader version 15, totals slice task T5): one layout fact of one fund's printed schedule that decides
# which rows belong to a printed total's block. It never changes an amount. The parameter is an object:
#   layout       one of the keys of _BLOCK_LAYOUTS (below)
#   fitted_from  the accessions of the FITTED filings the rule was written from (sorted, distinct, at least one;
#                pytest test_block_layout_rules checks them against warehouse/scripts/totals/holdout_2026-11-30.csv)
#   note         why, short ("" allowed)
# and the layout's own keys. A "key" is a page key: a printed total label through macro page_total_label_key, or a heading
# text through macro page_heading_key (lower case, no white space); the loader checks only the shape, the dbt models match
# exactly. Layouts (model int_block_open says how each is applied):
#   unlabelled_open       kinds (sorted list of issuer, industry, class, affiliation), opens_at (nearest_heading: the nearest
#                         heading of `level` above; first_column_row: the row above the nearest position row whose first
#                         column cell is printed, not above the nearest heading), level (an integer for nearest_heading,
#                         null for first_column_row). An unlabelled total whose innermost kind is in kinds opens there.
#   label_heading         label_keys (sorted list), opens_at (heading: the nearest heading above whose key is heading_key;
#                         schedule_start: every position above in the schedule; nothing: no position of its own schedule),
#                         heading_key (a key for heading, null otherwise). The label words differ from the heading's.
#   affiliation_in_class  label_keys, heading_level, affiliation_keys (sorted list). The members are the positions above the
#                         total in its schedule whose heading at heading_level ends in " - " and an affiliation whose key is
#                         in affiliation_keys (affiliation printed inside each class section).
#   other_schedule        label_keys, heading_keys (sorted list). The block also holds the positions printed in ANOTHER
#                         schedule of the filing whose nearest heading's key is in heading_keys.
#   line_member           line_label_key, label_keys. The printed line whose label key is line_label_key (a cash line, not a
#                         sum of rows) is a member of the blocks whose label key is in label_keys; it is no block itself.
# Two rules of one fund in force at the same time may not decide the same thing: unlabelled_open rules sharing a kind;
# label_heading or affiliation_in_class rules sharing a label key (both open the block); other_schedule rules sharing a
# label key and a heading key; line_member rules sharing a line_label_key.
_BLOCK_COMMON = {"layout", "fitted_from", "note"}
_BLOCK_LAYOUTS = {
    "unlabelled_open": {"kinds", "opens_at", "level"},
    "label_heading": {"label_keys", "opens_at", "heading_key"},
    "affiliation_in_class": {"label_keys", "heading_level", "affiliation_keys"},
    "other_schedule": {"label_keys", "heading_keys"},
    "line_member": {"line_label_key", "label_keys"},
}
_BLOCK_KINDS = ("issuer", "industry", "class", "affiliation")
_PAGE_KEY = re.compile(r"[^\sA-Z]+")


def _page_key(cik, key, entry, name, value):
    if not isinstance(value, str) or not _PAGE_KEY.fullmatch(value):
        raise LoadError(f"{cik} {key}: block_layout {name} must be a page key (lower case, no white space) in {entry!r}")
    return value


def _key_list(cik, key, entry, name, values, allowed=None):
    if (not isinstance(values, list) or not values or len(set(values)) != len(values) or values != sorted(values)
            or any(not isinstance(v, str) for v in values)):
        raise LoadError(f"{cik} {key}: block_layout {name} must be a sorted list of distinct texts in {entry!r}")
    for v in values:
        if allowed is not None:
            if v not in allowed:
                raise LoadError(f"{cik} {key}: block_layout {name} value {v!r} is not one of {', '.join(allowed)}")
        else:
            _page_key(cik, key, entry, name, v)
    return values


def _level(cik, key, entry, name, value):
    if not isinstance(value, int) or isinstance(value, bool) or value < 0:
        raise LoadError(f"{cik} {key}: block_layout {name} must be an integer of 0 or more in {entry!r}")
    return value


def _block_layout(cik, key, entry, e):
    """Check one block_layout entry (e: its stripped fields). Returns (layout, [claims], valid_from, valid_to): a claim is
    what two rules in force at once may not both decide."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    layout = param.get("layout") if isinstance(param, dict) else None
    if layout not in _BLOCK_LAYOUTS:
        raise LoadError(f"{cik} {key}: block_layout parameter must be an object whose layout is one of "
                        f"{', '.join(_BLOCK_LAYOUTS)} in {entry!r}")
    if set(param) != _BLOCK_COMMON | _BLOCK_LAYOUTS[layout]:
        raise LoadError(f"{cik} {key}: block_layout {layout} parameter must have exactly "
                        f"{', '.join(sorted(_BLOCK_COMMON | _BLOCK_LAYOUTS[layout]))} in {entry!r}")
    if e["target"] != "block_layout" or e["action"] != "block_layout":
        raise LoadError(f"{cik} {key}: a block_layout rule has target and action block_layout in {entry!r}")
    if any(e.get(k) for k in _RULE_SELECTORS):
        raise LoadError(f"{cik} {key}: a block_layout rule has no selector in {entry!r}")
    fitted = param["fitted_from"]
    if (not isinstance(fitted, list) or not fitted or len(set(fitted)) != len(fitted) or fitted != sorted(fitted)
            or any(not isinstance(a, str) or not _ACCESSION.fullmatch(a) for a in fitted)):
        raise LoadError(f"{cik} {key}: block_layout fitted_from must be a sorted list of distinct accessions in {entry!r}")
    if not isinstance(param["note"], str):
        raise LoadError(f"{cik} {key}: block_layout note must be a text in {entry!r}")
    claims = []
    if layout == "unlabelled_open":
        kinds = _key_list(cik, key, entry, "kinds", param["kinds"], _BLOCK_KINDS)
        if param["opens_at"] == "nearest_heading":
            _level(cik, key, entry, "level", param["level"])
        elif param["opens_at"] == "first_column_row":
            if param["level"] is not None:
                raise LoadError(f"{cik} {key}: block_layout first_column_row takes level null in {entry!r}")
        else:
            raise LoadError(f"{cik} {key}: block_layout unlabelled_open opens_at must be nearest_heading or "
                            f"first_column_row in {entry!r}")
        claims = [("kind", k) for k in kinds]
    else:
        if layout == "line_member":
            _page_key(cik, key, entry, "line_label_key", param["line_label_key"])
            claims = [("line", param["line_label_key"])]
        labels = _key_list(cik, key, entry, "label_keys", param["label_keys"])
        if layout == "label_heading":
            if param["opens_at"] == "heading":
                _page_key(cik, key, entry, "heading_key", param["heading_key"])
            elif param["opens_at"] in ("schedule_start", "nothing"):
                if param["heading_key"] is not None:
                    raise LoadError(f"{cik} {key}: block_layout {param['opens_at']} takes heading_key null in {entry!r}")
            else:
                raise LoadError(f"{cik} {key}: block_layout label_heading opens_at must be heading, schedule_start or "
                                f"nothing in {entry!r}")
            claims = [("open", k) for k in labels]
        elif layout == "affiliation_in_class":
            _level(cik, key, entry, "heading_level", param["heading_level"])
            _key_list(cik, key, entry, "affiliation_keys", param["affiliation_keys"])
            claims = [("open", k) for k in labels]
        elif layout == "other_schedule":
            headings = _key_list(cik, key, entry, "heading_keys", param["heading_keys"])
            claims = [("other", k, h) for k in labels for h in headings]
    for d in ("valid_from", "valid_to"):
        if e.get(d) and not re.fullmatch(_DATE, e[d]):
            raise LoadError(f"{cik} {key}: {d} must read YYYY-MM-DD in {entry!r}")
    if e.get("valid_to") and e.get("valid_from") and e["valid_to"] < e["valid_from"]:
        raise LoadError(f"{cik} {key}: valid_to is before valid_from in {entry!r}")
    return layout, claims, e.get("valid_from", ""), e.get("valid_to", "")


# Rule kinds industry_heading and industry_member (loader version 16, text slice I task I1). Both need valid_from (the
# quarters they were written from); valid_to may be open. Neither has a selector.
#   industry_heading  which printed heading level carries the fund's industry, and the texts at that level that are not
#                     industries. The parameter is an object with exactly:
#                       level         the heading level (int_page_heading.level, an integer of 0 or more)
#                       not_industry  a list (may be empty) of {key, kind, text_printed}, sorted by key, keys distinct: key is the
#                                     heading's page key (macro page_heading_key; the dbt test industry_heading_not_industry_key_matches_printed
#                                     checks it against text_printed), kind one of _NOT_INDUSTRY_KINDS (what the text is), text_printed
#                                     one verbatim spelling. A heading at the level whose key is listed gives no industry; any other
#                                     heading at the level is the industry as printed.
#                       note          why, short ("" allowed)
#                     Two industry_heading rules of one fund may not be in force at the same time (both would decide the level).
#   industry_member   one tagged industry member that names a printed industry by another name (a synonym: a generic sector
#                     member over the fund's own word). A member whose name already equals the heading by string (macro
#                     industry_member_name_key) needs no rule. The parameter is an object with exactly:
#                       member            the member as filed, prefix and local name ('us-gaap:HealthcareSectorMember')
#                       industry_key      the page key of the printed industry it names (macro page_heading_key)
#                       industry_printed  one verbatim spelling of that industry
#                       note              why, short ("" allowed)
#                     Two industry_member rules of one fund and member may not be in force at the same time.
_INDUSTRY_HEADING_KEYS = {"level", "not_industry", "note"}
_NOT_INDUSTRY_ENTRY_KEYS = {"key", "kind", "text_printed"}
# vehicle_or_financing (owner ruling 2026-12-09): a text the filer prints at the industry level that names a fund, vehicle or
# financing form, not the industry of a company ("Investment Funds and Vehicles", "Asset Backed Securities")
_NOT_INDUSTRY_KINDS = ("cash", "commitments", "joint_venture", "section", "structured_finance", "vehicle_or_financing")
_INDUSTRY_MEMBER_KEYS = {"member", "industry_key", "industry_printed", "note"}
_MEMBER_QNAME = re.compile(r"[A-Za-z][A-Za-z0-9-]*:[A-Za-z_][A-Za-z0-9_.-]*")


def _industry_common(cik, key, entry, e, kind, param, keys):
    """Checks shared by the industry kinds. Returns (valid_from, valid_to)."""
    if not isinstance(param, dict) or set(param) != keys:
        raise LoadError(f"{cik} {key}: {kind} parameter must be an object with exactly {', '.join(sorted(keys))} in {entry!r}")
    if e["target"] != kind or e["action"] != kind:
        raise LoadError(f"{cik} {key}: a {kind} rule has target and action {kind} in {entry!r}")
    if any(e.get(k) for k in _RULE_SELECTORS):
        raise LoadError(f"{cik} {key}: a {kind} rule has no selector in {entry!r}")
    if not isinstance(param["note"], str):
        raise LoadError(f"{cik} {key}: {kind} note must be a text in {entry!r}")
    if not e.get("valid_from"):
        raise LoadError(f"{cik} {key}: a {kind} rule needs valid_from (the quarters it was written from) in {entry!r}")
    if e.get("valid_to") and e["valid_to"] < e["valid_from"]:
        raise LoadError(f"{cik} {key}: valid_to is before valid_from in {entry!r}")
    return e["valid_from"], e.get("valid_to", "")


def _printed(cik, key, entry, kind, name, value):
    if not isinstance(value, str) or not value.strip() or value != value.strip():
        raise LoadError(f"{cik} {key}: {kind} {name} must be a non-empty text without outer spaces in {entry!r}")
    return value


def _industry_key(cik, key, entry, kind, name, value):
    if not isinstance(value, str) or not _PAGE_KEY.fullmatch(value):
        raise LoadError(f"{cik} {key}: {kind} {name} must be a page key (lower case, no white space) in {entry!r}")
    return value


def _industry_heading(cik, key, entry, e):
    """Check one industry_heading entry (e: its stripped fields). Returns (valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    dates = _industry_common(cik, key, entry, e, "industry_heading", param, _INDUSTRY_HEADING_KEYS)
    level = param["level"]
    if not isinstance(level, int) or isinstance(level, bool) or level < 0:
        raise LoadError(f"{cik} {key}: industry_heading level must be an integer of 0 or more in {entry!r}")
    listed = param["not_industry"]
    if not isinstance(listed, list):
        raise LoadError(f"{cik} {key}: industry_heading not_industry must be a list in {entry!r}")
    keys = []
    for item in listed:
        if not isinstance(item, dict) or set(item) != _NOT_INDUSTRY_ENTRY_KEYS:
            raise LoadError(f"{cik} {key}: an industry_heading not_industry entry is {{key, kind, text_printed}}: {item!r}")
        keys.append(_industry_key(cik, key, entry, "industry_heading", "not_industry key", item["key"]))
        if item["kind"] not in _NOT_INDUSTRY_KINDS:
            raise LoadError(f"{cik} {key}: industry_heading not_industry kind must be one of "
                            f"{', '.join(_NOT_INDUSTRY_KINDS)}: {item!r}")
        _printed(cik, key, entry, "industry_heading", "not_industry text_printed", item["text_printed"])
    if keys != sorted(keys) or len(set(keys)) != len(keys):
        raise LoadError(f"{cik} {key}: industry_heading not_industry must be sorted by key, keys distinct, in {entry!r}")
    return dates


def _industry_member(cik, key, entry, e):
    """Check one industry_member entry (e: its stripped fields). Returns (member, valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    dates = _industry_common(cik, key, entry, e, "industry_member", param, _INDUSTRY_MEMBER_KEYS)
    if not isinstance(param["member"], str) or not _MEMBER_QNAME.fullmatch(param["member"]):
        raise LoadError(f"{cik} {key}: industry_member member must be prefix:LocalName as filed in {entry!r}")
    _industry_key(cik, key, entry, "industry_member", "industry_key", param["industry_key"])
    _printed(cik, key, entry, "industry_member", "industry_printed", param["industry_printed"])
    return (param["member"],) + dates


# Rule kind industry_gics (loader version 17, text slice I task I5). valid_from required, valid_to may be open, no selector.
#   industry_gics  one fund's printed industry text (industry_filled of int_industry_read) mapped to GICS: sector and industry
#                  group always, sub-industry only where the text itself names one. The parameter is an object with exactly:
#                    industry_key         the text's page key (macro page_heading_key)
#                    industry_printed     one verbatim spelling of the text
#                    gics_sector          a GICS sector name
#                    gics_industry_group  a GICS industry group name
#                    gics_sub_industry    a GICS sub-industry name, or "" where the text names none
#                    draft_source         how the row was drafted: one of _GICS_DRAFT_SOURCES (label_cache_<source>: production's
#                                         gics_label_cache.csv held the exact text, with that cache row's own source;
#                                         _casefold appended: it held the text only case-folded)
#                    note                 why, short ("" allowed)
#                  Whether the names exist in the GICS list and sit under each other is a dbt test against the seed
#                  gics_hierarchy (industry_gics_rule_names_valid). Two industry_gics rules of one fund and industry_key may
#                  not be in force at the same time (both would map the text).
_INDUSTRY_GICS_KEYS = {"industry_key", "industry_printed", "gics_sector", "gics_industry_group", "gics_sub_industry",
                       "draft_source", "note"}
_GICS_DRAFT_SOURCES = ("label_cache_alias", "label_cache_exact", "label_cache_fuzzy", "label_cache_llm",
                       "label_cache_alias_casefold", "label_cache_exact_casefold", "label_cache_fuzzy_casefold",
                       "label_cache_llm_casefold",
                       # the text is itself a GICS name of the seed; sector and group are that name's own (owner 2026-12-09)
                       "gics_name",
                       # proposed by an agent from its own knowledge of GICS and accepted by the owner in a live session (the
                       # note says when); not from the cache and not checked by anything but the GICS-list test
                       "owner_accepted")


def _industry_gics(cik, key, entry, e):
    """Check one industry_gics entry (e: its stripped fields). Returns (industry_key, valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    dates = _industry_common(cik, key, entry, e, "industry_gics", param, _INDUSTRY_GICS_KEYS)
    _industry_key(cik, key, entry, "industry_gics", "industry_key", param["industry_key"])
    _printed(cik, key, entry, "industry_gics", "industry_printed", param["industry_printed"])
    for name in ("gics_sector", "gics_industry_group"):
        _printed(cik, key, entry, "industry_gics", name, param[name])
    if param["gics_sub_industry"] != "":
        _printed(cik, key, entry, "industry_gics", "gics_sub_industry", param["gics_sub_industry"])
    if param["draft_source"] not in _GICS_DRAFT_SOURCES:
        raise LoadError(f"{cik} {key}: industry_gics draft_source must be one of {', '.join(_GICS_DRAFT_SOURCES)} in {entry!r}")
    return (param["industry_key"],) + dates


# Rule kind footnote_status (loader version 18, text slice F task F2e). valid_from required, valid_to may be open, no selector.
#   footnote_status  what one wording family of a fund's footnotes says. The parameter is an object with exactly:
#                      family_key    md5 of the wording family (dbt macro footnote_family, frozen), 32 hex characters
#                      example_text  the start of one footnote of the family as printed (so a person can read the rule;
#                                    the key, not this text, is what matches)
#                      statuses      a list (may be empty: the family gives no status), sorted, distinct, of status codes
#                                    (seed footnote_status; dbt test footnote_rule_statuses_valid checks them)
#                      about         whom the footnote is about: issuer (it holds for every investment in the company),
#                                    position (one investment), general (neither), undecided (not settled)
#                      draft_source  how the row was drafted: one of _FOOTNOTE_DRAFT_SOURCES
#                      note          why, short ("" allowed)
#                    Two footnote_status rules of one fund and family may not be in force at the same time.
_FOOTNOTE_STATUS_KEYS = {"family_key", "example_text", "statuses", "about", "draft_source", "note"}
_FOOTNOTE_ABOUT = ("issuer", "position", "general", "undecided")
_FOOTNOTE_DRAFT_SOURCES = (
    # Sonnet answered each status question twice (options forward and reversed) with the same answer; read by nobody yet
    "sonnet_two_runs_agree",
    # ruled by the owner on the sheet or in a live session (the note says when)
    "owner_ruled")
_FAMILY_KEY = re.compile(r"[0-9a-f]{32}")
_STATUS_CODE = re.compile(r"[a-z][a-z0-9_]*")


def _footnote_status(cik, key, entry, e):
    """Check one footnote_status entry (e: its stripped fields). Returns (family_key, valid_from, valid_to)."""
    try:
        param = json.loads(e.get("parameter") or "")
    except ValueError:
        param = None
    dates = _industry_common(cik, key, entry, e, "footnote_status", param, _FOOTNOTE_STATUS_KEYS)
    if not isinstance(param["family_key"], str) or not _FAMILY_KEY.fullmatch(param["family_key"]):
        raise LoadError(f"{cik} {key}: footnote_status family_key must be 32 hex characters in {entry!r}")
    _printed(cik, key, entry, "footnote_status", "example_text", param["example_text"])
    statuses = param["statuses"]
    if not isinstance(statuses, list) or any(not isinstance(s, str) or not _STATUS_CODE.fullmatch(s) for s in statuses)             or statuses != sorted(set(statuses)):
        raise LoadError(f"{cik} {key}: footnote_status statuses must be a sorted list of distinct status codes in {entry!r}")
    if param["about"] not in _FOOTNOTE_ABOUT:
        raise LoadError(f"{cik} {key}: footnote_status about must be one of {', '.join(_FOOTNOTE_ABOUT)} in {entry!r}")
    if param["draft_source"] not in _FOOTNOTE_DRAFT_SOURCES:
        raise LoadError(f"{cik} {key}: footnote_status draft_source must be one of {', '.join(_FOOTNOTE_DRAFT_SOURCES)} "
                        f"in {entry!r}")
    return (param["family_key"],) + dates


def _overlap(vf, vt, vf2, vt2):
    """Two date ranges share a day (an open start or end is unbounded)."""
    return (vf or "0000-01-01") <= (vt2 or "9999-12-31") and (vf2 or "0000-01-01") <= (vt or "9999-12-31")


def _reading_rules(cik, entries):
    """(rule rows, example rows) for a wrapper's `reading_rules` list (rules: origin wrapper:reading_rules). Raises
    LoadError on anything unknown. Which actions exist is not checked here: dbt tests every action against
    seeds/reading_action.csv. Example rows are the labels a rule's label_pattern must and must not match, as the
    wrapper lists them; dbt tests them against the pattern (tests/fund_rule_label_examples.sql)."""
    key = "reading_rules"
    if not isinstance(entries, list) or not entries:
        raise LoadError(f"{cik} {key}: expected a non-empty list, got {entries!r}")
    rules, examples, splits, sources, classes, blocks = [], [], [], [], [], []
    headings, members, gics, footnotes = [], [], [], []
    for entry in entries:
        if not isinstance(entry, dict):
            raise _bad(cik, key, entry)
        unknown = sorted(set(entry) - _RULE_KEYS - set(_EXAMPLE_KEYS))
        if unknown:
            raise LoadError(f"{cik} {key}: unknown field(s) {', '.join(unknown)} in {entry!r}")
        listed = {field: _examples(cik, key, entry, field) for field in _EXAMPLE_KEYS}
        entry = {k: v for k, v in entry.items() if k not in _EXAMPLE_KEYS}
        # loader version 8 (text slice R phase 3): a parameter may be an object (the rate-text rules carry several
        # values and a source grade); it is stored as canonical JSON (keys sorted, no spaces), so the rule id is stable.
        if isinstance(entry.get("parameter"), dict):
            entry["parameter"] = json.dumps(entry["parameter"], sort_keys=True, separators=(",", ":"),
                                            ensure_ascii=False)
        if any(not isinstance(v, str) for v in entry.values()):
            raise _bad(cik, key, entry)
        e = {k: v.strip() for k, v in entry.items()}
        for required in ("target", "action", "evidence"):
            if not e.get(required):
                raise LoadError(f"{cik} {key}: {required} is required in {entry!r}")
        namespace, local = e.get("concept_namespace", ""), e.get("concept_local", "")
        if bool(namespace) != bool(local):
            # filed_layer.md ruling 12: a concept is matched on namespace and local name together, never one alone
            raise LoadError(f"{cik} {key}: concept_namespace and concept_local go together in {entry!r}")
        if namespace and not _NAMESPACE_SELECTOR.fullmatch(namespace):
            raise LoadError(f"{cik} {key}: concept_namespace must be a literal scheme and host then a path: {namespace!r}")
        if local and not _CONCEPT_LOCAL.fullmatch(local):
            raise LoadError(f"{cik} {key}: concept_local is one local name, no prefix: {local!r}")
        if e.get("accession") and not _ACCESSION.fullmatch(e["accession"]):
            raise _bad(cik, key, entry)
        if "label_pattern" in e:
            _label_pattern(cik, key, e["label_pattern"])
        for d in ("valid_from", "valid_to"):
            if e.get(d) and not re.fullmatch(_DATE, e[d]):
                raise LoadError(f"{cik} {key}: {d} must read YYYY-MM-DD in {entry!r}")
        if e["action"] == "label_split" or e["target"] == "label_split":
            splits.append(_label_split(cik, key, entry, e, listed))
        if e["action"] == "label_source" or e["target"] == "label_source":
            sources.append(_label_source(cik, key, entry, e))
        if e["action"] == "class_text" or e["target"] == "class_text":
            classes.append(_class_text(cik, key, entry, e))
        if e["action"] == "block_layout" or e["target"] == "block_layout":
            blocks.append(_block_layout(cik, key, entry, e))
        if e["action"] == "industry_heading" or e["target"] == "industry_heading":
            headings.append(_industry_heading(cik, key, entry, e))
        if e["action"] == "industry_member" or e["target"] == "industry_member":
            members.append(_industry_member(cik, key, entry, e))
        if e["action"] == "industry_gics" or e["target"] == "industry_gics":
            gics.append(_industry_gics(cik, key, entry, e))
        if e["action"] == "footnote_status" or e["target"] == "footnote_status":
            footnotes.append(_footnote_status(cik, key, entry, e))
        cols ={col: e[k] for k, col in _RULE_SELECTORS.items() if e.get(k)}
        row = _rule(cik, key, "fund_rule", e["target"], e["action"], parameter=e.get("parameter", ""),
                    priority=SELECTED if cols else FILER, evidence=e["evidence"],
                    valid_from=e.get("valid_from", ""), valid_to=e.get("valid_to", ""), **cols)
        rules.append(row)
        for field, expected in _EXAMPLE_KEYS.items():
            for label in listed[field]:
                examples.append({"rule_id": row["rule_id"], "cik": cik, "label": label, "expected_match": expected})
    # two label_split rules of one fund and one format may not be in force at the same time (an open end is unbounded)
    for i, (fmt, vf, vt) in enumerate(splits):
        for fmt2, vf2, vt2 in splits[i + 1:]:
            if fmt == fmt2 and vf <= (vt2 or "9999-12-31") and vf2 <= (vt or "9999-12-31"):
                raise LoadError(f"{cik} {key}: two label_split rules of format {fmt!r} overlap in time "
                                f"({vf}..{vt or 'open'} and {vf2}..{vt2 or 'open'})")
    # two label_source rules of one fund and one table signature may not be in force at the same time
    for i, (sig, vf, vt) in enumerate(sources):
        for sig2, vf2, vt2 in sources[i + 1:]:
            if sig == sig2 and vf <= (vt2 or "9999-12-31") and vf2 <= (vt or "9999-12-31"):
                raise LoadError(f"{cik} {key}: two label_source rules of table signature {sig!r} overlap in time "
                                f"({vf}..{vt or 'open'} and {vf2}..{vt2 or 'open'})")
    # two class_text rules of one fund, source and text may not be in force at the same time under overlapping conditions
    # (an open start or end is unbounded; an empty condition overlaps every condition)
    for i, (src, text, under, vf, vt) in enumerate(classes):
        for src2, text2, under2, vf2, vt2 in classes[i + 1:]:
            if (src, text) == (src2, text2) and (vf or "0000-01-01") <= (vt2 or "9999-12-31") \
                    and (vf2 or "0000-01-01") <= (vt or "9999-12-31") and (not under or not under2 or set(under) & set(under2)):
                raise LoadError(f"{cik} {key}: two class_text rules of {src} {text!r} overlap in time and condition "
                                f"({vf or 'open'}..{vt or 'open'} {under} and {vf2 or 'open'}..{vt2 or 'open'} {under2})")
    # two block_layout rules of one fund in force at the same time may not decide the same thing (an open end is unbounded)
    for i, (layout, claims, vf, vt) in enumerate(blocks):
        for layout2, claims2, vf2, vt2 in blocks[i + 1:]:
            shared = set(claims) & set(claims2)
            if shared and (vf or "0000-01-01") <= (vt2 or "9999-12-31") and (vf2 or "0000-01-01") <= (vt or "9999-12-31"):
                raise LoadError(f"{cik} {key}: two block_layout rules ({layout}, {layout2}) decide {sorted(shared)[0]} "
                                f"in overlapping dates ({vf or 'open'}..{vt or 'open'} and {vf2 or 'open'}..{vt2 or 'open'})")
    # two industry_heading rules of one fund in force at the same time would both decide the industry level
    for i, (vf, vt) in enumerate(headings):
        for vf2, vt2 in headings[i + 1:]:
            if _overlap(vf, vt, vf2, vt2):
                raise LoadError(f"{cik} {key}: two industry_heading rules overlap in time "
                                f"({vf}..{vt or 'open'} and {vf2}..{vt2 or 'open'})")
    # two industry_member rules of one fund and member in force at the same time would both say what the member names
    for i, (member, vf, vt) in enumerate(members):
        for member2, vf2, vt2 in members[i + 1:]:
            if member == member2 and _overlap(vf, vt, vf2, vt2):
                raise LoadError(f"{cik} {key}: two industry_member rules of {member} overlap in time "
                                f"({vf}..{vt or 'open'} and {vf2}..{vt2 or 'open'})")
    # two industry_gics rules of one fund and text in force at the same time would both map the text
    for i, (text_key, vf, vt) in enumerate(gics):
        for text_key2, vf2, vt2 in gics[i + 1:]:
            if text_key == text_key2 and _overlap(vf, vt, vf2, vt2):
                raise LoadError(f"{cik} {key}: two industry_gics rules of {text_key} overlap in time "
                                f"({vf}..{vt or 'open'} and {vf2}..{vt2 or 'open'})")
    # two footnote_status rules of one fund and family in force at the same time would both say what the family means
    for i, (family, vf, vt) in enumerate(footnotes):
        for family2, vf2, vt2 in footnotes[i + 1:]:
            if family == family2 and _overlap(vf, vt, vf2, vt2):
                raise LoadError(f"{cik} {key}: two footnote_status rules of family {family} overlap in time "
                                f"({vf}..{vt or 'open'} and {vf2}..{vt2 or 'open'})")
    return rules, examples


def label_examples(cik, wrapper):
    """Example rows (rule_id, cik, label, expected_match) of a wrapper's `reading_rules`. Raises LoadError as flatten."""
    if "reading_rules" not in wrapper:
        return []
    return _reading_rules(cik, wrapper["reading_rules"])[1]


def flatten(cik, wrapper):
    """(rules, corrections, not_loaded) for one wrapper. Raises LoadError on anything unknown."""
    rules, corrections, not_loaded = [], [], []
    if "reading_rules" in wrapper:
        rules += _reading_rules(cik, wrapper["reading_rules"])[0]
    encodings = wrapper.get("source_encodings") or {}
    if not isinstance(encodings, dict):
        raise LoadError(f"{cik}: source_encodings is not an object")

    for key, entries in encodings.items():
        if not isinstance(entries, list):
            raise LoadError(f"{cik} {key}: expected a list, got {type(entries).__name__}")

        if key in _SIMPLE:
            rule_class, target, action, selector, entry_is_parameter = _SIMPLE[key]
            for entry in entries:
                text = _text(cik, key, entry)
                cols = {selector: text} if selector else {}
                rules.append(_rule(cik, key, rule_class, target, action.format(text),
                                   parameter=text if entry_is_parameter else "",
                                   priority=SELECTED if selector else FILER, **cols))

        elif key == "pik_only_tag_reading":
            for entry in entries:
                rules.append(_rule(cik, key, "convention", "pik_rate", f"pik_only_is_{_text(cik, key, entry)}",
                                   priority=SELECTED, sel_feature="pik_tag_only"))

        elif key == "reference_rate_codes":
            for entry in entries:
                m = _DATED.match(_text(cik, key, entry))
                body = m.group("body").strip()
                if "=" not in body or " " in body.split("=", 1)[0]:
                    raise _bad(cik, key, entry)
                rules.append(_rule(cik, key, "vocabulary", "reference_rate", "map_code", parameter=body,
                                   valid_from=m.group("from") or "", valid_to=m.group("to") or ""))

        elif key == "legal_entity_members":
            for entry in entries:
                m = re.fullmatch(r"([^=\s]+)=(\S+) -> (.+)", _text(cik, key, entry))
                if not m:
                    raise _bad(cik, key, entry)
                rules.append(_rule(cik, key, "scope", "scope", "set_scope", parameter=m.group(3).strip(),
                                   priority=SELECTED, sel_axis=m.group(1), sel_member=m.group(2)))

        elif key == "par_tagged_as_units":
            for entry in entries:
                text = _text(cik, key, entry)
                if _ACCESSION.fullmatch(text):
                    rules.append(_rule(cik, key, "filing_scoped", "principal_amount", "par_tagged_as_units",
                                       parameter="whole_filing", priority=SELECTED, sel_accession=text))
                elif re.fullmatch(r"[a-z_]+", text):
                    rules.append(_rule(cik, key, "value_test", "principal_amount", "par_tagged_as_units",
                                       parameter=text, priority=SELECTED, sel_feature=text))
                else:
                    raise _bad(cik, key, entry)

        elif key in _FILING_LISTS:
            target, action = _FILING_LISTS[key]
            for entry in entries:
                rules.append(_rule(cik, key, "filing_scoped", target, action, priority=SELECTED,
                                   sel_accession=_accession(cik, key, entry)))

        elif key in _PROCEDURES:
            for entry in entries:
                not_loaded.append({"cik": cik, "wrapper_key": key, "entry": _text(cik, key, entry),
                                   "reason": "needs_procedure"})

        elif key == "pik_margin_reading":
            for entry in entries:
                text = _text(cik, key, entry)
                m = re.fullmatch(rf"not ({_ACCESSION.pattern}) (\S+)", text)
                if m:
                    corrections.append(_correction(cik, key, m.group(1), m.group(2), key, "", "exception"))
                elif re.fullmatch(r"[a-z_]+", text):
                    not_loaded.append({"cik": cik, "wrapper_key": key, "entry": text, "reason": "needs_procedure"})
                else:
                    raise _bad(cik, key, entry)

        elif key == "untagged_values":
            for entry in entries:
                m = re.fullmatch(rf"({_ACCESSION.pattern}) (\S+) ([a-z_]+) (\S+)(?: ([A-Z]{{3}}))?", _text(cik, key, entry))
                if not m:
                    raise _bad(cik, key, entry)
                corrections.append(_correction(cik, key, m.group(1), m.group(2), m.group(3), m.group(4), "value",
                                               value_unit=m.group(5) or ""))

        elif key == "relabelled_contexts":
            for entry in entries:
                parts = _text(cik, key, entry).split(" :: ")
                head = re.fullmatch(rf"({_ACCESSION.pattern}) (\S+)", parts[0])
                if len(parts) != 3 or not head or not parts[1].strip() or not parts[2].strip():
                    raise _bad(cik, key, entry)
                corrections.append(_correction(cik, key, head.group(1), head.group(2), "identifier",
                                               parts[2].strip(), "relabel", expected_value=parts[1].strip()))

        elif key == "rate_verification_anchors":
            for entry in entries:
                if not isinstance(entry, dict) or not {"accession", "context", "field"} <= set(entry):
                    raise _bad(cik, key, entry)
                source = "; ".join(f"{k}={entry[k]}" for k in ("source_context", "source_concept", "source_units")
                                   if entry.get(k))
                corrections.append(_correction(cik, key, str(entry["accession"]), str(entry["context"]),
                                               str(entry["field"]), "", "evidence", reason=source,
                                               evidence=str(entry.get("evidence", ""))))

        else:
            raise LoadError(f"{cik}: unknown wrapper key source_encodings.{key}")

    fmt = wrapper.get("identifier_format")
    if fmt is not None:
        if not isinstance(fmt, dict):
            raise LoadError(f"{cik}: identifier_format is not an object")
        rules.append(_rule(cik, "identifier_format", "source", "identifier", "identifier_format",
                           parameter=json.dumps(fmt, sort_keys=True, separators=(",", ":"), ensure_ascii=False)))
    return rules, corrections, not_loaded
