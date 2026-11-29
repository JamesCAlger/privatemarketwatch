"""Text slice L task L4 (fix round 1): the loader's label_source rule kind, the wrapper copies' rules, and the cut they declare.

A label_source rule says, for one fund and one table signature between two dates, which printed column holds the issuer
and which the instrument, and how an issuer cell that prints "Issuer - Instrument" is cut (loader version 11). Controller
ruling 18: the cut reads the cell alone, never the label.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import pytest

from readings_loader.wrappers import LoadError, _source_cut, flatten

WAREHOUSE = Path(__file__).resolve().parent.parent
CIKS = ["0001287750", "0001803498", "0001812554", "0001837532", "0001838126"]
CIK = "0000000001"
SIG = "company|investment|fairvalue"
WORDS = r"(?i)\b(?:units?|preferred|class|common)\b"
NAME = r"(?i)(?:\b(?:inc|llc|ltd|limited|corp|corporation|company|plc|l\.?p)\.?$|^[^(]*\))"
CUT = {"separator": " - ", "occurrence": "last", "instrument_words": WORDS, "tail_is_name": NAME}
SEPARATE = {"target": "label_source", "action": "label_source", "evidence": "made up", "valid_from": "2023-03-31",
            "parameter": {"table_signature": SIG, "issuer_column": "company", "instrument_column": "investment",
                          "carry": "nearest_issuer_row", "cut": None, "source_grade": "untested",
                          "cases": [{"row": {"company": "Acme Corp", "investment": "First lien"},
                                     "issuer": "Acme Corp", "instrument": "First lien"},
                                    {"row": {"company": "Acme Corp"}, "issuer": "Acme Corp", "instrument": None}]}}


def _c(cell, issuer, instrument=None, tail=None, refusal=None):
    return {"row": {"company": cell}, "issuer": issuer, "instrument": instrument, "tail": tail, "refusal": refusal}


DASH_CASES = [
    _c("Azalea Parent Corp - Series A-1 Preferred Shares", "Azalea Parent Corp", "Series A-1 Preferred Shares"),
    _c("Kaseya, Inc.", "Kaseya, Inc."),
    _c("Cadence - Southwick, Inc.", "Cadence - Southwick, Inc.", tail="Southwick, Inc.", refusal="no_instrument_word"),
    _c("Foo - Common Cause Inc.", "Foo - Common Cause Inc.", tail="Common Cause Inc.", refusal="tail_is_name"),
]
DASH = {"target": "label_source", "action": "label_source", "evidence": "made up", "valid_from": "2023-03-31",
        "parameter": {"table_signature": "company|fairvalue", "issuer_column": "company", "instrument_column": None,
                      "carry": "none", "cut": CUT, "source_grade": "untested", "cases": DASH_CASES}}


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})


def _with(base, **changes):
    out = json.loads(json.dumps(base))
    for key, value in changes.items():
        if key == "parameter":
            out["parameter"].update(value)
        else:
            out[key] = value
    return out


def test_a_label_source_rule_loads_with_its_dates_and_object_parameter():
    rules, _, _ = _load(SEPARATE, DASH)
    assert [(r["target"], r["action"], r["valid_from"], r["valid_to"], r["validity_basis"]) for r in rules] == [
        ("label_source", "label_source", "2023-03-31", "", "stated")] * 2
    assert json.loads(rules[0]["parameter"])["issuer_column"] == "company"


def test_the_rule_id_does_not_depend_on_key_order():
    a = _load(SEPARATE)[0][0]["rule_id"]
    shuffled = dict(SEPARATE, parameter=dict(reversed(list(SEPARATE["parameter"].items()))))
    assert _load(shuffled)[0][0]["rule_id"] == a


@pytest.mark.parametrize("bad", [
    _with(SEPARATE, valid_from=""),                                                        # a signature has dates
    _with(SEPARATE, valid_from="2023/03/31"),
    _with(SEPARATE, valid_to="2022-01-01"),                                                # ends before it starts
    _with(SEPARATE, parameter={"issuer_column": "name"}),                                  # not a column of the signature
    _with(SEPARATE, parameter={"instrument_column": "company"}),                           # the issuer column twice
    _with(SEPARATE, parameter={"instrument_column": "nothere"}),
    _with(SEPARATE, parameter={"carry": "above"}),                                         # not in the closed list
    _with(SEPARATE, parameter={"source_grade": "good"}),
    _with(SEPARATE, parameter={"cases": []}),                                              # a rule needs cases
    _with(SEPARATE, parameter={"table_signature": ""}),
    _with(SEPARATE, concept_local="Cost", concept_namespace="http://a.example/x"),         # a label_source rule has no selector
    _with(SEPARATE, target="rate_text"),                                                   # target and action go together
    _with(DASH, parameter={"instrument_column": "fairvalue"}),                             # a cut and an instrument column
    _with(DASH, parameter={"cut": {"separator": " - ", "instrument_words": WORDS}}),       # a cut has all four keys
    _with(DASH, parameter={"cut": dict(CUT, separator="")}),
    _with(DASH, parameter={"cut": dict(CUT, occurrence="middle")}),                        # first or last
    _with(DASH, parameter={"cut": dict(CUT, instrument_words=r"(?=Units)")}),              # look-ahead is not in RE2
    _with(DASH, parameter={"cut": dict(CUT, tail_is_name=r"(?<=x)y")}),
    _with(DASH, parameter={"cut": dict(CUT, tail_is_name="")}),
])
def test_a_malformed_label_source_rule_stops_the_load(bad):
    with pytest.raises(LoadError):
        _load(bad)


def test_an_unknown_parameter_key_stops_the_load():
    bad = _with(SEPARATE, parameter={"note": "x"})
    with pytest.raises(LoadError, match="exactly"):
        _load(bad)


def test_a_case_that_reads_another_value_stops_the_load():
    wrong_instrument = _with(SEPARATE, parameter={"cases": [
        {"row": {"company": "Acme Corp", "investment": "First lien"}, "issuer": "Acme Corp", "instrument": "Second lien"}]})
    with pytest.raises(LoadError, match="reads"):
        _load(wrong_instrument)
    wrong_cut = _with(DASH, parameter={"cases": [_c("Azalea Parent Corp - Series A-1 Preferred Shares",
                                                    "Azalea Parent Corp - Series A-1 Preferred Shares")] + DASH_CASES[1:]})
    with pytest.raises(LoadError, match="reads"):
        _load(wrong_cut)
    wrong_tail = _with(DASH, parameter={"cases": DASH_CASES[:2] + [
        _c("Cadence - Southwick, Inc.", "Cadence - Southwick, Inc.", tail=None, refusal="no_instrument_word")]
        + DASH_CASES[3:]})
    with pytest.raises(LoadError, match="reads"):                                          # a refused cut keeps its tail
        _load(wrong_tail)


@pytest.mark.parametrize("drop", ["cut", "no_instrument_word", "tail_is_name", "no_separator"])
def test_a_rule_with_a_cut_needs_a_case_of_each_kind(drop):
    kinds = {"cut": DASH_CASES[0], "no_instrument_word": DASH_CASES[2], "tail_is_name": DASH_CASES[3],
             "no_separator": DASH_CASES[1]}
    cases = [c for k, c in kinds.items() if k != drop]
    with pytest.raises(LoadError, match="needs a case"):
        _load(_with(DASH, parameter={"cases": cases}))


def test_a_cut_rule_case_needs_the_tail_and_the_refusal():
    cases = [{k: v for k, v in c.items() if k not in ("tail", "refusal")} for c in DASH_CASES]
    with pytest.raises(LoadError, match="case is"):
        _load(_with(DASH, parameter={"cases": cases}))


def test_two_rules_of_one_signature_may_not_overlap_in_time():
    with pytest.raises(LoadError, match="overlap"):
        _load(_with(SEPARATE, valid_to="2024-12-31"), _with(SEPARATE, valid_from="2024-12-31"))
    with pytest.raises(LoadError, match="overlap"):
        _load(SEPARATE, _with(SEPARATE, valid_from="2025-01-01"))                    # an open end is unbounded


def test_adjacent_dates_other_signatures_and_other_funds_are_allowed():
    _load(_with(SEPARATE, valid_to="2024-12-31"), _with(SEPARATE, valid_from="2025-01-01"))
    _load(SEPARATE, DASH)                                                              # another signature, same dates
    flatten("0000000002", {"reading_rules": [SEPARATE]})                               # another fund: its own call


@pytest.mark.parametrize("cell, issuer, instrument, refusal, tail", [
    ("Azalea Parent Corp - Series A-1 Preferred Shares", "Azalea Parent Corp", "Series A-1 Preferred Shares", None, None),
    ("Jayhawk Holdings, LP - A-2 Common Units", "Jayhawk Holdings, LP", "A-2 Common Units", None, None),
    # the LAST separator is the cut; the head keeps a bracket that holds the separator's own text
    ("Box, LLC - (BP Alpha, L.P.) - Class A Units", "Box, LLC - (BP Alpha, L.P.)", "Class A Units", None, None),
    # FALSE POSITIVES of the cut, each keeping the whole cell and holding the tail:
    # a company name with no instrument word after the dash
    ("Cadence - Southwick, Inc.", "Cadence - Southwick, Inc.", None, "no_instrument_word", "Southwick, Inc."),
    # a company name that holds a list word after the dash and ends in a legal form
    ("Foo - Common Cause Inc.", "Foo - Common Cause Inc.", None, "tail_is_name", "Common Cause Inc."),
    ("Foo - Class A Holdings L.P.", "Foo - Class A Holdings L.P.", None, "tail_is_name", "Class A Holdings L.P."),
    # the bracket guard (L11 A1): a separator inside a bracket the head opened, the tail's one bracket its last character: cut, the bracket
    # goes back to the issuer
    ("Foo (Bar - Class A Units)", "Foo (Bar)", "Class A Units", None, None),
    ("GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP - Class A Common Units)",
     "GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP)", "Class A Common Units", None, None),
    # FALSE POSITIVES of the bracket guard, each stays refused with the tail held: the bracket is not the tail's last character; it was not
    # opened in the head; the tail has a second bracket; the tail ends in a legal form; the tail holds no instrument word; a real
    # instrument that ends in a legal form (a known wrong non-cut)
    ("Foo (Bar - Class A) Units", "Foo (Bar - Class A) Units", None, "tail_is_name", "Class A) Units"),
    ("Foo - Class A Units)", "Foo - Class A Units)", None, "tail_is_name", "Class A Units)"),
    ("Foo (Bar - Common Cause Inc.)", "Foo (Bar - Common Cause Inc.)", None, "tail_is_name", "Common Cause Inc.)"),
    ("Foo (Bar - Mezzanine Tranche)", "Foo (Bar - Mezzanine Tranche)", None, "no_instrument_word", "Mezzanine Tranche)"),
    ("Foo (Bar) - Class A Units", "Foo (Bar)", "Class A Units", None, None),
    # L11 fix round 1 (review M2), the narrower guard: a tail with a balanced inner bracket plus the closing one is not moved back, and
    # tail_is_name does not refuse it (its unmatched-bracket test needs a tail with no opening bracket): the plain cut is made. A KNOWN WRONG
    # CUT (a limit, not a pass); 0 page cuts of this shape in the five funds (scripts/text/q_l11f_unbalanced_cut.sql)
    ("Foo (Bar - Series A (Voting) Units)", "Foo (Bar", "Series A (Voting) Units)", None, None),
    # an instrument with none of the list words: stays in the issuer, the tail is held
    ("Foo - Mezzanine Tranche", "Foo - Mezzanine Tranche", None, "no_instrument_word", "Mezzanine Tranche"),
    # a dash with nothing after it, no dash, a hyphen that is not the separator
    ("Acme - ", "Acme - ", None, "empty_part", ""),
    ("Kaseya, Inc.", "Kaseya, Inc.", None, None, None),
    ("Smith-Jones Holdings, Class A", "Smith-Jones Holdings, Class A", None, None, None),
])
def test_the_cut_reads_the_cell_alone(cell, issuer, instrument, refusal, tail):
    assert _source_cut(CUT, cell) == (issuer, instrument, refusal, tail)


def test_a_known_wrong_cut_is_stated():
    """A company name with a list word that does not end in a legal form is cut: the guard cannot refuse it. This test records
    the limit; it does not excuse it."""
    assert _source_cut(CUT, "Foo - Common Cause") == ("Foo", "Common Cause", None, None)


def test_first_and_last_occurrence_differ_on_two_separators():
    text = "A - B Units - Class C"
    assert _source_cut(dict(CUT, occurrence="first"), text) == ("A", "B Units - Class C", None, None)
    assert _source_cut(dict(CUT, occurrence="last"), text) == ("A - B Units", "Class C", None, None)


# The wrapper copies: every fund has rules, each rule names real columns of its signature, rules of one signature do not
# overlap (the loader checks), and the generator leaves the files as they are.
def _rules(cik):
    wrapper = json.loads((WAREHOUSE / "wrappers" / f"{cik}.json").read_text(encoding="utf-8"))
    rules, _, _ = flatten(cik, wrapper)
    return [(r, json.loads(r["parameter"])) for r in rules if r["action"] == "label_source"]


@pytest.mark.parametrize("cik", CIKS)
def test_every_wrapper_copy_has_dated_label_source_rules_with_columns_of_their_signature(cik):
    rules = _rules(cik)
    assert rules
    for r, p in rules:
        columns = p["table_signature"].split("|")
        assert r["valid_from"] and p["issuer_column"] in columns
        assert p["instrument_column"] is None or p["instrument_column"] in columns
        assert p["source_grade"] in ("checked", "matches_few_rows", "untested", "owner")


def test_the_two_funds_that_print_one_cell_declare_the_cut_and_the_rest_print_an_instrument_column():
    cuts = {cik for cik in CIKS for _, p in _rules(cik) if p["cut"] is not None}
    assert cuts == {"0001803498", "0001838126"}
    for cik in CIKS:
        for _, p in _rules(cik):
            assert (p["cut"] is None) == (p["instrument_column"] is not None), (cik, p["table_signature"])


def test_a_dba_name_with_the_separator_and_an_instrument_word_is_cut_after_the_dba_in_every_cut_fund():
    """A real case of the rule (the loader asserts its result): "(dba X)" stays in the issuer, the cut is made after it."""
    for cik in ("0001803498", "0001838126"):
        for _, p in _rules(cik):
            dba = [c for c in p["cases"] if re.search(r"\(dba\b", c["row"][p["issuer_column"]], re.I) and c["instrument"]]
            assert dba, (cik, p["table_signature"])
            for c in dba:
                assert re.search(r"\(dba\b", c["issuer"], re.I) and c["instrument"] == "Class A Units"
                assert _source_cut(p["cut"], c["row"][p["issuer_column"]])[:2] == (c["issuer"], c["instrument"])


def test_a_dba_or_fka_name_is_not_changed_by_any_rule_case_without_a_cut():
    for cik in CIKS:
        for _, p in _rules(cik):
            if p["cut"] is not None:
                continue
            for case in p["cases"]:
                text = case["row"][p["issuer_column"]]
                if re.search(r"\((?:dba|fka)\b", text, re.I):
                    assert case["issuer"] == text


def test_the_cut_funds_cut_the_last_separator_and_keep_the_company_name_guards():
    for cik in ("0001803498", "0001838126"):
        for _, p in _rules(cik):
            assert p["cut"]["occurrence"] == "last" and p["cut"]["separator"] == " - "
            refusals = {c["refusal"] for c in p["cases"]}
            assert {"no_instrument_word", "tail_is_name"} <= refusals


def test_the_generator_changes_no_wrapper():
    done = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / "label_source_rules_to_wrappers.py"),
                           "--check"], capture_output=True, text=True, cwd=WAREHOUSE, timeout=60)
    assert done.returncode == 0, done.stdout + done.stderr
