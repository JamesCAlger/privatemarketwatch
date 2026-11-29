"""Writes the label_source rules (text slice L task L4) into each fund's wrapper copy.

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\label_source_rules_to_wrappers.py [--check]

A label_source rule says, for one table signature (int_page_schedule.table_signature) of one fund between two dates,
which printed column holds the issuer, which holds the instrument (or none, with an optional cut of the issuer cell)
and whether an empty issuer cell takes the issuer of the row above (see readings_loader/wrappers.py, `_label_source`,
for the fields). The signatures, their first and last quarters and the columns come from
scripts/text/q_l4_signatures.sql and docs/baseline_text_label_inputs_2026-11-26.md section 2. An open end means the
signature is still printed in the fund's latest filing; a closed one means it was not seen after its last quarter, so a
return of that signature is a table nobody has read ("changed", the plan's trigger: tests/baseline_int_page_name_rule_covers_signature).

This script replaces every `reading_rules` entry whose target is `label_source` and keeps every other entry where it
is (the other generators do the same for theirs). Output is deterministic; --check writes nothing and exits 1 if a
wrapper would change. The wrapper's own escaping and line endings are kept. Each entry is run through the loader's own
checks (dates, columns, cut, cases) before anything is written.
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

# The instrument words of the cut (BCRED, HPS). Measured on every instrument text the label rule cuts at " - " in the two
# funds (q_l4_dash_words.sql, q_l4_dash_words_rest.sql): every one but "Southwick, Inc." (a company name printed after a
# dash: Cadence - Southwick, Inc.; 37 positions) holds one of these twelve words. The list is tuned to the measured texts,
# so it is graded untested: a new instrument that holds none of them is left uncut (and listed by the page/label
# comparison), and a company name that holds one of them would be cut.
CUT_WORDS = r"(?i)\b(?:class|units?|common|preferred|notes?|subordinated|interests?|shares?|stock|series|equity|warrants?)\b"

# A tail that is part of a company name, not an instrument (fix round 1, item 3): it ends in a legal-form word ("Foo - Common Cause
# Inc."), or it has a closing bracket with no opening one before it (the separator sat inside a bracket: "Foo (Bar - Class A
# Units)"). Measured on the tails after the last separator in the cut funds (q_l4f_tails.sql): none of the real instrument tails
# ends in one of these words or has an unmatched closing bracket except the 22 bracketed ones, which are refused and held.
TAIL_IS_NAME = r"(?i)(?:\b(?:inc|llc|ltd|limited|corp|corporation|company|plc|l\.?p)\.?$|^[^(]*\))"

SRC = "docs/baseline_text_label_inputs_2026-11-26.md section 2 and docs/baseline_text_label_2026-11-27.md section 4"
NOT_PROVEN = ("Not accepted by a check: grade untested. That the column holds the name does not show the printed name "
              "is the legal name; no page was read by a person.")


def case(row, issuer, instrument=None):
    return {"row": row, "issuer": issuer, "instrument": instrument}


def rule(sig, valid_from, valid_to, issuer_col, instr_col, carry, cut, cases, evidence):
    out = {"target": "label_source", "action": "label_source",
           "parameter": {"table_signature": sig, "issuer_column": issuer_col, "instrument_column": instr_col,
                         "carry": carry, "cut": cut, "source_grade": "untested", "cases": cases},
           "valid_from": valid_from}
    if valid_to:
        out["valid_to"] = valid_to
    out["evidence"] = evidence + " " + NOT_PROVEN
    return out


def separate(sig, valid_from, valid_to, issuer_col, instr_col, carry, cases, evidence):
    return rule(sig, valid_from, valid_to, issuer_col, instr_col, carry, None, cases, evidence)


def dash(sig, valid_from, valid_to, issuer_col, cases, evidence):
    # ruling 18: the cut reads the cell alone. The LAST separator is the cut ("A - (B) - Class A Units" is issuer "A - (B)"; the
    # label rule's first-separator cut gives the wrong issuer there: 18 BCRED cells hold two separators, q_l4f_tails.sql). tail_is_name refuses a
    # tail that is part of a company name.
    return rule(sig, valid_from, valid_to, issuer_col, None, "none",
                {"separator": " - ", "occurrence": "last", "instrument_words": CUT_WORDS, "tail_is_name": TAIL_IS_NAME},
                cases, evidence)


ARES_SIG = ("company|businessdescription|investment|coupon|reference|spread|acquisitiondate|maturitydate|shares/units"
            "|principal|amortizedcost|fairvalue|%ofnetassets")
ARES_CASES = [
    case({"company": "Centric Brands LLC and Centric Brands GP LLC", "investment": "First lien senior secured loan"},
         "Centric Brands LLC and Centric Brands GP LLC", "First lien senior secured loan"),
    case({"company": "Acme, Inc. and Acme Holdings, L.P. (dba Acme Co)", "investment": "Limited partnership interest"},
         "Acme, Inc. and Acme Holdings, L.P. (dba Acme Co)", "Limited partnership interest"),
    case({"company": "Acme Corp"}, "Acme Corp", None),
]

BO_COMPANY = [
    case({"company": "Hercules Borrower, LLC (dba The Vincit Group)", "investment": "First lien senior secured loan"},
         "Hercules Borrower, LLC (dba The Vincit Group)", "First lien senior secured loan"),
    case({"company": "Acme Co (fka Old Co)"}, "Acme Co (fka Old Co)", None),
]
BO_UNFUNDED = [
    case({"portfoliocompany": "PPV Intermediate Holdings, LLC", "commitmenttype": "First lien senior secured revolving loan"},
         "PPV Intermediate Holdings, LLC", "First lien senior secured revolving loan"),
]
def cut_case(cell, issuer, instrument=None, tail=None, refusal=None, column="investments"):
    """A case of a rule that cuts the issuer cell: what is read, the tail held beside the field and the refusal reason."""
    return {"row": {column: cell}, "issuer": issuer, "instrument": instrument, "tail": tail, "refusal": refusal}


BC_CASES = [
    # cut at the last separator: the head keeps a bracket that holds the separator's own text
    cut_case("Azalea Parent Corp - Series A-1 Preferred Shares", "Azalea Parent Corp", "Series A-1 Preferred Shares"),
    cut_case("Box Co-Invest Blocker, LLC - (BP Alpha Holdings, L.P.) - Class A Units",
             "Box Co-Invest Blocker, LLC - (BP Alpha Holdings, L.P.)", "Class A Units"),
    cut_case("Kaseya, Inc.", "Kaseya, Inc."),
    # a (dba X) name with the separator and an instrument word: the dba stays in the issuer, the cut is made after it
    cut_case("Hercules Borrower, LLC (dba The Vincit Group) - Class A Units", "Hercules Borrower, LLC (dba The Vincit Group)",
             "Class A Units"),
    # FALSE POSITIVES of the cut. A company name printed with a dash and no instrument word after it:
    cut_case("Cadence - Southwick, Inc.", "Cadence - Southwick, Inc.", tail="Southwick, Inc.",
             refusal="no_instrument_word"),
    # a company name that holds a list word after the dash but ends in a legal form (the tail_is_name pattern refuses it):
    cut_case("Foo - Common Cause Inc.", "Foo - Common Cause Inc.", tail="Common Cause Inc.", refusal="tail_is_name"),
    # the bracket guard (L11 A1): the separator sits inside a bracket the head opened and the tail's one bracket is its last character:
    # cut, and the bracket goes back to the issuer (the published issuer is not a verbatim slice of the cell)
    cut_case("Foo (Bar - Class A Units)", "Foo (Bar)", "Class A Units"),
    cut_case("GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP - Class A Common Units)",
             "GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP)", "Class A Common Units"),
    # FALSE POSITIVES of the bracket guard, each stays refused: the tail's bracket is not its last character; the bracket was not opened in
    # the head; the tail without the bracket ends in a legal form; the tail without the bracket holds no instrument word
    cut_case("Foo (Bar - Class A) Units", "Foo (Bar - Class A) Units", tail="Class A) Units", refusal="tail_is_name"),
    cut_case("Foo - Class A Units)", "Foo - Class A Units)", tail="Class A Units)", refusal="tail_is_name"),
    cut_case("Foo (Bar - Common Cause Inc.)", "Foo (Bar - Common Cause Inc.)", tail="Common Cause Inc.)", refusal="tail_is_name"),
    cut_case("Foo (Bar - Mezzanine Tranche)", "Foo (Bar - Mezzanine Tranche)", tail="Mezzanine Tranche)", refusal="no_instrument_word"),
    # KNOWN WRONG NON-CUT (a limit, not a pass): a real instrument that ends in a legal form stays refused
    cut_case("AGI Group Holdings LP - A2 Units Emerald JV LP", "AGI Group Holdings LP - A2 Units Emerald JV LP",
             tail="A2 Units Emerald JV LP", refusal="tail_is_name"),
    # an instrument with none of the list words: kept in the issuer, held beside it:
    cut_case("Foo - Mezzanine Tranche", "Foo - Mezzanine Tranche", tail="Mezzanine Tranche",
             refusal="no_instrument_word"),
    # KNOWN WRONG CUT (a limit, not a pass): a company name with a list word that does not end in a legal form is cut
    cut_case("Foo - Common Cause", "Foo", "Common Cause"),
]
APOLLO_CASES = [
    case({"industry/company": "Wealth Enhancement Group, LLC", "investmenttype": "First Lien Secured Debt - Delayed Draw"},
         "Wealth Enhancement Group, LLC", "First Lien Secured Debt - Delayed Draw"),
    case({"industry/company": "Jazz AH Holdco, LLC (fka Old Holdco)"}, "Jazz AH Holdco, LLC (fka Old Holdco)", None),
]

RULES = {
    ARES: [
        separate(ARES_SIG, "2022-09-30", "", "company", "investment", "nearest_issuer_row", ARES_CASES,
                 f"Ares prints the issuer in the first column, once for several positions (the cell is empty on the "
                 f"following rows), and the instrument in the Investment column ({SRC}; q_l4_signatures.sql). Carried "
                 f"from the nearest row above in the same schedule with an issuer cell, when that row has tagged "
                 f"facts. Seen in every quarter to the latest, so no end date."),
    ],
    BCRED: [
        dash("investments|footnotes|referencerateandspread|interestrate|acquisitiondate|maturitydate|paramount/units"
             "|cost|fairvalue|%ofnetassets", "2024-09-30", "", "investments", BC_CASES,
             f"BCRED prints one cell, Investments, for the issuer and (in 1,794 of 15,531 labels) the instrument "
             f"after ' - ' ({SRC}). The cell is cut from the cell alone (controller ruling 18): at the last ' - ' when the "
             f"text after it holds an instrument word and is not a company name; a refused cut keeps the text after the "
             f"dash held beside the field. Every position has its own cell (100%), so no carry. Latest quarter "
             f"has this signature: no end date."),
        dash("investments|footnotes|referencerateandspread|interestrate|maturitydate|paramount/units|cost|fairvalue"
             "|%ofnetassets", "2023-06-30", "2024-06-30", "investments", BC_CASES,
             f"As the 2024-09-30 signature, without the acquisition date column ({SRC}). Seen 2023-06-30 to "
             f"2024-06-30."),
        dash("investments|referencerateandspread|interestrate|maturitydate|paramount/units|cost|fairvalue|%ofnetassets",
             "2022-09-30", "2022-12-31", "investments", BC_CASES,
             f"As above, without the Footnotes column ({SRC}). Seen 2022-09-30 to 2022-12-31."),
        dash("investments|footnotes|referencerateandspread|interestrate|maturitydate|paramount|cost|fairvalue"
             "|%ofnetassets", "2023-03-31", "2023-03-31", "investments", BC_CASES,
             f"As the 2023-06-30 signature with Par Amount alone, in one quarter ({SRC})."),
        dash("investments|footnotes|referencerateandspread|interestrate|acquisitiondate|maturitydate|paramount/units"
             "|cost|fairvalue|%ofpartners’capital", "2025-09-30", "2025-09-30", "investments", BC_CASES,
             f"The 2024-09-30 signature with the last column headed as a percentage of partners' capital: one table, "
             f"one position, 2025-09-30 ({SRC})."),
    ],
    BLUE_OWL: [
        separate("company|investment|interest|maturitydate|par/units|amortizedcost|fairvalue|percentageofnetassets",
                 "2023-03-31", "2024-12-31", "company", "investment", "none", BO_COMPANY,
                 f"Blue Owl prints the issuer and the instrument in separate columns on every row (100% own cells), "
                 f"so no carry ({SRC}). Seen 2023-03-31 to 2024-12-31."),
        separate("portfoliocompany|commitmenttype|commitmentexpirationdate|fundedcommitment|unfunded/commitment"
                 "|unfunded/fairvalue", "2024-12-31", "", "portfoliocompany", "commitmenttype", "none", BO_UNFUNDED,
                 f"Blue Owl's table of unfunded commitments: Portfolio Company and Commitment Type ({SRC}). From "
                 f"2024-12-31 to the latest quarter."),
        separate("company|investment|interest/ref.rate|interest/cash|interest/pik|maturitydate|par/units|amortizedcost"
                 "|fairvalue|%ofnetassets", "2025-03-31", "2025-12-31", "company", "investment", "none", BO_COMPANY,
                 f"Blue Owl's schedule with the interest column in three parts ({SRC}). Seen 2025-03-31 to 2025-12-31."),
        separate("company|investment|interest/ref.rate|interest/cash|interest/pik|maturitydate|par|units|amortizedcost"
                 "|fairvalue|%ofnetassets", "2026-03-31", "", "company", "investment", "none", BO_COMPANY,
                 f"As above with Par and Units as two columns ({SRC}). From 2026-03-31 to the latest quarter."),
    ],
    APOLLO: [
        separate("industry/company|investmenttype|interestrate|maturitydate|par/shares|cost|fairvalue",
                 "2023-03-31", "2025-09-30", "industry/company", "investmenttype", "nearest_issuer_row", APOLLO_CASES,
                 f"Apollo prints the company in the Industry/Company column (empty on later positions of the same "
                 f"company, carried from the row above that has tagged facts; a row without facts there is an "
                 f"industry or brand heading and gives nothing) and the instrument in Investment Type ({SRC}). Seen "
                 f"2023-03-31 to 2025-09-30."),
        separate("industry/company|investmenttype|interestrate|maturitydate|par/shares/units|cost|fairvalue",
                 "2025-12-31", "", "industry/company", "investmenttype", "nearest_issuer_row", APOLLO_CASES,
                 f"As above with Par / Shares / Units ({SRC}). From 2025-12-31 to the latest quarter."),
    ],
    HPS: [
        dash("company|referencerateandspread|interestrate|maturitydate|paramount/units|amortizedcost|fairvalue"
             "|percentageofnetassets", "2023-03-31", "", "company",
             [cut_case(c["row"]["investments"], c["issuer"], c["instrument"], c["tail"], c["refusal"], column="company")
              for c in BC_CASES],
             f"HPS prints one cell, Company, for the issuer and (in 344 of 8,442 labels) the instrument after ' - ' "
             f"({SRC}). Cut as BCRED's. Every position has its own cell, so no carry. Every quarter to the latest: no "
             f"end date."),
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
        kept = [e for e in rules if e.get("target") != "label_source"]
        first = next((i for i, e in enumerate(rules) if e.get("target") == "label_source"), len(kept))
        wrapper["reading_rules"] = kept[:first] + new + kept[first:]
        flatten(cik, wrapper)
        text = json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"
        if "\r\n" in raw:
            text = text.replace("\n", "\r\n")
        print(cik, f"label_source {len(new)}")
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
