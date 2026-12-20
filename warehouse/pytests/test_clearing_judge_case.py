"""The judge's case folder (slice 7 Part 2 spec 6.1 and 6.2, plan Task 12): an allow-list at every level, one filter rendered
twice (case.json, case.md), the no-page variant, and the refusals. No model is called."""
import copy
import json
import os
import re
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import judge_case  # noqa: E402

WAREHOUSE = Path(__file__).resolve().parents[1]
# the line dict of pytests/test_clearing_package.py
LINE = {"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "0.5", "new": "4.5",
        "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"}, "via": None}

FORBIDDEN = ("notes", "reasoning", "signature", "needs_owner", "failed_gates", "attempts", "other_judge", "truth",
             "test_answer", "via")


def _case():
    return {"case_id": "k1", "finding": {"finding_id": "c:x"}, "rows": [{"accession": "A", "context_id": "c-1"}],
            "page": [{"cells": ["Acme", "S+450"]}], "tags": [{"concept": "x", "value_text": "0.005"}],
            "change": {"outcome": "fix", "lines": [dict(LINE, via=None)], "notes": "secret notes"},
            "gate_facts": {"changed_fields": [], "new_findings": [], "failed_gates": ["F5"]},
            "notes": "n", "reasoning": "r", "signature": {"needs_owner": True}, "attempts": 2, "truth": "right",
            "other_judge": "agree"}


def _absent(word, text):
    """word appears nowhere in text as a word of its own ("notes" inside the allowed page key "footnotes" does not count)."""
    return re.search(r"(?<![A-Za-z_])%s(?![A-Za-z_])" % re.escape(word), text) is None


def _read(out):
    return (out / "case.json").read_text(encoding="utf-8"), (out / "case.md").read_text(encoding="utf-8")


# --- the brief's three tests (verbatim but for the read_text encoding) ---------------------------------------------------------

def test_a_judge_folder_holds_only_allowed_fields(tmp_path):
    out = judge_case.build(_case(), tmp_path / "j", order=("change", "page", "tags", "finding", "rows", "gate_facts"))
    text = (out / "case.json").read_text(encoding="utf-8") + (out / "case.md").read_text(encoding="utf-8")
    for word in FORBIDDEN:
        assert word not in text, word
    names = [s["name"] for s in json.loads((out / "case.json").read_text(encoding="utf-8"))["sections"]]
    assert names == ["change", "page", "tags", "finding", "rows", "gate_facts"]


def test_the_no_page_variant_leaves_out_the_page_and_keeps_the_quote(tmp_path):
    out = judge_case.build(_case(), tmp_path / "j", order=("change", "tags", "finding", "rows", "gate_facts", "page"),
                           with_page=False)
    data = json.loads((out / "case.json").read_text(encoding="utf-8"))
    assert "page" not in [s["name"] for s in data["sections"]]
    assert "S+450" in json.dumps(data)   # the quote of the change stays


def test_an_order_outside_the_allow_list_is_refused(tmp_path):
    with pytest.raises(ValueError):
        judge_case.build(_case(), tmp_path / "j", order=("notes",))


# --- amendment 1: allow-list all the way down ----------------------------------------------------------------------------------

ORDER = ("finding", "rows", "page", "tags", "change", "gate_facts")


def _full_case():
    """Every section with every allowed key filled, and a forbidden word hidden at each nested level."""
    return {
        "case_id": "k2",
        "finding": {"finding_id": "c:x", "check": "chk", "cik": "0000000001", "report_date": "2026-03-31", "summary": "s",
                    "field": "spread", "reason_or_group": "g", "kind": "k", "attempts": 3},
        "rows": [{"accession": "A", "context_id": "c-1", "report_date": "2026-03-31", "cik": "0000000001", "spread": 0.045,
                  "issuer": "Acme", "fields_unresolved": ["pik_rate"], "truth": "wrong"}],
        "page": [{"accession": "A", "context_id": "c-1", "table_index": 2, "row_index": 40, "cells": ["Acme", "S+450"],
                  "headings": [{"row_index": 38, "text": "Software", "reasoning": "r"}],
                  "footnotes": [{"footnote_key": "f1", "label": "(1)", "text": "Non-accrual", "notes": "n"}],
                  "signature": "s"}],
        "tags": [{"accession": "A", "context_id": "c-1", "concept": "x", "value_text": "0.045", "value_numeric": 0.045,
                  "unit_id": "pure", "decimals": "INF", "displayed_text": "4.50%", "scale": "-2", "field": "spread",
                  "value_filed": "0.045", "printed_text": "S+450", "unit": "pure", "test_answer": "agree"}],
        "change": {"outcome": "fix",
                   "lines": [dict(LINE, via=0, notes="hidden notes",
                                  quote=dict(LINE["quote"], reasoning="hidden reasoning"))],
                   "rule_entries": [{"action": "a"}], "code_change": "c", "notes": "n", "attempts": 1},
        "gate_facts": {"changed_fields": [{"accession": "A", "context_id": "c-1", "report_date": "2026-03-31",
                                           "field": "spread",
                                           "before": {"value": "0.005", "value_num": 0.005, "value_date": None,
                                                      "status": "pass", "needs_owner": True},
                                           "after": {"value": "0.045", "value_num": 0.045, "value_date": None,
                                                     "status": "pass"},
                                           "other_judge": "agree"}],
                       "new_findings": ["c:y", {"failed_gates": ["F1"]}], "failed_gates": ["F5"]},
    }


def _close_case():
    case = _full_case()
    case["change"] = {"outcome": "close", "class": "as_filed",
                      "quote": {"accession": "A", "where": "footnote", "index": "f1", "text": "Non-accrual",
                                "reasoning": "hidden"},
                      "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True, "note": "my note",
                                     "truth": "x"}],
                      "lines": [dict(LINE)]}
    return case


def _sections(out):
    return {s["name"]: s["content"] for s in json.loads((out / "case.json").read_text(encoding="utf-8"))["sections"]}


def test_forbidden_words_hidden_as_nested_keys_do_not_reach_the_folder(tmp_path):
    out = judge_case.build(_full_case(), tmp_path / "j", order=ORDER)
    text = "".join(_read(out))
    for word in FORBIDDEN + ("rule_entries", "code_change", "hidden"):
        assert _absent(word, text), word
    s = _sections(out)
    assert s["finding"] == {"finding_id": "c:x", "check": "chk", "cik": "0000000001", "report_date": "2026-03-31",
                            "summary": "s", "field": "spread", "reason_or_group": "g", "kind": "k"}
    assert s["change"]["lines"] == [{"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "0.5",
                                     "new": "4.5", "quote": {"accession": "A", "where": "row", "index": "40",
                                                             "text": "S+450"}}]
    assert s["gate_facts"]["changed_fields"][0]["before"] == {"value": "0.005", "value_num": 0.005, "value_date": None,
                                                              "status": "pass"}
    assert s["gate_facts"]["new_findings"] == ["c:y"]
    assert s["page"][0]["headings"] == [{"row_index": 38, "text": "Software"}]
    assert s["page"][0]["footnotes"] == [{"footnote_key": "f1", "label": "(1)", "text": "Non-accrual"}]
    assert s["rows"][0]["spread"] == 0.045 and "truth" not in s["rows"][0]
    assert "test_answer" not in s["tags"][0] and s["tags"][0]["printed_text"] == "S+450"


def test_a_closure_shows_class_quote_and_rows_read_without_notes(tmp_path):
    out = judge_case.build(_close_case(), tmp_path / "j", order=ORDER)
    text = "".join(_read(out))
    for word in FORBIDDEN + ("note", "hidden"):
        assert _absent(word, text), word
    change = _sections(out)["change"]
    assert change == {"outcome": "close", "class": "as_filed",
                      "quote": {"accession": "A", "where": "footnote", "index": "f1", "text": "Non-accrual"},
                      "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True}]}


def test_a_closure_never_shows_fix_lines_and_a_fix_never_shows_closure_parts(tmp_path):
    case = _full_case()
    case["change"].update({"class": "as_filed", "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True}],
                           "quote": dict(LINE["quote"])})
    change = _sections(judge_case.build(case, tmp_path / "j", order=ORDER))["change"]
    assert set(change) == {"outcome", "lines"}


@pytest.mark.parametrize("outcome", ["check_misfires", "cannot_tell"])
def test_other_outcomes_show_the_outcome_only(tmp_path, outcome):
    case = _full_case()
    case["change"]["outcome"] = outcome
    assert _sections(judge_case.build(case, tmp_path / "j", order=ORDER))["change"] == {"outcome": outcome}


def test_change_from_package_flattens_a_fix_and_a_closure():
    fix = {"form_version": 1, "finding_id": "c:x", "outcome": "fix", "close": None, "notes": "secret",
           "fix": {"lines": [dict(LINE)], "rule_entries": [], "code_change": None}}
    assert judge_case.change_from_package(fix) == {"outcome": "fix", "lines": [dict(LINE)]}
    close = {"form_version": 1, "finding_id": "c:x", "outcome": "close", "fix": None, "notes": "secret",
             "close": {"class": "as_filed", "quote": dict(LINE["quote"]),
                       "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True, "note": "n"}]}}
    assert judge_case.change_from_package(close) == {"outcome": "close", **close["close"]}


def test_known_limit_words_inside_the_agents_quote_text_do_reach_the_judge(tmp_path):
    """Pinned limit: the allow-list stops keys, not words inside an allowed free-text value the agent wrote (the quote text, a
    fix line's new value). The gates and the run record are what bind those texts; this test shows the limit is real."""
    case = _full_case()
    case["change"]["lines"][0]["quote"]["text"] = "S+450; my reasoning: the other_judge said agree"
    text = "".join(_read(judge_case.build(case, tmp_path / "j", order=ORDER)))
    assert "my reasoning" in text and "other_judge" in text


def test_the_agents_free_text_is_named_in_the_docstring():
    doc = judge_case.__doc__
    assert "quote" in doc and "free text" in doc


def test_the_allow_list_is_stated_as_module_constants():
    assert judge_case.ALLOWED == ("finding", "rows", "page", "tags", "change", "gate_facts")
    assert "via" not in judge_case.LINE_KEYS and "note" not in judge_case.ROW_READ_KEYS
    assert "notes" not in judge_case.FIX_CHANGE_KEYS and "notes" not in judge_case.CLOSE_CHANGE_KEYS
    for name in ("FINDING_KEYS", "ROW_KEYS", "PAGE_KEYS", "HEADING_KEYS", "FOOTNOTE_KEYS", "TAG_KEYS", "QUOTE_KEYS",
                 "GATE_FACTS_KEYS", "CHANGED_FIELD_KEYS", "VALUE_KEYS"):
        keys = getattr(judge_case, name)
        assert isinstance(keys, tuple) and keys and all(isinstance(k, str) for k in keys)
        for word in FORBIDDEN + ("note", "evidence", "reason"):
            assert word not in keys, (name, word)


def test_finding_keys_match_the_agents_case_folder():
    text = (WAREHOUSE / "scripts" / "clearing" / "case_folder.py").read_text(encoding="utf-8")
    m = re.search(r"^FINDING_KEYS = \(([^)]*)\)", text, re.M)
    assert tuple(re.findall(r'"([^"]+)"', m.group(1))) == judge_case.FINDING_KEYS


def test_row_keys_cover_every_observation_field():
    """A field added to the observation must be added to ROW_KEYS, or the judge silently stops seeing it."""
    text = (WAREHOUSE / "macros" / "observation.sql").read_text(encoding="utf-8")
    body = text[text.index("macro observation_field_list"):]
    body = body[:body.index("endmacro")]
    fields = re.findall(r"'field': '([a-z_0-9]+)'", body)
    assert len(fields) > 20
    assert set(fields) <= set(judge_case.ROW_KEYS)


# --- amendment 2: one filter, two renderings -------------------------------------------------------------------------------------

def _md_sections(md):
    """Parses case.md back: the case id line, then per '## name' a fenced JSON block."""
    lines = md.split("\n")
    assert lines[0].startswith("# case ")
    case_id = lines[0][len("# case "):]
    sections = []
    for m in re.finditer(r"^## ([a-z_]+)\n```json\n(.*?)\n```\n", md, re.M | re.S):
        sections.append({"name": m.group(1), "content": json.loads(m.group(2))})
    rebuilt = "# case %s\n\n" % case_id + "".join("## %s\n```json\n%s\n```\n\n" % (s["name"], json.dumps(
        s["content"], indent=1, ensure_ascii=False)) for s in sections)
    return case_id, sections, rebuilt


@pytest.mark.parametrize("make", [_case, _full_case, _close_case])
def test_case_md_holds_exactly_the_content_of_case_json(tmp_path, make):
    out = judge_case.build(make(), tmp_path / "j", order=ORDER)
    data = json.loads((out / "case.json").read_text(encoding="utf-8"))
    md = (out / "case.md").read_text(encoding="utf-8")
    case_id, sections, rebuilt = _md_sections(md)
    assert case_id == data["case_id"] and sections == data["sections"]
    assert md.rstrip("\n") == rebuilt.rstrip("\n")   # nothing else is in case.md
    assert set(data) == {"case_id", "sections"}


def test_non_ascii_printed_text_is_kept_exactly(tmp_path):
    case = _full_case()
    case["page"][0]["cells"] = ["Soci\u00e9t\u00e9 G\u00e9n\u00e9rale", "S+450 \u2013 2030"]
    out = judge_case.build(case, tmp_path / "j", order=ORDER)
    assert _sections(out)["page"][0]["cells"] == case["page"][0]["cells"]
    assert "Soci\u00e9t\u00e9" in (out / "case.md").read_text(encoding="utf-8")


def test_the_answer_form(tmp_path):
    out = judge_case.build(_case(), tmp_path / "j", order=ORDER)
    assert json.loads((out / "answer_form.json").read_text(encoding="utf-8")) == {"answer": None, "cited_text": ""}
    assert sorted(p.name for p in out.iterdir()) == ["answer_form.json", "case.json", "case.md"]


def test_the_input_case_is_not_changed(tmp_path):
    case = _full_case()
    before = copy.deepcopy(case)
    judge_case.build(case, tmp_path / "j", order=ORDER)
    assert case == before


# --- order and sections ------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("order", [("change", "change"), ("change", "truth"), (), ("finding", "Rows")])
def test_a_bad_order_is_refused_and_nothing_is_written(tmp_path, order):
    with pytest.raises(ValueError):
        judge_case.build(_case(), tmp_path / "j", order=order)
    assert not (tmp_path / "j").exists()


def test_a_section_named_in_order_but_missing_from_the_case_is_refused(tmp_path):
    case = _case()
    del case["tags"]
    with pytest.raises(ValueError):
        judge_case.build(case, tmp_path / "j", order=ORDER)


def test_a_section_left_out_of_order_is_not_shown(tmp_path):
    out = judge_case.build(_case(), tmp_path / "j", order=("change", "finding"))
    assert list(_sections(out)) == ["change", "finding"]


# --- amendment 3: where a folder may be written --------------------------------------------------------------------------------

def test_an_out_dir_inside_the_repository_is_refused():
    target = WAREHOUSE / "target" / "scratch" / "judge_case_never_written"
    with pytest.raises(ValueError):
        judge_case.build(_case(), target, order=ORDER)
    assert not target.exists()


@pytest.mark.skipif(os.name != "nt", reason="paths are case-insensitive on Windows only")
def test_an_out_dir_inside_the_repository_in_other_case_is_refused():
    target = Path(str(WAREHOUSE).upper()) / "target" / "scratch" / "judge_case_never_written"
    with pytest.raises(ValueError):
        judge_case.build(_case(), target, order=ORDER)
    assert not target.exists()


def test_an_existing_non_empty_out_dir_is_refused(tmp_path):
    out = tmp_path / "j"
    out.mkdir()
    (out / "case.json").write_text("{}", encoding="utf-8")
    with pytest.raises(ValueError):
        judge_case.build(_case(), out, order=ORDER)
    assert (out / "case.json").read_text(encoding="utf-8") == "{}"


def test_an_existing_empty_out_dir_is_used(tmp_path):
    out = tmp_path / "j"
    out.mkdir()
    assert judge_case.build(_case(), out, order=ORDER) == out
