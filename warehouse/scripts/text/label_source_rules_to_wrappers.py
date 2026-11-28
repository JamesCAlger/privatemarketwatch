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
    return rule(sig, valid_from, valid_to, issuer_col, None, "none",
                {"separator": " - ", "instrument_words": CUT_WORDS}, cases, evidence)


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
BC_CASES = [
    case({"investments": "Azalea Parent Corp - Series A-1 Preferred Shares"}, "Azalea Parent Corp",
         "Series A-1 Preferred Shares"),
    case({"investments": "Kaseya, Inc."}, "Kaseya, Inc.", None),
    # false positive of the cut: a company name printed with a dash, no instrument word after it
    case({"investments": "Cadence - Southwick, Inc."}, "Cadence - Southwick, Inc.", None),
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
             f"after ' - ' ({SRC}). The cell is cut only where the label rule cut it the same way and the text after "
             f"the dash holds an instrument word. Every position has its own cell (100%), so no carry. Latest quarter "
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
             [case({"company": "Azalea Parent Corp - Series A-1 Preferred Shares"}, "Azalea Parent Corp",
                   "Series A-1 Preferred Shares"),
              case({"company": "LHS Borrower, LLC"}, "LHS Borrower, LLC", None),
              case({"company": "Cadence - Southwick, Inc."}, "Cadence - Southwick, Inc.", None)],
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
