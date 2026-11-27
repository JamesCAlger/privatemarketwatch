"""Text slice L task L2: the loader's label_split rule kind, the lookaround rewrite, and the wrapper copies' rules."""
import json
import re
from pathlib import Path

import pytest

from readings_loader.wrappers import LoadError, flatten, label_examples

WAREHOUSE = Path(__file__).resolve().parent.parent
CIK = "0000000001"
PATTERN = r"(?i)(?P<issuer>[^|]+?)(?:\s+-\s+(?P<instrument_text>[^|]+?))?(?:\s+\d{1,2})?"
RULE = {"target": "label_split", "action": "label_split", "evidence": "made up",
        "parameter": {"pattern": PATTERN, "parts": ["issuer", "instrument_text"], "separators": [" - "],
                      "format": "dash", "source_grade": "untested"},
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


# The lookaround rewrite. Production's BCRED wrapper strips a trailing row number with a look-behind pattern (the third
# alternative of dispatch.issuer_name_strip_re). RE2 has no look-around, so the label_split rule consumes the number
# with `(?:\s+\d{1,2})?` after a lazy issuer. The old form is run here in Python re, the new in the same rule's pattern.
OLD_BCRED = (r"(?<!CLO)\s*,?(?:\s+|(?<=[.,])|(?<=LLC)|(?<=LP)|(?<=Inc)|(?<=Ltd)|(?<=Corp))\d{1,2}$")


def _bcred_rule():
    wrapper = json.loads((WAREHOUSE / "wrappers" / "0001803498.json").read_text(encoding="utf-8"))
    rules = [r for r in wrapper["reading_rules"] if r["action"] == "label_split"]
    assert len(rules) == 1
    return rules[0], wrapper


def _new_issuer(label):
    rule, _ = _bcred_rule()
    m = re.fullmatch(rule["parameter"]["pattern"], label)
    return m.group("issuer") if m else None


def _old_issuer(label):
    return re.sub(OLD_BCRED, "", label).strip()


def test_the_old_lookbehind_form_is_the_one_the_wrapper_holds():
    _, wrapper = _bcred_rule()
    assert OLD_BCRED in wrapper["dispatch"]["issuer_name_strip_re"]


@pytest.mark.parametrize("label", [
    "Kaseya, Inc. 2", "Cornerstone Building Brands, Inc. 2", "CFS Brands, LLC 2", "Cobham Holdings Inc. 12",
    "Octagon Investment Partners 41, Ltd.", "Gannett Fleming Inc", "Magneto Components BuyCo, LLC",
    "Acme Corp 1",
])
def test_old_and_new_forms_agree_on_the_issuer(label):
    assert _new_issuer(label) == _old_issuer(label)


@pytest.mark.parametrize("label, reason", [
    ("Pikes Peak CLO 3", "old form refuses CLO n; the new one consumes the number and int_label holds it (page prints it)"),
    ("Name, Inc.1", "old form strips a number attached to Inc.; the new one needs a space, int_label locates it"),
    ("Name, LLC2", "old form strips a number attached to LLC; the new one needs a space, int_label locates it"),
    ("Acme, 3", "old form also strips the comma before the number; the new one keeps it in the issuer"),
])
def test_the_known_differences_between_the_forms(label, reason):
    assert _new_issuer(label) != _old_issuer(label), reason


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
