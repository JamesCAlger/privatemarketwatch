"""Text slice L task L2 (and fix round 1): the loader's label_split rule kind and the wrapper copies' rules, by the cut."""
import json
import re
from pathlib import Path

import pytest

from readings_loader.wrappers import LoadError, flatten, label_examples

WAREHOUSE = Path(__file__).resolve().parent.parent
CIK = "0000000001"
PATTERN = r"(?i)(?P<issuer>[^|]+?)(?:\s+-\s+(?P<instrument_text>[^|]+?))?"
RULE = {"target": "label_split", "action": "label_split", "evidence": "made up",
        "parameter": {"pattern": PATTERN, "parts": ["issuer", "instrument_text"], "separators": [" - "],
                      "format": "dash", "source_grade": "untested",
                      "cases": [{"label": "Acme, LP - Class A Units",
                                 "parts": {"issuer": "Acme, LP", "instrument_text": "Class A Units"}},
                                {"label": "Acme Holdings 2", "parts": {"issuer": "Acme Holdings 2"}}]},
        "valid_from": "2023-03-31",
        "label_examples_match": ["Acme, LP - Class A Units", "Acme Holdings 2"],
        "label_examples_no_match": ["Acme | Hotel"]}


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})


def _with(**changes):
    out = json.loads(json.dumps(RULE))
    for key, value in changes.items():
        if key == "parameter":
            out["parameter"].update(value)
        else:
            out[key] = value
    return out


def test_a_label_split_rule_loads_with_its_examples():
    rules, _, _ = _load(RULE)
    r = rules[0]
    assert (r["target"], r["action"], r["valid_from"], r["valid_to"], r["validity_basis"]) == (
        "label_split", "label_split", "2023-03-31", "", "stated")
    assert json.loads(r["parameter"])["format"] == "dash"
    got = {(e["label"], e["expected_match"]) for e in label_examples(CIK, {"reading_rules": [RULE]})}
    assert got == {("Acme, LP - Class A Units", True), ("Acme Holdings 2", True), ("Acme | Hotel", False)}


def test_the_rule_id_does_not_depend_on_key_order():
    a = _load(RULE)[0][0]["rule_id"]
    shuffled = dict(RULE, parameter=dict(reversed(list(RULE["parameter"].items()))))
    assert _load(shuffled)[0][0]["rule_id"] == a


@pytest.mark.parametrize("bad", [
    {"valid_from": ""},                                       # no dates at all
    {"valid_from": None},
    {"valid_to": "2022-01-01"},                               # ends before it starts
    {"valid_from": "2023/03/31"},
    {"label_examples_match": ["Acme | Hotel"]},               # a must-match example the pattern does not fit
    {"label_examples_no_match": ["Acme Holdings 2"]},         # a must-not-match example the pattern fits
    {"label_examples_match": ["Acme Holdings 2"]},            # separator ' - ' held by no must-match example
    {"label_examples_no_match": None},                        # no must-not-match example
    {"parameter": {"pattern": r"(?P<issuer>.+)(?<!x)"}},     # look-around
    {"parameter": {"pattern": r"(?P<issuer>.+)(?P<instrument_text>.*)\1"}},   # back-reference
    {"parameter": {"pattern": "(?P<issuer>"}},                # not a regular expression
    {"parameter": {"parts": ["instrument_text", "issuer"]}},  # not the groups in order
    {"parameter": {"parts": ["issuer", "colour"]}},           # an unknown part
    {"parameter": {"parts": ["instrument_text"]}},            # no issuer
    {"parameter": {"pattern": r"(?P<issuer>.+?)(\d)", "parts": ["issuer"]}},   # a group that is not a part
    {"parameter": {"format": ""}},
    {"parameter": {"source_grade": "great"}},
    {"parameter": {"separators": []}},
    {"concept_local": "X"},                                   # a selector
])
def test_a_malformed_label_split_rule_stops_the_load(bad):
    rule = _with(**{k: v for k, v in bad.items()})
    for key in [k for k, v in rule.items() if v is None]:
        del rule[key]
    with pytest.raises(LoadError):
        _load(rule)


def test_an_unknown_parameter_key_stops_the_load():
    rule = _with()
    rule["parameter"]["extra"] = 1
    with pytest.raises(LoadError):
        _load(rule)


def test_two_rules_of_one_format_may_not_overlap_in_time():
    a = _with(valid_to="2024-12-31")
    b = _with(valid_from="2024-12-31")                        # starts on a's last day
    with pytest.raises(LoadError, match="overlap"):
        _load(a, b)
    with pytest.raises(LoadError, match="overlap"):
        _load(_with(), _with(valid_from="2030-01-01"))        # an open end is unbounded


def test_adjacent_dates_and_other_formats_are_allowed():
    a = _with(valid_to="2024-12-31")
    b = _with(valid_from="2025-03-31")
    assert len(_load(a, b)[0]) == 2
    other = _with(parameter={"format": "pipe"})               # another format may run at the same time
    assert len(_load(_with(), other)[0]) == 2


def test_other_funds_rules_do_not_clash():
    assert len(flatten("0000000002", {"reading_rules": [RULE]})[0]) == 1


def test_a_rate_rule_still_needs_a_label_pattern_for_examples():
    rate = {"target": "rate_text", "action": "rate_code", "evidence": "x", "parameter": {"code": "S"},
            "label_examples_match": ["Acme"]}
    with pytest.raises(LoadError, match="needs a label_pattern"):
        _load(rate)


# Controller ruling 13 (L2 fix round 1): the patterns describe the label's core text and have no group for the row number,
# the affiliation text or the marker. The old BCRED look-behind row-number test is gone with the row number: int_label
# owns it. What replaces it is the cut asserted per rule (the cases) and the old-against-new test in dbt
# (tests/label_split_old_new_cut.sql).
@pytest.mark.parametrize("part", ["row_number", "affiliation_marker", "marker"])
def test_a_decoration_part_is_refused(part):
    rule = _with(parameter={"pattern": r"(?P<issuer>[^|]+?)(?:\s+-\s+(?P<instrument_text>[^|]+?))?(?P<%s>x)?" % part,
                            "parts": ["issuer", "instrument_text", part]})
    with pytest.raises(LoadError, match="int_label"):
        _load(rule)


def test_a_case_with_the_wrong_cut_stops_the_load():
    rule = _with()
    rule["parameter"]["cases"] = [{"label": "Acme, LP - Class A Units", "parts": {"issuer": "Acme", "instrument_text": "Class A Units"}}]
    with pytest.raises(LoadError, match="is cut"):
        _load(rule)


def test_a_case_that_names_a_part_the_pattern_leaves_empty_stops_the_load():
    rule = _with()
    rule["parameter"]["cases"] = [{"label": "Acme Holdings", "parts": {"issuer": "Acme Holdings", "instrument_text": "x"}}]
    with pytest.raises(LoadError, match="is cut"):
        _load(rule)


def test_a_case_that_does_not_fit_stops_the_load():
    rule = _with()
    rule["parameter"]["cases"] = [{"label": "Acme | Hotel", "parts": {"issuer": "Acme"}}]
    with pytest.raises(LoadError, match="does not fit"):
        _load(rule)


def test_a_rule_needs_cases():
    rule = _with()
    rule["parameter"]["cases"] = []
    with pytest.raises(LoadError, match="cases"):
        _load(rule)


def _wrapper_rules(cik):
    wrapper = json.loads((WAREHOUSE / "wrappers" / f"{cik}.json").read_text(encoding="utf-8"))
    return [(r, json.loads(json.dumps(r["parameter"]))) for r in wrapper["reading_rules"] if r["action"] == "label_split"]


def _cut(cik, fmt, label):
    """The parts the wrapper copy's rule of one format cuts from a core text (None when it does not fit)."""
    (rule, param), = [(r, p) for r, p in _wrapper_rules(cik) if p["format"] == fmt]
    m = re.fullmatch(param["pattern"], label)
    return None if not m else {p: m.group(p) for p in param["parts"] if m.group(p) is not None}


BLUE_OWL = "0001812554"
ARES = "0001287750"


@pytest.mark.parametrize("label", [
    "Foo, Senior Holdings LLC", "Bar, Unsecured Creditors Trust", "Baz Capital, Common Holdings Inc.",
    "Qux, Class Action Fund LP", "Quux, Preferred Capital Partners", "Acme, Series Investments LLC",
    "Acme, Warrants Holdings Corp",
])
def test_blue_owl_comma_needs_a_real_instrument_phrase(label):
    # controller ruling 14: a bare starter word after a comma is part of the name, not an instrument
    assert _cut(BLUE_OWL, "comma", label) == {"issuer": label}


@pytest.mark.parametrize("label, instrument", [
    ("Foo, Senior secured notes", "Senior secured notes"),
    ("Foo, Senior convertible notes", "Senior convertible notes"),
    ("Foo, Unsecured notes", "Unsecured notes"),
    ("Foo, Class A units", "Class A units"),
    ("Foo, Series B preferred stock", "Series B preferred stock"),
    ("Foo, First lien senior secured loan", "First lien senior secured loan"),
])
def test_blue_owl_comma_still_cuts_a_real_instrument_phrase(label, instrument):
    assert _cut(BLUE_OWL, "comma", label) == {"issuer": "Foo", "instrument_text": instrument}


def test_blue_owl_comma_cuts_at_the_first_comma_before_a_phrase():
    assert _cut(BLUE_OWL, "comma", "Acme, Inc., First lien senior secured loan") == {
        "issuer": "Acme, Inc.", "instrument_text": "First lien senior secured loan"}


def test_ares_comma_does_not_cut_inside_a_count_and_keeps_the_last_comma_cut_elsewhere():
    assert _cut(ARES, "comma", "Acme Corp, Warrant to purchase up to 1,088,780 units") == {
        "issuer": "Acme Corp", "instrument_text": "Warrant to purchase up to 1,088,780 units"}
    assert _cut(ARES, "comma", "Rawlings, Inc. and SEP Fund, L.P., First lien senior secured loan") == {
        "issuer": "Rawlings, Inc. and SEP Fund, L.P.", "instrument_text": "First lien senior secured loan"}
    assert _cut(ARES, "comma", "Acme Holdings, LLC") is None          # no instrument word: not read
    assert _cut(ARES, "comma", "Acme, LLC , First lien senior secured loan") == {
        "issuer": "Acme, LLC", "instrument_text": "First lien senior secured loan"}    # a space before the comma


def test_a_pipe_rule_does_not_fit_a_comma_label_and_the_reverse():
    assert _cut(ARES, "pipe", "Acme, LLC, First lien senior secured loan") is None
    assert _cut(ARES, "comma", "Acme, LLC | First lien senior secured loan") is None


def test_apollo_cuts_the_dash_the_marker_phrase_leaves_and_the_rate_and_maturity_text():
    cut = _cut("0001837532", "marker_or_lien",
               "Electric Utilities Westinghouse WEC Holdings Inc  - First Lien Secured Debt - Term Loan "
               "Interest Rate S+275, 0.00% Floor Maturity Date 1/27/2031")
    assert cut == {"head": "Electric Utilities Westinghouse WEC Holdings Inc",
                   "instrument_text": "First Lien Secured Debt - Term Loan",
                   "rate_text": "Interest Rate S+275, 0.00% Floor", "maturity_text": "Maturity Date 1/27/2031"}


def test_a_held_number_stays_in_the_issuer():
    # int_label held the 3 (the page prints it as part of the name), so it is in the core and in the issuer
    assert _cut("0001803498", "whole_or_dash", "Pikes Peak CLO 3") == {"issuer": "Pikes Peak CLO 3"}
    assert _cut("0001838126", "whole_or_dash", "Pikes Peak CLO 3") == {"issuer": "Pikes Peak CLO 3"}


def test_no_wrapper_pattern_has_a_group_for_the_row_number_or_the_affiliation():
    for cik in ["0001287750", "0001803498", "0001812554", "0001837532", "0001838126"]:
        for _, param in _wrapper_rules(cik):
            assert not re.search(r"row_number|affiliation|marker|non-?\|no-|\(\?:\\s\+\\d\{1,2\}\)", param["pattern"], re.I)
            assert not re.search(r"\\d\{1,2\}", param["pattern"]), (cik, param["pattern"])


# The wrapper copies' rules: every fund has them, none uses look-around, and the generator leaves the file as it is.
@pytest.mark.parametrize("cik", ["0001287750", "0001803498", "0001812554", "0001837532", "0001838126"])
def test_the_wrapper_copy_loads_and_its_rules_are_sound(cik):
    wrapper = json.loads((WAREHOUSE / "wrappers" / f"{cik}.json").read_text(encoding="utf-8"))
    rules, _, _ = flatten(cik, wrapper)
    splits = [r for r in rules if r["action"] == "label_split"]
    assert splits and all(r["valid_from"] for r in splits)
    for r in splits:
        assert not re.search(r"\(\?[=!<]", json.loads(r["parameter"])["pattern"])


def test_the_generator_changes_no_wrapper():
    import subprocess
    import sys
    done = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / "label_split_rules_to_wrappers.py"),
                           "--check"], capture_output=True, text=True, cwd=WAREHOUSE, timeout=60)
    assert done.returncode == 0, done.stdout + done.stderr


# L2 fix round 2: the digit-comma guard of Ares' comma rule, and the legal-form tail of Blue Owl's.
@pytest.mark.parametrize("label, issuer, instrument", [
    ("Acme Corp 2, First lien senior secured loan", "Acme Corp 2", "First lien senior secured loan"),   # digit then ", "
    ("Foo 1,2 Holdings, Common stock", "Foo 1,2 Holdings", "Common stock"),                              # comma between digits in the issuer
    ("Foo, Warrant to purchase 1,088,780 units", "Foo", "Warrant to purchase 1,088,780 units"),         # a count inside the instrument
    ("Acme Corp, Warrant to purchase up to 1,088,780 units", "Acme Corp", "Warrant to purchase up to 1,088,780 units"),
])
def test_ares_comma_digit_guard_cuts_where_it_should(label, issuer, instrument):
    assert _cut(ARES, "comma", label) == {"issuer": issuer, "instrument_text": instrument}


@pytest.mark.parametrize("label", ["Acme 1,088,780 units", "Acme, 1,088,780 units"])
def test_ares_comma_does_not_cut_a_count_that_ends_or_starts_the_text(label):
    assert _cut(ARES, "comma", label) is None


@pytest.mark.parametrize("label", ["Foo, Preferred Stock Holdings LLC", "Foo, Common Units Corp",
                                   "Foo, Senior Secured Capital Inc.", "Foo, Class A Units Holdings Ltd."])
def test_blue_owl_comma_does_not_cut_a_phrase_that_ends_in_a_legal_form(label):
    assert _cut(BLUE_OWL, "comma", label) == {"issuer": label}


@pytest.mark.parametrize("label, instrument", [
    ("Foo, First lien senior secured delayed draw term loan B", "First lien senior secured delayed draw term loan B"),
    ("Foo, Common units", "Common units"),
    ("Foo, Preferred Stock", "Preferred Stock"),
    ("Foo, Specialty finance equity investment", "Specialty finance equity investment"),
])
def test_blue_owl_comma_still_cuts_instruments_that_end_in_an_instrument_noun(label, instrument):
    assert _cut(BLUE_OWL, "comma", label) == {"issuer": "Foo", "instrument_text": instrument}


# Text slice L task L3 fix round 2: the optional head_cut parameter (loader version 12).
HEAD_RULE = {"target": "label_split", "action": "label_split", "evidence": "made up",
             "parameter": {"pattern": r"(?P<head>.+?)\s+(?P<instrument_text>First Lien.*)", "parts": ["head", "instrument_text"],
                           "separators": [" "], "format": "h", "source_grade": "untested",
                           "cases": [{"label": "Software Acme Co First Lien Debt",
                                      "parts": {"head": "Software Acme Co", "instrument_text": "First Lien Debt"}}],
                           "head_cut": {"not_a_name": ["llc", "inc"],
                                        "cases": [{"head": "Software Acme Co", "h1": "Software", "h0": "Acme",
                                                   "issuer": "Co", "h0_cut": True}]}},
             "valid_from": "2023-03-31",
             "label_examples_match": ["Software Acme Co First Lien Debt"],
             "label_examples_no_match": ["Software Acme Co"]}


def test_head_cut_loads_on_a_rule_that_names_a_head():
    rules, _, _ = _load(HEAD_RULE)
    assert "head_cut" in json.loads(rules[0]["parameter"])


@pytest.mark.parametrize("change", [
    {"not_a_name": []},                                   # no words
    {"not_a_name": ["LLC"]},                              # not lower case
    {"not_a_name": ["llc", "llc"]},                       # repeated
    {"cases": []},                                        # no cases
    {"cases": [{"head": "a", "h1": "b"}]},                # a case with missing keys
    {"extra": 1},                                         # an unknown key
])
def test_head_cut_refuses_a_bad_shape(change):
    rule = json.loads(json.dumps(HEAD_RULE))
    rule["parameter"]["head_cut"].update(change)
    with pytest.raises(LoadError):
        _load(rule)


def test_head_cut_is_refused_without_a_head_part():
    rule = _with(parameter={"head_cut": HEAD_RULE["parameter"]["head_cut"]})
    with pytest.raises(LoadError):
        _load(rule)


# Text slice L task L3 fix round 3 (controller ruling 22): the optional label_split `cut` (loader version 13).
CUT = {"separator": " - ", "occurrence": "last", "instrument_words": r"(?i)\b(?:class|units?|common)\b",
       "tail_is_name": r"(?i)\b(?:inc|llc)\.?$"}
CUT_RULE = {"target": "label_split", "action": "label_split", "evidence": "made up",
            "parameter": {"pattern": r"(?i)(?P<issuer>[^|]+)", "parts": ["issuer"], "separators": [" - "], "format": "dash",
                          "source_grade": "untested", "cut": CUT,
                          "cases": [{"label": "Acme, LP - Class A Units",
                                     "parts": {"issuer": "Acme, LP", "instrument_text": "Class A Units"}},
                                    {"label": "Cadence - Southwick, Inc.", "parts": {"issuer": "Cadence - Southwick, Inc."}},
                                    {"label": "Foo - Common Cause Inc.", "parts": {"issuer": "Foo - Common Cause Inc."}},
                                    {"label": "Acme Holdings", "parts": {"issuer": "Acme Holdings"}}]},
            "valid_from": "2023-03-31",
            "label_examples_match": ["Acme, LP - Class A Units", "Acme Holdings"],
            "label_examples_no_match": ["Acme | Hotel"]}


def test_a_label_split_cut_loads_and_its_cases_assert_the_cut_and_the_refusals():
    rules, _, _ = _load(CUT_RULE)
    assert json.loads(rules[0]["parameter"])["cut"]["occurrence"] == "last"


@pytest.mark.parametrize("change", [
    {"cut": dict(CUT, occurrence="middle")},                       # not first or last
    {"cut": dict(CUT, tail_is_name="")},                           # no name pattern
    {"cut": dict(CUT, instrument_words=r"(?<!x)Class")},           # look-around
    {"cut": {k: v for k, v in CUT.items() if k != "separator"}},   # a key missing
    {"parts": ["issuer", "instrument_text"], "pattern": r"(?i)(?P<issuer>[^|]+?)(?:\s+-\s+(?P<instrument_text>[^|]+?))?"},  # a cut needs the parts [issuer]
])
def test_a_label_split_cut_is_refused_when_wrong(change):
    with pytest.raises(LoadError):
        _load(_with_cut(**change))


def _with_cut(**changes):
    out = json.loads(json.dumps(CUT_RULE))
    out["parameter"].update(changes)
    return out


def test_a_label_split_cut_case_must_state_the_cut():
    rule = _with_cut()
    rule["parameter"]["cases"][1] = {"label": "Cadence - Southwick, Inc.", "parts": {"issuer": "Cadence", "instrument_text": "Southwick, Inc."}}
    with pytest.raises(LoadError):
        _load(rule)


def test_a_label_split_cut_needs_a_case_for_each_refusal():
    rule = _with_cut()
    rule["parameter"]["cases"] = rule["parameter"]["cases"][:1] + rule["parameter"]["cases"][3:]
    with pytest.raises(LoadError):
        _load(rule)


def test_the_dash_guard_is_one_definition_for_the_label_rule_and_the_page_rule():
    # BCRED and HPS: the label_split cut and the label_source cut carry the same words, tail pattern, separator and occurrence
    for cik in ("0001803498", "0001838126"):
        wrapper = json.loads((WAREHOUSE / "wrappers" / f"{cik}.json").read_text(encoding="utf-8"))
        rules = [e for e in wrapper["reading_rules"] if e.get("action") in ("label_split", "label_source")]
        cuts = {e["action"]: e["parameter"]["cut"] for e in rules if e["parameter"].get("cut")}
        assert set(cuts) == {"label_split", "label_source"}, cik
        assert cuts["label_split"] == cuts["label_source"], cik
