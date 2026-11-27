"""Writes the label_split rules (text slice L task L2) into each fund's wrapper copy.

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\label_split_rules_to_wrappers.py [--check]

A label_split rule says how one fund's identifier labels are cut into parts in one format between two dates (see
readings_loader/wrappers.py, `_label_split`, for the fields). The rules are the patterns the wrappers already held
(`staging.hierarchy_extract`, `dispatch.issuer_name_strip_re`, `dispatch.instrument_description_strip_re`, production's
generic ' - ' and pipe splits) restated for DuckDB (RE2: no look-around) and with named parts. They are not applied
here: task L3 applies them.

This script replaces every `reading_rules` entry whose target is `label_split` and keeps every other entry where it is
(accepted_rules_to_wrappers.py does the same for rate_text and keeps these). Output is deterministic; --check writes
nothing and exits 1 if a wrapper would change. The wrapper's own escaping and line endings are kept. Each entry is run
through the loader's own checks (dates, groups, examples) before anything is written.

Pattern conventions: matched in FULL against the whole label, case ignored; named groups are the parts, in order; the
row number a filer adds to make a member unique ("Kaseya, Inc. 2") is consumed by an unnamed group, because
int_label locates it (and holds the ones that belong to a name); an affiliation phrase after the instrument is the
part affiliation_marker. Text the rule cannot cut further is the part `head` (Apollo: industry, brand and issuer).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, WAREHOUSE)

from readings_loader.wrappers import flatten  # noqa: E402

WRAPPERS = os.path.join(WAREHOUSE, "wrappers")
CIKS = ["0001287750", "0001803498", "0001812554", "0001837532", "0001838126"]
ARES, BCRED, BLUE_OWL, APOLLO, HPS = CIKS[0], CIKS[1], CIKS[2], CIKS[3], CIKS[4]

# The affiliation phrase: the same spellings as seeds/label_part_pattern.csv (part affiliation), without its pipe.
AFF = (r"(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?"
       r"|(?:non-|no-)?affiliated (?:issuer|user))")
ROW = r"(?:\s+\d{1,2})?"                          # a trailing row number, consumed, not a part (int_label locates it)
TRAILING_AFF = rf"(?:\s*\|\s*(?P<affiliation_marker>{AFF}))?"
LEADING_AFF = rf"(?:{AFF}\s+)?"                    # Blue Owl 2026-06-30: the phrase before the instrument, consumed

# Ares' instrument words (staging.hierarchy_condition_extra of its wrapper), the tail after the last comma must hold one
ARES_WORDS = (r"loan|notes?|units?|stock|shares?|interests?|warrants?|equity|certificates?|bonds?|debentures?"
              r"|membership|preferred|common|partnership|participation rights")
# Blue Owl's instrument starters (dispatch.issuer_name_strip_re of its wrapper). Two widened by the data: "senior" for
# "Senior convertible notes" and "unsecured" for "Unsecured facility" (the wrapper listed "unsecured notes" only), and
# "series x preferred" allows two spaces ("Series A  Preferred Stock" is a filed label).
BLUE_OWL_STARTERS = (r"firs?t?[\s-]lien|second[\s-]lien|senior|unsecured|subordinated|perpetual preferred|preferred"
                     r"|series\s+[a-z0-9-]+\s+(?:convertible\s+)?(?:preferred|common)|class\s+[a-z0-9-]+|common"
                     r"|lp interest|l\.p\. interest|llc interest|limited partner interest|specialty finance|warrants?"
                     r"|partnership units|extended series\s+[a-z0-9-]+\s+warrants")
# Apollo's lien phrases (staging.hierarchy_instrument_re of its wrapper), the spellings it lists ("Frist" is a typo
# the filer made)
APOLLO_LIEN = (r"(?:First|Frist|Second)\s+Li(?:en|ne)\s+Secured\s+Debt|Unsecured\s+Debt|Subordinated\s+Debt"
               r"|Secured\s+Debt|Common\s+Equity|Preferred\s+Equity|First\s+Lien")

PIPE_PATTERN = rf"(?i)(?P<issuer>[^|]+?)\s*\|\s*{LEADING_AFF}(?P<instrument_text>[^|]+?){ROW}{TRAILING_AFF}{ROW}"
WHOLE_OR_DASH = (rf"(?i)(?P<issuer>[^|]+?)(?:\s+-\s+(?P<instrument_text>[^|]+?))?{ROW}{TRAILING_AFF}{ROW}")

SRC = "docs/baseline_text_label_inputs_2026-11-26.md section 3 and docs/baseline_text_label_2026-11-27.md section 2"
NOT_PROVEN = ("Not accepted by a check: grade untested. That it fits the label does not show that the cut is in the "
              "right place; no page was read by a person.")


def rule(fmt, valid_from, valid_to, pattern, parts, separators, match, no_match, evidence):
    out = {"target": "label_split", "action": "label_split",
           "parameter": {"pattern": pattern, "parts": parts, "separators": separators, "format": fmt,
                         "source_grade": "untested"},
           "valid_from": valid_from}
    if valid_to:
        out["valid_to"] = valid_to
    out["evidence"] = evidence + " " + NOT_PROVEN
    out["label_examples_match"] = match
    out["label_examples_no_match"] = no_match
    return out


RULES = {
    ARES: [
        rule("comma", "2022-09-30", "",
             rf"(?i)(?P<issuer>.+?),\s*(?P<instrument_text>[^,|]*(?:{ARES_WORDS})[^,|]*?){ROW}",
             ["issuer", "instrument_text"], [","],
             ["Centric Brands LLC and Centric Brands GP LLC, First lien senior secured loan",
              "ACAS Equity Holdings Corporation, Common stock",
              "AHR Funding Holdings, Inc. and AHR Parent Holdings, LP, Series A preferred shares",
              "Rawlings Sporting Goods Company, Inc. and SEP Diamond Fund, L.P., First lien senior secured revolving loan",
              "Nordic Ferry Infrastructure AS, Senior subordinated loan 2"],
             ["ACAS Equity Holdings Corporation | Common stock | Affiliated Issuer",
              "Opal Fuels Intermediate HoldCo LLC, and Opal Fuels Inc.",
              "Doxim Inc. First lien senior secured loan",
              "Acme Holdings, LLC"],
             f"Ares' comma format: the issuer is the text before the last comma, the instrument the text after it, which "
             f"must hold an instrument word (its wrapper's staging.hierarchy_extract, restated; {SRC}). First quarter "
             f"2022-09-30. The format still occurs in the latest quarter (2026-09-30, 35 labels), so the rule has no end "
             f"date; the brief's 'to 2026-03-31' is not what the data shows (q_l2_rule_fit.sql)."),
        rule("pipe", "2026-03-31", "", PIPE_PATTERN, ["issuer", "instrument_text", "affiliation_marker"], ["|"],
             ["Vista Higher Learning, LLC | First lien senior secured loan 3",
              "ACAS Equity Holdings Corporation | Common stock",
              "ACAS Equity Holdings Corporation | Common stock | Affiliated Issuer",
              "Adonis Acquisition Holdings LLC and Adonis Acquisition Holdings Parent LLC | First lien senior secured loan 1 | Affiliated Issuer"],
             ["Centric Brands LLC and Centric Brands GP LLC, First lien senior secured loan",
              "ACAS Equity Holdings Corporation | Common stock | Smith and Sons",
              "ACAS Equity Holdings Corporation"],
             f"Ares' pipe format: issuer, pipe, instrument, and from 2026-09-30 a pipe and an affiliation phrase "
             f"({SRC}). It first appears on one label of 2026-03-31, then fully from 2026-06-30 (the brief's date); the "
             f"first quarter it appears in is used."),
    ],
    BCRED: [
        rule("whole_or_dash", "2022-09-30", "", WHOLE_OR_DASH,
             ["issuer", "instrument_text", "affiliation_marker"], [" - ", "|"],
             ["Jayhawk Holdings, LP - A-2 Common Units",
              "Align Precision Group, LLC - Class A-3 Units | Non-Controlled Affiliated Issuer",
              "CFS Brands, LLC 2 | Non-Affiliated Issuer"],
             ["Kaseya, Inc. | Hotel | Non-Affiliated Issuer",
              "Align Precision Group, LLC | Smith and Sons"],
             f"BCRED's own format: the whole label is the issuer, or the text before ' - ' is the issuer and the text "
             f"after it the instrument; a trailing row number is consumed; from 2025-12-31 a pipe and an affiliation "
             f"phrase follow ({SRC}; production's generic parser, issuer_name_strip_re's row-number alternative). "
             f"Its JV-label alternatives are not loaded: JV rows are not published. The cut at ' - ' cannot be checked "
             f"against a printed instrument cell (BCRED prints one cell)."),
    ],
    BLUE_OWL: [
        rule("comma", "2023-03-31", "2026-03-31",
             rf"(?i)(?P<issuer>[^|]+?)(?:\s*,\s*(?P<instrument_text>(?:{BLUE_OWL_STARTERS})\b[^,|]*?))?(?:\s*,?\s*\d{{1,2}})?",
             ["issuer", "instrument_text"], [","],
             ["AlphaSense, Inc., First lien senior secured delayed draw term loan 1",
              "Hercules Borrower, LLC (dba The Vincit Group), First lien senior secured loan 1",
              "Mario Midco Holdings, Inc. (dba Len the Plumber), Unsecured facility",
              "Romulus Intermediate Holdings 1 Inc. (dba PetVet Care Centers), Series A  Preferred Stock",
              "Zoro TopCo, Inc. 1"],
             ["Acrisure, LLC | First lien senior secured loan | Non-Affiliated Issuer",
              "Jellyfish US Finco, Inc. (dba JTC) | First lien senior secured loan"],
             f"Blue Owl's comma format: the issuer is the text before the first comma that is followed by an "
             f"instrument starter (its wrapper's dispatch.issuer_name_strip_re, restated); a label with no instrument is "
             f"the whole issuer, as production reads it ('whole + strip'). Widened by two starters the data needs "
             f"('senior', 'unsecured'). First quarter 2023-03-31; last quarter it appears 2026-03-31 (3 labels, "
             f"q_l2_rule_fit.sql); no label of 2025-12-31 holds it. {SRC}."),
        rule("pipe", "2025-12-31", "", PIPE_PATTERN, ["issuer", "instrument_text", "affiliation_marker"], ["|"],
             ["Jellyfish US Finco, Inc. (dba JTC) | First lien senior secured loan",
              "25CXBFS SCSP (dba Xplor) | Limited Partner Interest | Non-Affiliated Issuer",
              "Advancion Holdings, LLC (fka Aruba Investments Holdings, LLC) | First lien senior secured loan | Non-Affiliated Issuer 1"],
             ["EOS Finco S.A.R.L (dba Netceed), First lien senior secured delayed draw term loan",
              "Jellyfish US Finco, Inc. (dba JTC) | First lien senior secured loan | Smith and Sons",
              "Jellyfish US Finco, Inc. (dba JTC)"],
             f"Blue Owl's pipe format: issuer, pipe, instrument, then an optional pipe and affiliation phrase "
             f"(wording changes at 2026-06-30), then an optional row number; five labels of 2026-06-30 put the "
             f"affiliation phrase before the instrument, which the pattern consumes ({SRC}). From 2025-12-31 as the "
             f"brief says."),
    ],
    APOLLO: [
        rule("marker_or_lien", "2023-03-31", "",
             rf"(?i)(?P<head>.+?)(?:\s+(?P<marker>(?:Investment|Security)\s+Type|Type))?\s+"
             rf"(?P<instrument_text>(?:{APOLLO_LIEN}).*?)(?:\s+(?P<rate_text>Interest\s+Rate\s.*?))?"
             rf"(?:\s+(?P<maturity_text>Maturity\s+Date\s.*))?",
             ["head", "marker", "instrument_text", "rate_text", "maturity_text"], [" "],
             ["Software Avetta Artifact Bidco, Inc. Investment Type First Lien Secured Debt - Delayed Draw Interest Rate S+415, 0.50% Floor Maturity Date 07/28/2031",
              "Insurance Galway Galway Borrower LLC First Lien Secured Debt - Term Loan Interest Rate S+450, 0.75% Floor Maturity Date 9/29/2028",
              "Health Care Providers & Services Public Partnerships Investment PPL Acquisition LLC Type First Lien Secured Debt - Revolver Interest Rate S+625, 0.75% Floor Maturity Date 7/1/2028",
              "Chemicals RMC RMC Topco LLC Investment Type Common Equity - Equity Unit"],
             ["Software Avetta Artifact Bidco, Inc. Investment Type",
              "Software Avetta Artifact Bidco, Inc.",
              "Software Avetta Artifact Bidco, Inc. Investment Type Interest Rate S+415, 0.50% Floor"],
             f"Apollo's one format: the label runs industry, brand, company (the part `head`), the phrase Investment "
             f"Type (or none, or the last word Type), the instrument (a lien phrase, then its own text up to the rate "
             f"text), the rate text from 'Interest Rate' and the maturity text from 'Maturity Date' ({SRC}). The head is "
             f"not cut here: task L3 cuts it at the printed heading texts (owner 2026-11-27); the 733 brand pairs and "
             f"the industry list are not loaded (a test set for L8). The wrapper's two branches, the marker or a lien "
             f"phrase, are one rule with an optional marker. First quarter 2023-03-31; every quarter."),
    ],
    HPS: [
        rule("whole_or_dash", "2023-03-31", "", WHOLE_OR_DASH,
             ["issuer", "instrument_text", "affiliation_marker"], [" - ", "|"],
             ["CG Parent Intermediate Holdings, Inc. - Preferred Shares",
              "Cobham Holdings Inc. 2",
              "IXM Holdings, Inc. 1 | Non-Affiliated Issuer"],
             ["Cobham Holdings Inc. | First lien | Non-Affiliated Issuer",
              "IXM Holdings, Inc. | Smith and Sons"],
             f"HPS's own format: the whole label is the issuer, or the text before ' - ' is the issuer and the text "
             f"after it the instrument; a trailing row number is consumed; from 2025-12-31 a pipe and an affiliation "
             f"phrase follow ({SRC}; production's generic parser, issuer_name_strip_re's row-number alternative). The "
             f"cut at ' - ' cannot be checked against a printed instrument cell (HPS prints one cell)."),
    ],
}


def main():
    check = "--check" in sys.argv
    changed = False
    pending = []
    for cik in CIKS:
        path = os.path.join(WRAPPERS, f"{cik}.json")
        with open(path, encoding="utf-8", newline="") as f:
            raw = f.read()
        wrapper = json.loads(raw)
        rules = wrapper.get("reading_rules", [])
        new = RULES.get(cik, [])
        # the loader's own checks, on the whole list as it will be written
        kept = [e for e in rules if e.get("target") != "label_split"]
        first = next((i for i, e in enumerate(rules) if e.get("target") == "label_split"), len(kept))
        wrapper["reading_rules"] = kept[:first] + new + kept[first:]
        flatten(cik, wrapper)
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        print(cik, f"label_split {len(new)}")
        if text != raw:
            changed = True
            pending.append((path, text))
    if check:
        if changed:
            print("wrappers would change")
            sys.exit(1)
        return
    for path, text in pending:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)


if __name__ == "__main__":
    main()
