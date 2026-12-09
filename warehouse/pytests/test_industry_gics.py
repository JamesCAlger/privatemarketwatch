"""Text slice I task I5: the loader's industry_gics rule kind (loader version 17), the GICS seed and its generator, the drafted
rule file and the drafting script's gate.

An industry_gics rule maps one fund's printed industry text (by page key) between two dates to a GICS sector and industry
group, and to a sub-industry only where the text names one. The loader refuses unknown or missing keys, a key that is not a
page key, empty names, an unknown draft_source, a missing valid_from, and two rules of one fund and key in force at once. The
drafting script drafts a row only from production's label cache through a deterministic gate (function gate); a text the cache
does not hold, or whose cache row fails the gate, gets no row. How a position is mapped through the rules is tested in dbt (unit
test int_industry_gics_cases).
"""
import json
import subprocess
import sys
from pathlib import Path

import pytest

from readings_loader import LOADER_VERSION, LoadError
from readings_loader.wrappers import flatten

WAREHOUSE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(WAREHOUSE / "scripts" / "text"))

import i5_draft_gics_rules as draft  # noqa: E402

CIK = "0000000001"


def _gics(valid_from="2023-03-31", valid_to="", **param):
    p = {"industry_key": "software", "industry_printed": "Software", "gics_sector": "Information Technology",
         "gics_industry_group": "Software & Services", "gics_sub_industry": "", "draft_source": "label_cache_alias",
         "note": ""}
    p.update(param)
    out = {"target": "industry_gics", "action": "industry_gics", "evidence": "made up", "parameter": p}
    if valid_from:
        out["valid_from"] = valid_from
    if valid_to:
        out["valid_to"] = valid_to
    return out


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})[0]


def _with(rule, **changes):
    out = json.loads(json.dumps(rule))
    out["parameter"].update(changes)
    return out


def _without(rule, key):
    out = json.loads(json.dumps(rule))
    del out["parameter"][key]
    return out


def test_the_loader_version_is_17():
    assert LOADER_VERSION == "17"


@pytest.mark.parametrize("rule", [
    _gics(),
    _gics(industry_key="applicationsoftware", industry_printed="Application Software",
          gics_sub_industry="Application Software", draft_source="label_cache_exact"),
    _gics(draft_source="label_cache_llm_casefold", valid_to="2025-09-30"),
])
def test_the_kind_loads_with_canonical_parameter_and_stated_dates(rule):
    rows = _load(rule)
    assert len(rows) == 1
    assert rows[0]["target"] == rows[0]["action"] == "industry_gics"
    assert rows[0]["validity_basis"] == "stated"
    assert rows[0]["parameter"] == json.dumps(json.loads(rows[0]["parameter"]), sort_keys=True, separators=(",", ":"))


@pytest.mark.parametrize("bad", [
    _with(_gics(), extra=1),                                       # an extra key
    _without(_gics(), "gics_sub_industry"),                        # a missing key ("" is required for none)
    _without(_gics(), "draft_source"),
    _with(_gics(), industry_key="Software"),                       # not a page key (case)
    _with(_gics(), industry_key="software services"),              # not a page key (space)
    _with(_gics(), industry_printed=""),                           # no printed spelling
    _with(_gics(), gics_sector=""),                                # no sector
    _with(_gics(), gics_industry_group=" Software & Services"),    # outer space
    _with(_gics(), gics_sub_industry=" "),                         # a blank sub-industry is not ""
    _with(_gics(), draft_source="owner_knowledge"),                # not a draft source
    _with(_gics(), draft_source="label_cache_model"),              # not a cache source
    _gics(valid_from=""),                                          # no valid_from
    _gics(valid_from="2025-03-31", valid_to="2024-12-31"),         # ends before it starts
    dict(_gics(), label="x"),                                      # a selector
    {**_gics(), "action": "industry_heading"},                     # action and target differ
    {**_gics(), "parameter": "{not json"},                         # not an object
])
def test_refusals(bad):
    with pytest.raises(LoadError):
        _load(bad)


@pytest.mark.parametrize("pair", [
    (_gics(), _gics(gics_sector="Industrials", gics_industry_group="Capital Goods")),   # two open rules of one text
    (_gics(valid_to="2024-12-31"), _gics(valid_from="2024-12-31")),                     # one shared quarter
])
def test_two_rules_of_one_text_in_force_at_once_are_refused(pair):
    with pytest.raises(LoadError):
        _load(*pair)


def test_rules_of_other_texts_or_dates_load():
    rows = _load(_gics(valid_to="2024-09-30"), _gics(valid_from="2024-12-31", gics_sector="Industrials",
                                                     gics_industry_group="Capital Goods"),
                 _gics(industry_key="retail", industry_printed="Retail"))
    assert len(rows) == 3


def test_the_gics_seed_is_generated_from_the_reference_file():
    result = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / "make_gics_seed.py"), "--check"],
                            cwd=WAREHOUSE, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def test_the_seed_script_refuses_a_child_with_two_parents():
    import make_gics_seed as seed
    good = {"A": {"sector": "S", "industry_group": "G", "industry": "I"},
            "B": {"sector": "S", "industry_group": "G", "industry": "I"}}
    assert len(seed.rows_from(good)) == 2
    with pytest.raises(ValueError):
        seed.rows_from({**good, "C": {"sector": "S", "industry_group": "G2", "industry": "I"}})   # industry under two groups
    with pytest.raises(ValueError):
        seed.rows_from({**good, "C": {"sector": "S2", "industry_group": "G", "industry": "I2"}})  # group under two sectors
    with pytest.raises(ValueError):
        seed.rows_from({"A": {"sector": "S", "industry_group": "G"}})                             # no industry


def test_the_drafted_rule_file_and_the_wrappers_agree():
    rules = json.loads((WAREHOUSE / "scripts" / "text" / "industry_gics_rules.json").read_text(encoding="utf-8"))
    assert rules and {r["kind"] for r in rules} == {"industry_gics"}
    from_file = sorted((r["cik"], json.dumps(r["parameter"], sort_keys=True), r["valid_from"], r["valid_to"]) for r in rules)
    from_wrappers = []
    for path in sorted((WAREHOUSE / "wrappers").glob("[0-9]*.json")):
        for e in json.loads(path.read_text(encoding="utf-8")).get("reading_rules", []):
            if e.get("target") == "industry_gics":
                # an owner-accepted row says so in its evidence; every other row was drafted by the script
                owner = e["parameter"]["draft_source"] == "owner_accepted"
                assert ("accepted by the owner" if owner else "Drafted by scripts/text/i5_draft_gics_rules.py") in e["evidence"]
                assert owner == ("Drafted by" not in e["evidence"])
                from_wrappers.append((path.stem, json.dumps(e["parameter"], sort_keys=True), e.get("valid_from", ""),
                                      e.get("valid_to", "")))
    assert from_file == sorted(from_wrappers)


def test_every_drafted_row_passes_the_gate_again():
    # the rule file holds no row the gate would not draft from the cache (no hand-written mapping); skipped where the cache
    # (production's data/output, not tracked) is absent
    if not Path(draft.CACHE).exists():
        pytest.skip("production's label cache is not on this machine")
    by_sub, names = draft.read_hierarchy()
    cache = draft.read_cache()
    for r in json.loads((WAREHOUSE / "scripts" / "text" / "industry_gics_rules.json").read_text(encoding="utf-8")):
        p = r["parameter"]
        assert p["industry_key"] == draft.page_key(p["industry_printed"])
        if p["draft_source"] == "owner_accepted":
            # not drafted: proposed by an agent and accepted by the owner. Only the GICS list is checked here: the pair exists, the
            # text names no sub-industry, the note says who accepted it, and the script would not have drafted the row itself
            assert (p["gics_sector"], p["gics_industry_group"]) in {(r["sector"], r["industry_group"]) for r in by_sub.values()}
            assert p["gics_sub_industry"] == "" and "accepted by the owner" in p["note"]
            assert draft.named_gics(p["industry_printed"], by_sub, names)[0] is None
            continue
        if p["draft_source"] == "gics_name":   # the GICS name rule reads the list only, never the cache
            proposal, reason = draft.named_gics(p["industry_printed"], by_sub, names)
        else:
            proposal, reason = draft.gate(p["industry_printed"], cache, by_sub, names)
        assert reason == "drafted", (r["cik"], p["industry_printed"], reason)
        assert {k: proposal[k] for k in ("gics_sector", "gics_industry_group", "gics_sub_industry", "draft_source")} == \
            {k: p[k] for k in ("gics_sector", "gics_industry_group", "gics_sub_industry", "draft_source")}
        assert p["industry_key"] == draft.page_key(p["industry_printed"])


# The gate, on the real GICS list (seeds/gics_hierarchy.csv) and a made-up cache.
@pytest.fixture(scope="module")
def gics():
    return draft.read_hierarchy()


CACHE = {
    "Software": ("Application Software", "alias"),
    "Application Software": ("Application Software", "exact"),
    "Insurance Services": ("Other", "llm"),
    "Total Investments": ("Other", "aggregate"),
    "Widgets": ("Widget Makers", "llm"),
    "Household Durables": ("Food Retail", "llm"),
    "Media": ("Movies & Entertainment", "alias"),
    "Software & Services": ("Application Software", "alias"),
    "Gizmos": ("Application Software", "guess"),
    "software and services": ("Application Software", "alias"),
    "consumer products": ("Consumer Electronics", "llm"),
    "Consumer Products": ("Other", "llm"),
    "health care": ("Pharmaceuticals", "alias"),
    "Health Care": ("Health Care Facilities", "fuzzy"),
}


@pytest.mark.parametrize("text, expected", [
    # a text naming an industry, not a sub-industry: sector and group, no sub-industry
    ("Software", ("Information Technology", "Software & Services", "", "label_cache_alias")),
    # a text that names the sub-industry keeps it
    ("Application Software", ("Information Technology", "Software & Services", "Application Software", "label_cache_exact")),
    # 'Software & Services' names the group, not the sub-industry the cache holds: no sub-industry (false positive guard)
    ("Software & Services", ("Information Technology", "Software & Services", "", "label_cache_alias")),
    # 'Media' names the industry Media; the cache row is in Entertainment, the same group and sector: passes
    ("Media", ("Communication Services", "Media & Entertainment", "", "label_cache_alias")),
    # no exact row: the case-folded row, marked
    ("Software and Services", ("Information Technology", "Software & Services", "", "label_cache_alias_casefold")),
    ("SOFTWARE AND SERVICES", ("Information Technology", "Software & Services", "", "label_cache_alias_casefold")),
])
def test_the_gate_drafts(gics, text, expected):
    proposal, reason = draft.gate(text, CACHE, *gics)
    assert reason == "drafted"
    assert (proposal["gics_sector"], proposal["gics_industry_group"], proposal["gics_sub_industry"],
            proposal["draft_source"]) == expected


@pytest.mark.parametrize("text, reason", [
    ("Aerospace", "not_in_cache"),                     # the cache does not hold it: no row, whatever it means
    ("Insurance Services", "cache_other"),             # the cache holds it as Other
    ("Total Investments", "cache_other"),              # an aggregate label
    ("Widgets", "cache_not_gics"),                     # a name not in the GICS list
    ("Gizmos", "cache_source_unknown"),                # a cache source the gate does not know
    ("Household Durables", "text_names_other_gics"),   # the text names a GICS industry the cache row contradicts
    ("CONSUMER PRODUCTS", "cache_other"),              # case-folded rows: one says Other, so no row
    ("HEALTH CARE", "cache_rows_disagree"),            # case-folded rows in two industry groups of the sector it names
])
def test_the_gate_refuses(gics, text, reason):
    assert draft.gate(text, CACHE, *gics) == (None, reason)


def test_the_exact_row_wins_over_case_folded_rows(gics):
    # 'Health Care' has its own row (fuzzy); the lower case row is not consulted
    proposal, reason = draft.gate("Health Care", CACHE, *gics)
    assert reason == "drafted" and proposal["draft_source"] == "label_cache_fuzzy"


@pytest.mark.parametrize("text, expected", [
    # an industry name the cache holds with a contradicting row ("Household Durables" -> Food Retail): the name wins
    ("Household Durables", ("Consumer Discretionary", "Consumer Durables & Apparel", "")),
    # an industry group name spelled with "and"
    ("Consumer Durables and Apparel", ("Consumer Discretionary", "Consumer Durables & Apparel", "")),
    # a sub-industry name keeps the sub-industry
    ("Application Software", ("Information Technology", "Software & Services", "Application Software")),
])
def test_the_gics_name_rule_drafts(gics, text, expected):
    proposal, reason = draft.named_gics(text, *gics)
    assert reason == "drafted" and proposal["draft_source"] == "gics_name"
    assert (proposal["gics_sector"], proposal["gics_industry_group"], proposal["gics_sub_industry"]) == expected
    # draft_key takes the name rule before the cache, whatever the cache holds
    drafted, _ = draft.draft_key([(text, 3)], CACHE, *gics)
    assert drafted["draft_source"] == "gics_name" and drafted["printed"] == text


@pytest.mark.parametrize("text, reason", [
    # false positive guards: a near-name is not a name. The ICB sector "Construction and Materials" is not the GICS industry
    # "Construction Materials"; "Insurance Services" is not "Insurance"
    ("Construction and Materials", "not_a_gics_name"),
    ("Insurance Services", "not_a_gics_name"),
    ("Widgets", "not_a_gics_name"),
    # a sector name sits over several industry groups: the text names no group, so no row
    ("Financials", "gics_name_several_groups"),
])
def test_the_gics_name_rule_refuses(gics, text, reason):
    assert draft.named_gics(text, *gics) == (None, reason)


def test_a_text_that_is_no_gics_name_still_goes_through_the_cache(gics):
    proposal, reason = draft.draft_key([("Software and Services", 4)], CACHE, *gics)
    # "Software and Services" IS the group name Software & Services ('&' read as 'and'): the name rule takes it
    assert reason == "drafted" and proposal["draft_source"] == "gics_name"
    proposal, reason = draft.draft_key([("Gizmos", 4)], CACHE, *gics)
    assert (proposal, reason) == (None, "cache_source_unknown")


def test_spellings_of_one_key_must_agree(gics):
    cache = {"Retail": ("Food Retail", "alias"), "RETAIL": ("Apparel Retail", "alias")}
    assert draft.draft_key([("Retail", 5), ("RETAIL", 2)], cache, *gics) == (None, "spellings_disagree")
    proposal, reason = draft.draft_key([("Retail", 5), ("Retail ", 1)], {"Retail": ("Food Retail", "alias")}, *gics)
    assert reason == "drafted" and proposal["gics_sector"] == "Consumer Staples"


def test_one_failing_spelling_refuses_the_key(gics):
    # I5 review B3: 'Retail' passes, 'RETAIL' is held as Other: the key is refused (it was drafted from 'Retail' before)
    cache = {"Retail": ("Food Retail", "alias"), "RETAIL": ("Other", "llm")}
    assert draft.draft_key([("Retail", 5), ("RETAIL", 2)], cache, *gics) == (None, "cache_other")
    # the failing spelling first or last makes no difference
    assert draft.draft_key([("RETAIL", 9), ("Retail", 5)], cache, *gics) == (None, "cache_other")
    # false positive guard: a spelling the cache does not hold is not a failure
    proposal, reason = draft.draft_key([("Retail", 5), ("Retail (continued)", 3)], {"Retail": ("Food Retail", "alias")}, *gics)
    assert reason == "drafted"


def test_industry_printed_is_the_drafted_spelling(gics):
    # I5 review B3: the spelling with most positions ("Retail (continued)", 9) is not in the cache, not even case-folded; the row
    # is drafted from "Retail" and names it as industry_printed (the two spellings share the page key retail)
    proposal, reason = draft.draft_key([("Retail (continued)", 9), ("Retail", 5)], {"Retail": ("Food Retail", "alias")}, *gics)
    assert reason == "drafted" and proposal["printed"] == "Retail"
    row = draft.rule_row(CIK, "2023-03-31", proposal)
    assert row["parameter"]["industry_printed"] == "Retail" and row["parameter"]["industry_key"] == "retail"


@pytest.mark.parametrize("text, key", [
    ("Software", "software"), ("Software (continued)", "software"), ("SOFTWARE  (Continued)", "software"),
    ("Health Care (a)", "healthcare"), ("Software & Services", "software&services"),
])
def test_page_key_is_the_macros(text, key):
    assert draft.page_key(text) == key
