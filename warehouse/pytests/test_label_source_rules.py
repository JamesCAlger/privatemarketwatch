"""Text slice L task L4: the loader's label_source rule kind, the wrapper copies' rules, and the cut they declare.

A label_source rule says, for one fund and one table signature between two dates, which printed column holds the issuer
and which the instrument, and how an issuer cell that prints "Issuer - Instrument" is cut (loader version 10).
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
WORDS = r"(?i)\b(?:units?|preferred|class)\b"
SEPARATE = {"target": "label_source", "action": "label_source", "evidence": "made up", "valid_from": "2023-03-31",
            "parameter": {"table_signature": SIG, "issuer_column": "company", "instrument_column": "investment",
                          "carry": "nearest_issuer_row", "cut": None, "source_grade": "untested",
                          "cases": [{"row": {"company": "Acme Corp", "investment": "First lien"},
                                     "issuer": "Acme Corp", "instrument": "First lien"},
                                    {"row": {"company": "Acme Corp"}, "issuer": "Acme Corp", "instrument": None}]}}
DASH = {"target": "label_source", "action": "label_source", "evidence": "made up", "valid_from": "2023-03-31",
        "parameter": {"table_signature": "company|fairvalue", "issuer_column": "company", "instrument_column": None,
                      "carry": "none", "cut": {"separator": " - ", "instrument_words": WORDS},
                      "source_grade": "untested",
                      "cases": [{"row": {"company": "Azalea Parent Corp - Series A Preferred Shares"},
                                 "issuer": "Azalea Parent Corp", "instrument": "Series A Preferred Shares"},
                                {"row": {"company": "Cadence - Southwick, Inc."},
                                 "issuer": "Cadence - Southwick, Inc.", "instrument": None}]}}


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
    _with(SEPARATE, concept_local="Cost", concept_namespace="http://a.example/x"),  # a label_source rule has no selector
    _with(SEPARATE, target="rate_text"),                                                   # target and action go together
    _with(DASH, parameter={"instrument_column": "fairvalue"}),                             # a cut and an instrument column
    _with(DASH, parameter={"cut": {"separator": " - "}}),                                  # a cut has its words
    _with(DASH, parameter={"cut": {"separator": "", "instrument_words": WORDS}}),
    _with(DASH, parameter={"cut": {"separator": " - ", "instrument_words": r"(?=Units)"}}),  # look-ahead is not in RE2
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
    wrong_cut = _with(DASH, parameter={"cases": [
        {"row": {"company": "Azalea Parent Corp - Series A Preferred Shares"}, "issuer": "Azalea Parent Corp - Series A "
         "Preferred Shares", "instrument": None},
        {"row": {"company": "Cadence - Southwick, Inc."}, "issuer": "Cadence - Southwick, Inc.", "instrument": None}]})
    with pytest.raises(LoadError, match="reads"):
        _load(wrong_cut)


def test_a_rule_with_a_cut_needs_a_case_it_cuts_and_a_case_it_does_not():
    only_cut = _with(DASH, parameter={"cases": [DASH["parameter"]["cases"][0]]})
    only_whole = _with(DASH, parameter={"cases": [DASH["parameter"]["cases"][1]]})
    for bad in (only_cut, only_whole):
        with pytest.raises(LoadError, match="needs a case"):
            _load(bad)


def test_two_rules_of_one_signature_may_not_overlap_in_time():
    with pytest.raises(LoadError, match="overlap"):
        _load(_with(SEPARATE, valid_to="2024-12-31"), _with(SEPARATE, valid_from="2024-12-31"))
    with pytest.raises(LoadError, match="overlap"):
        _load(SEPARATE, _with(SEPARATE, valid_from="2025-01-01"))                    # an open end is unbounded


def test_adjacent_dates_other_signatures_and_other_funds_are_allowed():
    _load(_with(SEPARATE, valid_to="2024-12-31"), _with(SEPARATE, valid_from="2025-01-01"))
    _load(SEPARATE, DASH)                                                              # another signature, same dates
    flatten("0000000002", {"reading_rules": [SEPARATE]})                               # another fund: its own call


@pytest.mark.parametrize("cell, issuer, instrument", [
    ("Azalea Parent Corp - Series A-1 Preferred Shares", "Azalea Parent Corp", "Series A-1 Preferred Shares"),
    ("Jayhawk Holdings, LP - A-2 Common Units", "Jayhawk Holdings, LP", "A-2 Common Units"),
    # FALSE POSITIVES of the cut: a company name printed with a dash (no instrument word after it), a dash with
    # nothing after it, a cell with no dash, and a dash inside a hyphenated word (not the separator)
    ("Cadence - Southwick, Inc.", "Cadence - Southwick, Inc.", None),
    ("Acme - ", "Acme - ", None),
    ("Kaseya, Inc.", "Kaseya, Inc.", None),
    ("Smith-Jones Holdings, Class A", "Smith-Jones Holdings, Class A", None),
])
def test_the_cut_reads_the_instrument_only_after_the_separator_with_an_instrument_word(cell, issuer, instrument):
    assert _source_cut({"separator": " - ", "instrument_words": WORDS}, cell) == (issuer, instrument)


def test_the_cut_takes_the_first_separator_only():
    assert _source_cut({"separator": " - ", "instrument_words": WORDS}, "A - B Units - Class C") == (
        "A", "B Units - Class C")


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


def test_a_dba_or_fka_name_is_not_cut_or_changed_by_any_rule_case():
    # the cut applies to an issuer cell with " - " only; a (dba X) or (fka X) name has none and is read whole
    for cik in CIKS:
        for _, p in _rules(cik):
            for case in p["cases"]:
                text = case["row"][p["issuer_column"]]
                if re.search(r"\((?:dba|fka)\b", text, re.I):
                    assert case["issuer"] == text


def test_the_generator_changes_no_wrapper():
    done = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / "label_source_rules_to_wrappers.py"),
                           "--check"], capture_output=True, text=True, cwd=WAREHOUSE, timeout=60)
    assert done.returncode == 0, done.stdout + done.stderr
