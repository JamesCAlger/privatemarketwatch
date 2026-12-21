"""The fix package (slice 7 Part 2, spec 6.1 and 6.4): the one JSON file a confined investigating agent writes for a finding, its
validator, and the converter that turns an accepted package into warehouse corrections and wrapper `reading_rules` entries inside
an attempt folder. Plain code; no model is called.

    template(finding_id) -> dict                       the empty version 1 form (the case folder's form.json)
    load(path) -> dict                                 the package, read as UTF-8 JSON; control characters refused
    validate(pkg, finding) -> list[str]                every reason the form is refused; empty = valid
    to_changes(pkg, *, cik, report_dates, batch_id, finding_id, today) -> dict
                                                       {"corrections": [store rows], "rule_entries": [...], "code_change": ...}
    apply(changes, inputs_dir, cik) -> list[str]       writes into inputs_dir/corrections and inputs_dir/wrappers; returns the
                                                       relative paths it changed

The form (version 1). Unknown keys anywhere are refused, and so are missing ones:
    {"form_version": 1, "finding_id": ..., "outcome": "fix" | "close" | "check_misfires" | "cannot_tell",
     "fix": null | {"lines": [line, ...], "rule_entries": [entry, ...], "code_change": null | text},
     "close": null | {"class": <seed ledger_disposition_class>, "quote": quote, "rows_read": [{accession, context_id, fits, note}]},
     "notes": text}
    line   {accession, context_id, field, old, new, quote, via}
    quote  {accession, where: row | footnote | text_block, index, text (1 to 2,000 characters)}
A line's old is the value value_before.csv of the case folder shows for (accession, context_id, field), '(empty)' where nothing is
read; an empty old is refused (a position with no value_before line cannot be fixed by a correction line). A line whose via names a
rule entry declares that entry's effect: it is not written as a correction.

apply never writes into the repository's own warehouse/corrections or warehouse/wrappers, never into a file of another fund, and
never applies a code_change (a proposed change of code or of a generator input goes to the owner). Nothing is written unless both
files pass the loader's own checks.
"""
from __future__ import annotations

import copy
import csv
import json
import os
import re
import sys
import unicodedata
from pathlib import Path

from . import WAREHOUSE

if str(WAREHOUSE) not in sys.path:
    sys.path.insert(0, str(WAREHOUSE))

from readings_loader import corrections_store  # noqa: E402
from readings_loader.wrappers import flatten  # noqa: E402

FORM_VERSION = 1
OUTCOMES = ("fix", "close", "check_misfires", "cannot_tell")
QUOTE_PLACES = ("row", "footnote", "text_block")
QUOTE_MAX = 2000
TOP_KEYS = ("form_version", "finding_id", "outcome", "fix", "close", "notes")
FIX_KEYS = ("lines", "rule_entries", "code_change")
CLOSE_KEYS = ("class", "quote", "rows_read")
LINE_KEYS = ("accession", "context_id", "field", "old", "new", "quote", "via")
QUOTE_KEYS = ("accession", "where", "index", "text")
ROW_READ_KEYS = ("accession", "context_id", "fits", "note")
RULE_REQUIRED = ("action", "target", "evidence", "valid_from")
RULE_OPTIONAL = ("valid_to", "accession", "label", "label_pattern", "concept_namespace", "concept_local", "feature", "parameter")

# The rule kinds a generator script writes from its own reviewed source (scripts/text/*_to_wrappers.py and
# scripts/totals/*_to_wrappers.py, and the rate-text kinds): an agent proposes a change of that source as a code_change, never an
# entry of the kind itself, which the next generator run would overwrite.
GENERATOR_ACTIONS = frozenset({
    "class_text", "rate_column", "rate_role", "rate_code", "rate_text_not_a_code", "rate_printed_wins", "label_split",
    "label_source", "block_layout", "footnote_status", "industry_heading", "industry_member", "industry_gics"})

SEEDS = WAREHOUSE / "seeds"
_DATE = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}")
_CIK = re.compile(r"[0-9]{10}")
# Control characters (Unicode category Cc: U+0000 to U+001F, U+007F, U+0080 to U+009F) are refused in every key and text of a
# package; notes alone may hold a line break or a tab.
_NOTES_ALLOWED = {"\n", "\t"}
# Size limits of the form's texts (fix round 1). They bound the shape of the form, like QUOTE_MAX; they are not loop thresholds, so
# they live here and not in settings.json (the gate-locked thresholds of the loop).
OLD_NEW_MAX = 2000
INDEX_MAX = 40
LONG_TEXT_MAX = 20000   # notes, code_change

# The steps whose fields the case folder's value-before model states a value before for (that model's field CTE; a pytest
# reads the model text and fails if the two differ). A line can set only a field the case folder can state a value before for.
VALUE_BEFORE_STEPS = ("filed", "converted", "reading_input", "companion")
_NO_VALUE_BEFORE = ("no value before is given for this step; the build checks the expected value in the step's own model")

# layer field of seed correction_field -> the field of macros/observation.sql that shows it. Every other layer field is shown under
# its own name (fair_value, cost, ...). 'currency' depends on the value it travels with (companion_of).
_LAYER_TO_OBSERVATION = {
    "shares": "shares",
    "spread": "spread",
    "rate_kind": "interest_rate_kind",
    "fx_rate": "principal_fx_rate",
}
# Seed rows that admit the store 'warehouse', are not deferred and name a layer field, but that a line may not set (ruling, Task 7
# fix round 1): their step is not one of VALUE_BEFORE_STEPS. A fix for one of them goes in code_change. A new seed row of that kind
# that is not listed here stops the import.
EXCLUDED_FIELDS = {name: _NO_VALUE_BEFORE for name in (
    "asset_category", "asset_class", "exposure_type", "index_classification", "issuer_category", "instrument_type",
    "lien_position", "extracted_industry", "issuer_name", "instrument_description")}


def _warehouse_fields() -> dict[str, str]:
    with open(SEEDS / "correction_field.csv", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    out = {}
    for r in rows:
        if "warehouse" not in r["store_pattern"].split("|") or r["step"] == "deferred" or not r["layer_field"]:
            continue
        name = r["correction_field"]
        if r["step"] not in VALUE_BEFORE_STEPS:
            if name not in EXCLUDED_FIELDS:
                raise ValueError(f"seed correction_field: {name} (step {r['step']}) is neither correctable by a line nor excluded")
            continue
        if name in EXCLUDED_FIELDS:
            raise ValueError(f"seed correction_field: {name} is excluded but its step {r['step']} states a value before")
        layer = r["layer_field"]
        if layer == "currency":
            field = f"{r['companion_of']}_currency"
        else:
            field = _LAYER_TO_OBSERVATION.get(layer, layer)
        if name in out and out[name] != field:
            raise ValueError(f"seed correction_field maps {name} to two observation fields: {out[name]}, {field}")
        out[name] = field
    return out


WAREHOUSE_FIELDS: dict[str, str] = _warehouse_fields()


def _disposition_classes() -> frozenset[str]:
    with open(SEEDS / "ledger_disposition_class.csv", encoding="utf-8", newline="") as fh:
        return frozenset(r["class"] for r in csv.DictReader(fh))


DISPOSITION_CLASSES = _disposition_classes()


# --- form -------------------------------------------------------------------------------------------------------------------

def template(finding_id: str) -> dict:
    """The empty version 1 form for finding_id."""
    return {"form_version": FORM_VERSION, "finding_id": finding_id, "outcome": None, "fix": None, "close": None, "notes": ""}


def _controls(value, where: str = "$") -> list[str]:
    """One error per key or text of value that holds a control character (notes, at $.notes, may hold a line break or a tab)."""
    errors = []
    if isinstance(value, dict):
        for k, v in value.items():
            errors += _controls(k, where)
            errors += _controls(v, f"{where}.{k}")
    elif isinstance(value, list):
        for i, v in enumerate(value):
            errors += _controls(v, f"{where}[{i}]")
    elif isinstance(value, str):
        allowed = _NOTES_ALLOWED if where == "$.notes" else set()
        bad = next((ch for ch in value if ch not in allowed and unicodedata.category(ch) == "Cc"), None)
        if bad is not None:
            errors.append(f"{where}: a control character U+{ord(bad):04X}")
    return errors


def _no_duplicate_keys(pairs):
    out = {}
    for k, v in pairs:
        if k in out:
            raise ValueError(f"package: the key {k!r} is given twice")
        out[k] = v
    return out


def _no_constant(name):
    raise ValueError(f"package: {name} is not a JSON number")


def load(path) -> dict:
    """The package at path: UTF-8 JSON (a leading byte order mark is accepted), one object, no key given twice, no NaN or
    Infinity, and no control character in any key or text (notes may hold a line break or a tab). Raises ValueError."""
    raw = Path(path).read_bytes()
    try:
        text = raw.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise ValueError(f"package: not UTF-8: {exc}") from None
    try:
        pkg = json.loads(text, object_pairs_hook=_no_duplicate_keys, parse_constant=_no_constant)
    except json.JSONDecodeError as exc:
        raise ValueError(f"package: not JSON: {exc}") from None
    if not isinstance(pkg, dict):
        raise ValueError("package: not a JSON object")
    errors = _controls(pkg)
    if errors:
        raise ValueError(f"package: {errors[0]}")
    return pkg


def _keys(obj, keys, where, errors, optional=()) -> bool:
    """Appends unknown and missing keys of obj; False when obj is not an object."""
    if not isinstance(obj, dict):
        errors.append(f"{where}: not an object")
        return False
    unknown = sorted(set(obj) - set(keys) - set(optional))
    missing = [k for k in keys if k not in obj]
    if unknown:
        errors.append(f"{where}: unknown key {', '.join(map(str, unknown))}")
    if missing:
        errors.append(f"{where}: missing key {', '.join(missing)}")
    return True


def _text(value) -> bool:
    return isinstance(value, str) and bool(value.strip())


def _quote(q, where, errors) -> None:
    if not _keys(q, QUOTE_KEYS, where, errors):
        return
    if not _text(q.get("accession")):
        errors.append(f"{where}.accession: must be text")
    if q.get("where") not in QUOTE_PLACES:
        errors.append(f"{where}.where: {q.get('where')!r} is not one of {', '.join(QUOTE_PLACES)}")
    if not _text(q.get("index")) or len(q["index"]) > INDEX_MAX:
        errors.append(f"{where}.index: must be text of at most {INDEX_MAX} characters")
    t = q.get("text")
    if not isinstance(t, str) or not 1 <= len(t) <= QUOTE_MAX:
        errors.append(f"{where}.text: must be text of 1 to {QUOTE_MAX} characters")


def _rule_entry(entry, where, errors) -> None:
    if not _keys(entry, RULE_REQUIRED, where, errors, optional=RULE_OPTIONAL):
        return
    for k in RULE_REQUIRED:
        if k in entry and not _text(entry[k]):
            errors.append(f"{where}.{k}: must be text")
    for k in RULE_OPTIONAL:
        if k in entry and k != "parameter" and not isinstance(entry[k], str):
            errors.append(f"{where}.{k}: must be text")
    if "parameter" in entry and not isinstance(entry["parameter"], (str, dict)):
        errors.append(f"{where}.parameter: must be text or an object")
    for k in ("action", "target"):
        if isinstance(entry.get(k), str) and entry[k] in GENERATOR_ACTIONS:
            errors.append(f"{where}.{k}: {entry[k]} is written by a generator from its reviewed source; propose a code_change")
    for k in ("valid_from", "valid_to"):
        if isinstance(entry.get(k), str) and entry[k] and not _DATE.fullmatch(entry[k]):
            errors.append(f"{where}.{k}: must read YYYY-MM-DD")
    vf, vt = entry.get("valid_from"), entry.get("valid_to")
    if isinstance(vf, str) and isinstance(vt, str) and _DATE.fullmatch(vf) and _DATE.fullmatch(vt) and vt < vf:
        errors.append(f"{where}.valid_to: is before valid_from")


def _line(line, where, n_rules, errors) -> None:
    if not _keys(line, LINE_KEYS, where, errors):
        return
    for k in ("accession", "context_id"):
        if not _text(line.get(k)):
            errors.append(f"{where}.{k}: must be text")
    for k in ("accession", "context_id", "field"):
        if isinstance(line.get(k), str) and line[k] != line[k].strip():
            errors.append(f"{where}.{k}: has leading or trailing whitespace")
    field = line.get("field")
    if not isinstance(field, str):
        errors.append(f"{where}.field: must be text")
    elif field in EXCLUDED_FIELDS:
        errors.append(f"{where}.field: {field} cannot be set by a line ({EXCLUDED_FIELDS[field]}); a fix for it goes in "
                      "code_change")
    elif field not in WAREHOUSE_FIELDS:
        errors.append(f"{where}.field: {field!r} is not a warehouse correction field")
    if not _text(line.get("old")) or len(line["old"]) > OLD_NEW_MAX:
        errors.append(f"{where}.old: must be the value value_before.csv shows ('(empty)' where nothing is read), at most "
                      f"{OLD_NEW_MAX} characters; a position with no value_before line cannot be fixed by a correction line")
    if not isinstance(line.get("new"), str) or len(line["new"]) > OLD_NEW_MAX:
        errors.append(f"{where}.new: must be text of at most {OLD_NEW_MAX} characters (empty text withdraws the value)")
    if "quote" in line:
        _quote(line["quote"], f"{where}.quote", errors)
    via = line.get("via")
    if via is not None and (type(via) is not int or not 0 <= via < n_rules):
        errors.append(f"{where}.via: must be null or the index of a rule entry (0 to {n_rules - 1})")


def _fix(fix, errors) -> None:
    if not _keys(fix, FIX_KEYS, "fix", errors):
        return
    lines, rules = fix.get("lines"), fix.get("rule_entries")
    if not isinstance(rules, list):
        errors.append("fix.rule_entries: must be a list")
        rules = []
    for i, entry in enumerate(rules):
        _rule_entry(entry, f"fix.rule_entries[{i}]", errors)
    if not isinstance(lines, list) or not lines:
        errors.append("fix.lines: must be a list of at least one line")
        lines = []
    seen = set()
    for i, line in enumerate(lines):
        _line(line, f"fix.lines[{i}]", len(rules), errors)
        if isinstance(line, dict):
            key = (line.get("accession"), line.get("context_id"), line.get("field"))
            if all(isinstance(k, str) for k in key):
                if key in seen:
                    errors.append(f"fix.lines[{i}]: {key[0]} {key[1]} {key[2]} is set twice")
                seen.add(key)
    cc = fix.get("code_change")
    if cc is not None and (not _text(cc) or len(cc) > LONG_TEXT_MAX):
        errors.append(f"fix.code_change: must be null or text of at most {LONG_TEXT_MAX} characters")


def _close(close, errors) -> None:
    if not _keys(close, CLOSE_KEYS, "close", errors):
        return
    if not isinstance(close.get("class"), str) or close["class"] not in DISPOSITION_CLASSES:
        errors.append(f"close.class: {close.get('class')!r} is not one of {', '.join(sorted(DISPOSITION_CLASSES))}")
    if "quote" in close:
        _quote(close["quote"], "close.quote", errors)
    rows = close.get("rows_read")
    if not isinstance(rows, list) or not rows:
        errors.append("close.rows_read: must be a list of at least one row")
        rows = []
    for i, r in enumerate(rows):
        where = f"close.rows_read[{i}]"
        if not _keys(r, ROW_READ_KEYS, where, errors):
            continue
        for k in ("accession", "context_id"):
            if k in r and not _text(r[k]):
                errors.append(f"{where}.{k}: must be text")
        if "fits" in r and not isinstance(r["fits"], bool):
            errors.append(f"{where}.fits: must be true or false")
        if "note" in r and not isinstance(r["note"], str):
            errors.append(f"{where}.note: must be text")


def validate(pkg, finding: dict) -> list[str]:
    """Every reason the package is refused for finding (a dict with finding_id); empty when it is a valid form."""
    errors: list[str] = []
    if not isinstance(finding, dict) or not _text(finding.get("finding_id")):
        errors.append("finding: has no finding_id; the package cannot be checked against it")
        return errors
    if not _keys(pkg, TOP_KEYS, "package", errors):
        return errors
    errors += _controls(pkg)
    if pkg.get("form_version") != FORM_VERSION or type(pkg.get("form_version")) is not int:
        errors.append(f"form_version: must be {FORM_VERSION}")
    if pkg.get("finding_id") != finding["finding_id"]:
        errors.append(f"finding_id: {pkg.get('finding_id')!r} is not the finding's {finding['finding_id']!r}")
    if "notes" in pkg and (not isinstance(pkg["notes"], str) or len(pkg["notes"]) > LONG_TEXT_MAX):
        errors.append(f"notes: must be text of at most {LONG_TEXT_MAX} characters")
    outcome = pkg.get("outcome")
    if outcome not in OUTCOMES:
        errors.append(f"outcome: {outcome!r} is not one of {', '.join(OUTCOMES)}")
        return errors
    fix, close = pkg.get("fix"), pkg.get("close")
    if outcome == "fix":
        if fix is None:
            errors.append("fix: a fix outcome needs its fix")
        else:
            _fix(fix, errors)
    elif fix is not None:
        errors.append(f"fix: must be null when outcome is {outcome}")
    if outcome == "close":
        if close is None:
            errors.append("close: a close outcome needs its close")
        else:
            _close(close, errors)
    elif close is not None:
        errors.append(f"close: must be null when outcome is {outcome}")
    return errors


# --- converter --------------------------------------------------------------------------------------------------------------

def to_changes(pkg, *, cik, report_dates: dict[str, str], batch_id, finding_id, today) -> dict:
    """The changes of a valid fix package: corrections (store rows, every column of corrections_store.COLUMNS, one per line
    without via), rule_entries (copied) and code_change (null or text; apply refuses it). Raises ValueError for a package that
    validate refuses (the errors listed), that is not a fix of finding_id, whose line or quote names an accession that is not a key
    of report_dates, or when a report date does not read YYYY-MM-DD."""
    errors = validate(pkg, {"finding_id": finding_id})
    if errors:
        raise ValueError("package refused: " + "; ".join(errors))
    if pkg["outcome"] != "fix":
        raise ValueError(f"package: outcome {pkg['outcome']!r} is not fix; nothing to convert")
    if not _CIK.fullmatch(str(cik)):
        raise ValueError(f"cik {cik!r} is not ten digits")
    if not _DATE.fullmatch(str(today)):
        raise ValueError(f"today {today!r} must read YYYY-MM-DD")
    bad = sorted(f"{a}: {d!r}" for a, d in report_dates.items() if not isinstance(d, str) or not _DATE.fullmatch(d))
    if bad:
        raise ValueError(f"report dates must read YYYY-MM-DD: {', '.join(bad)}")
    fix = pkg["fix"]
    for line in fix["lines"]:
        if line["quote"]["accession"] not in report_dates:
            raise ValueError(f"no report date for quote accession {line['quote']['accession']}: not a filing of this fund")
    rows = []
    for line in fix["lines"]:
        if line.get("via") is not None:
            continue
        accession = line["accession"]
        if accession not in report_dates:
            raise ValueError(f"no report date for accession {accession}")
        q = line["quote"]
        row = {
            "cik": cik, "report_date": report_dates[accession], "accession": accession, "context_id": line["context_id"],
            "identifier": "", "field": line["field"], "value": line["new"], "value_unit": "", "expected_value": line["old"],
            "kind": "value", "store": "warehouse", "reason": f"clearing {batch_id} {finding_id}",
            "evidence": f"{q['accession']} {q['where']} {q['index']}: {q['text']}", "author": f"clearing:{batch_id}",
            "date_added": today, "row_id": "", "add_group_id": "", "source_file": f"{cik}.csv",
        }
        rows.append({c: row[c] for c in corrections_store.COLUMNS})
    return {"corrections": rows, "rule_entries": copy.deepcopy(fix["rule_entries"]), "code_change": fix.get("code_change")}


def _inside(path: Path, root: Path) -> bool:
    a, b = os.path.normcase(os.path.realpath(path)), os.path.normcase(os.path.realpath(root))
    try:
        return os.path.commonpath([a, b]) == b
    except ValueError:  # another drive
        return False


def apply(changes: dict, inputs_dir, cik) -> list[str]:
    """Appends changes["corrections"] to inputs_dir/corrections/<cik>.csv and changes["rule_entries"] to the reading_rules of
    inputs_dir/wrappers/<cik>.json. Returns the relative paths it changed (posix, corrections first). Refuses (ValueError) a
    code_change, a cik that is not ten digits, a row or wrapper of another fund, a generator action, a second warehouse correction
    of one (accession, context_id, field), and an inputs folder inside the repository's own warehouse/corrections or
    warehouse/wrappers. The wrapper is checked by the loader (readings_loader.wrappers.flatten) before anything is written, and
    the corrections file is read back with corrections_store.read_store; on its failure the file is restored and the error raised."""
    if changes.get("code_change"):
        raise ValueError("code_change: a proposed change of code or of a generator input is not applied; it goes to the owner")
    cik = str(cik)
    if not _CIK.fullmatch(cik):
        raise ValueError(f"cik {cik!r} is not ten digits")
    inputs = Path(inputs_dir)
    # the folders and the two files apply writes (a file may be a link into the repository inside a clean folder)
    targets = (inputs, inputs / "corrections", inputs / "wrappers", inputs / "corrections" / f"{cik}.csv",
               inputs / "wrappers" / f"{cik}.json")
    for own in (WAREHOUSE / "corrections", WAREHOUSE / "wrappers"):
        for target in targets:
            if _inside(target, own):
                raise ValueError(f"{target} reaches the repository's own {own.name} folder {own}")
    new_rows = [dict(r) for r in changes.get("corrections") or []]
    entries = copy.deepcopy(changes.get("rule_entries") or [])
    for r in new_rows:
        if r.get("cik") != cik or r.get("source_file") != f"{cik}.csv":
            raise ValueError(f"correction row of another fund ({r.get('cik')}, {r.get('source_file')}) for {cik}")
        missing = [c for c in corrections_store.COLUMNS if c not in r]
        if missing:
            raise ValueError(f"correction row lacks {', '.join(missing)}")
    for e in entries:
        if not isinstance(e, dict) or e.get("action") in GENERATOR_ACTIONS or e.get("target") in GENERATOR_ACTIONS:
            raise ValueError(f"rule entry {e!r}: a generator kind, or not an object")

    changed: list[str] = []
    wrapper_text = None
    wrapper_path = inputs / "wrappers" / f"{cik}.json"
    if entries:
        with open(wrapper_path, encoding="utf-8", newline="") as fh:
            raw = fh.read()
        wrapper = json.loads(raw)
        if wrapper.get("cik") != cik:
            raise ValueError(f"{wrapper_path.name} is the wrapper of another fund ({wrapper.get('cik')})")
        wrapper["reading_rules"] = list(wrapper.get("reading_rules", [])) + entries
        flatten(cik, wrapper)  # the loader's own checks on the whole list as it will be written
        wrapper_text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            wrapper_text = wrapper_text.replace("\n", "\r\n")

    folder = inputs / "corrections"
    path = folder / f"{cik}.csv"
    before = None
    if new_rows:
        existing, _, _ = corrections_store.read_store(folder, [cik])
        taken = {(r["accession"], r["context_id"], r["field"]) for r in existing if r["store"] == "warehouse"}
        for r in new_rows:
            key = (r["accession"], r["context_id"], r["field"])
            if key in taken:
                raise ValueError(f"{path.name}: {' '.join(key)} already has a warehouse correction")
            taken.add(key)
        before = path.read_bytes()
        try:  # a write that fails part way is restored too
            corrections_store.write_fund(path, existing + new_rows)
            corrections_store.read_store(folder, [cik])
        except BaseException:
            path.write_bytes(before)
            raise
        changed.append(f"corrections/{cik}.csv")

    if wrapper_text is not None:
        try:
            with open(wrapper_path, "w", encoding="utf-8", newline="") as fh:
                fh.write(wrapper_text)
        except BaseException:
            # no half change: the wrapper as read and the corrections written above are put back
            with open(wrapper_path, "w", encoding="utf-8", newline="") as fh:
                fh.write(raw)
            if before is not None:
                path.write_bytes(before)
            raise
        changed.append(f"wrappers/{cik}.json")
    return changed
