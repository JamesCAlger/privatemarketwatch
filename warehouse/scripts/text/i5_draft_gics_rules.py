"""Text slice I task I5: draft industry_gics rule rows from production's label cache, through a deterministic gate.

Usage (from warehouse/, after a build that made int_industry_read, when no dbt process runs):
  .venv\\Scripts\\python.exe scripts\\text\\i5_draft_gics_rules.py target\\warehouse.duckdb
then scripts\\text\\industry_rules_to_wrappers.py (writes the rows into the wrapper copies) and .\\load_readings.ps1.

Reads, all read only:
  - the database: per fund, each distinct industry_filled of int_industry_read with its positions and first report date
    (scripts/text/q_i5_2_draft_texts.sql; at most MAX_TEXTS rows, 120-second timeout);
  - production's label cache, data/output/gics_label_cache.csv (raw_label, gics_sub_industry, source), the cache
    pipeline/gics_mapping.py writes and pipeline/unified_holdings.py printed_industry_gics reads. Looked up on the exact text
    first, as production does; where the cache has no row for the exact text, on the text case-folded (function cache_rows).
    The case-folded step is ours, not production's: the cache holds most labels lower case ('software and services', written
    by production's run over tagged member names), and production reaches the alias-table rows among them through its alias
    table (keyed lower case), the llm and fuzzy rows not at all. draft_source then ends in _casefold, so the owner sees it.
    The code (alias table, fuzzy match, model call) is not imported or run;
  - the GICS list, seeds/gics_hierarchy.csv (scripts/text/make_gics_seed.py).
Writes only scripts/text/industry_gics_rules.json (canonical form of industry_rules_to_wrappers.py). No network, no model.

One row per fund and text key (macro page_heading_key: case, white space, '(continued)' and short bracketed marks do not
count), drafted only when the gate passes for the cache row of a printed spelling of the text (function gate):
  1. the cache holds the text (exact, else case-folded: then every case-folded row must pass and give one result), with a
     GICS sub-industry ('Other' and source 'aggregate' are no mapping) and a source of alias, exact, fuzzy or llm
     (draft_source label_cache_<source>, with _casefold appended for a case-folded match);
  2. that sub-industry is in the GICS list; sector and industry group are its parents there, so the sector is the parent of
     the group and the group of the sub-industry by construction;
  3. sub-industry only where the text itself names one: the text's name key equals the sub-industry's name key (function
     name_key: lower case, '&' read as 'and', every character that is not a letter or digit removed). "Software" names the
     GICS industry Software, not the sub-industry Application Software, so its row has no sub-industry;
  4. where the text names a GICS name (its name key equals the key of a sub-industry, industry, industry group or sector
     name), the draft may not contradict it: a named sub-industry must be the cache's sub-industry, and a named industry,
     industry group or sector must sit under the drafted industry group and sector (for a sector: be the drafted sector).
     "Media" names the industry Media (group Media & Entertainment); a cache row in Movies & Entertainment (industry
     Entertainment, same group) passes, with no sub-industry;
  5. every spelling of one key that the cache holds passes the gate, and they give one result (else no row); a spelling the
     cache does not hold is left out, and industry_printed is the drafted spelling.
A text that fails is NOT drafted: it stays unmapped for the owner (docs/i5_industry_gics.csv). No mapping is written from
anyone's knowledge of GICS. The fund's other texts are unchanged: a fund and key that already has a row in the rule file
(drafted earlier, or changed by the owner) keeps its row byte for byte; only keys with no row are drafted. valid_from is the
first report date of the text in the fund, valid_to open.
"""
import csv
import json
import os
import re
import sys
import threading

import duckdb

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

from industry_rules_to_wrappers import GICS_RULES_PATH, canonical, canonical_file, read_rules  # noqa: E402

CACHE = os.path.join(os.path.dirname(WAREHOUSE), "data", "output", "gics_label_cache.csv")
SEED = os.path.join(WAREHOUSE, "seeds", "gics_hierarchy.csv")
SQL = os.path.join(HERE, "q_i5_2_draft_texts.sql")
MAX_TEXTS = 5000
CACHE_SOURCES = ("alias", "exact", "fuzzy", "llm")
LEVELS = ("sub_industry", "industry", "industry_group", "sector")


def page_key(text):
    """Python copy of macro page_heading_key (macros/page_text.sql); dbt test industry_rule_key_matches_printed compares the
    two on every rule."""
    key = re.sub(r"\(?\s*continued\s*\)?", "", text.lower())
    key = re.sub(r"\(\s*[a-z0-9]{1,3}\s*\)", "", key)
    return re.sub(r"[\s ]", "", key)


def name_key(text):
    """A text and a GICS name compared: lower case, '&' read as 'and', every character not a letter or digit removed."""
    return re.sub(r"[^a-z0-9]", "", text.lower().replace("&", " and "))


def read_hierarchy(path=SEED):
    """{sub_industry: {sub_industry, industry, industry_group, sector}} and, per level, {name_key: name}."""
    with open(path, encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    by_sub = {r["sub_industry"]: r for r in rows}
    names = {level: {name_key(r[level]): r[level] for r in rows} for level in LEVELS}
    return by_sub, names


def read_cache(path=CACHE):
    """{raw_label: (gics_sub_industry, source)}; a later row of one label wins, as in production's _load_cache."""
    with open(path, encoding="utf-8", newline="") as f:
        return {r["raw_label"]: (r["gics_sub_industry"], r["source"]) for r in csv.DictReader(f) if r["raw_label"]}


def cache_rows(text, cache):
    """(rows, case_folded): the cache row of the exact text; else every cache row whose label equals the text case-folded."""
    if text in cache:
        return [(text, *cache[text])], False
    folded = text.lower()
    return sorted((label, *value) for label, value in cache.items() if label.lower() == folded), True


def gate(text, cache, by_sub, names):
    """(proposal, reason) for one printed spelling. proposal is {gics_sector, gics_industry_group, gics_sub_industry,
    draft_source, cached} or None; reason is 'drafted' or why not. Every case-folded row must pass and give one result."""
    rows, case_folded = cache_rows(text, cache)
    if not rows:
        return None, "not_in_cache"
    results = [gate_row(text, sub, source, by_sub, names) for _, sub, source in rows]
    failed = [reason for proposal, reason in results if proposal is None]
    if failed:
        return None, failed[0]
    if len({(p["gics_sector"], p["gics_industry_group"], p["gics_sub_industry"]) for p, _ in results}) > 1:
        return None, "cache_rows_disagree"
    proposal = results[0][0]
    proposal["cached"] = "; ".join(f"'{label}' -> '{sub}' ({source})" for label, sub, source in rows)
    if case_folded:
        proposal["draft_source"] += "_casefold"
    return proposal, "drafted"


def gate_row(text, sub, source, by_sub, names):
    """(proposal, reason) for one printed spelling and one cache row (sub-industry, source)."""
    if sub == "Other" or source == "aggregate":
        return None, "cache_other"
    if source not in CACHE_SOURCES:
        return None, "cache_source_unknown"
    if sub not in by_sub:
        return None, "cache_not_gics"
    chain = by_sub[sub]
    key = name_key(text)
    named_sub = names["sub_industry"].get(key)
    if named_sub is not None and named_sub != sub:
        return None, "text_names_other_gics"
    for level in ("industry", "industry_group", "sector"):
        named = names[level].get(key)
        if named is None:
            continue
        # the named name's industry group and sector in the GICS list (the two levels a rule always stores) must be the drafted
        # ones: "Media" (an industry under Media & Entertainment) passes with a cache row in Entertainment, same group
        row = next(r for r in by_sub.values() if r[level] == named)
        if row["sector"] != chain["sector"] or (level != "sector" and row["industry_group"] != chain["industry_group"]):
            return None, "text_names_other_gics"
    return {
        "gics_sector": chain["sector"],
        "gics_industry_group": chain["industry_group"],
        "gics_sub_industry": sub if key == name_key(sub) else "",
        "draft_source": "label_cache_" + source,
    }, "drafted"


def draft_key(spellings, cache, by_sub, names):
    """(proposal, reason) for one fund and text key. spellings: [(text, positions)], most positions first. Rule 5: every
    spelling the cache holds must pass the gate and all must give one result; a spelling the cache does not hold is left out.
    One failing spelling refuses the key (I5 review B3: it was dropped silently before). proposal['printed'] is the spelling
    the row was drafted from (the one with most positions among those that passed), so industry_printed is a spelling the
    cache holds."""
    results = [(text, *gate(text, cache, by_sub, names)) for text, _ in spellings]
    failed = [reason for _, p, reason in results if p is None and reason != "not_in_cache"]
    if failed:
        return None, failed[0]
    drafted = [(text, p) for text, p, _ in results if p is not None]
    if not drafted:
        return None, "not_in_cache"
    chains = {(p["gics_sector"], p["gics_industry_group"], p["gics_sub_industry"]) for _, p in drafted}
    if len(chains) > 1:
        return None, "spellings_disagree"
    text, proposal = drafted[0]
    return dict(proposal, printed=text), "drafted"


def rule_row(cik, first_report_date, proposal):
    printed = proposal["printed"]
    kept = "kept: the text names it" if proposal["gics_sub_industry"] else "not kept: the text does not name it"
    note = f"Cache: {proposal['cached']}; sub-industry {kept}."
    return {"cik": cik, "kind": "industry_gics", "valid_from": first_report_date, "valid_to": "", "parameter": {
        "industry_key": page_key(printed), "industry_printed": printed,
        "gics_sector": proposal["gics_sector"], "gics_industry_group": proposal["gics_industry_group"],
        "gics_sub_industry": proposal["gics_sub_industry"], "draft_source": proposal["draft_source"], "note": note}}


def read_texts(db_path):
    con = duckdb.connect(db_path, read_only=True)
    timer = threading.Timer(120, con.interrupt)
    timer.start()
    try:
        with open(SQL, encoding="utf-8") as f:
            rows = con.execute(f.read()).fetchmany(MAX_TEXTS + 1)
    finally:
        timer.cancel()
        con.close()
    if len(rows) > MAX_TEXTS:
        raise SystemExit(f"more than {MAX_TEXTS} texts: nothing written")
    return rows


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: i5_draft_gics_rules.py <database.duckdb>")
    by_sub, names = read_hierarchy()
    cache = read_cache()
    groups = {}
    for cik, text, positions, first in read_texts(os.path.abspath(sys.argv[1])):
        g = groups.setdefault((cik, page_key(text)), {"spellings": [], "first": first})
        g["spellings"].append((text, positions))
        g["first"] = min(g["first"], first)
    _, existing = read_rules(GICS_RULES_PATH)
    have = {(r["cik"], r["parameter"]["industry_key"]) for r in existing}
    rules = list(existing)
    counts = {}
    for (cik, key), g in sorted(groups.items()):
        spellings = sorted(g["spellings"], key=lambda s: (-s[1], s[0]))
        if (cik, key) in have:
            outcome = "kept"
        else:
            proposal, outcome = draft_key(spellings, cache, by_sub, names)
            if proposal is not None:
                rules.append(rule_row(cik, g["first"], proposal))
        counts.setdefault(cik, {}).setdefault(outcome, [0, 0])
        counts[cik][outcome][0] += 1
        counts[cik][outcome][1] += sum(n for _, n in spellings)
    # the fund's other texts are unchanged: every row that was in the file is in the output as it was
    out = {canonical(r) for r in rules}
    assert all(canonical(r) in out for r in existing)
    with open(GICS_RULES_PATH, "w", encoding="utf-8", newline="") as f:
        f.write(canonical_file(rules))
    for cik in sorted(counts):
        print(cik, " ".join(f"{k} {v[0]} texts {v[1]} positions" for k, v in sorted(counts[cik].items())))
    print("wrote", len(rules), "rows to", GICS_RULES_PATH)


if __name__ == "__main__":
    main()
