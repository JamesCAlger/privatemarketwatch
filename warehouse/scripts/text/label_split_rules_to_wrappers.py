"""Writes the label_split rules (text slice L task L2) into each fund's wrapper copy.

Usage (from warehouse/):  .venv\\Scripts\\python.exe scripts\\text\\label_split_rules_to_wrappers.py [--check]

A label_split rule says how one fund's identifier labels are cut into parts in one format between two dates (see
readings_loader/wrappers.py, `_label_split`, for the fields). The rules are the patterns the wrappers already held
(`staging.hierarchy_extract`, `dispatch.issuer_name_strip_re`, production's generic ' - ' and pipe splits) restated for
DuckDB (RE2: no look-around) and with named parts. Task L3 applies them.

This script replaces every `reading_rules` entry whose target is `label_split` and keeps every other entry where it is
(accepted_rules_to_wrappers.py does the same for rate_text and keeps these). Output is deterministic; --check writes
nothing and exits 1 if a wrapper would change. The wrapper's own escaping and line endings are kept. Each entry is run
through the loader's own checks (dates, groups, examples, cases) before anything is written.

Pattern conventions (controller ruling 13, fix round 1): a pattern describes the label's CORE text and is matched in
FULL, case as the pattern says. The core is the label with the row number, the affiliation segment (with the pipe that
leads it) and the marker phrase cut out by int_label; a trailing number int_label held (it is part of a name, "Pikes Peak
CLO 3") stays in the core. So no pattern has a group for those decorations, named or unnamed. Text the rule cannot cut
further is the part `head` (Apollo: industry, brand and issuer). `cases` assert the cut of core texts: the label, and the
text of every part the pattern names.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WAREHOUSE = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, WAREHOUSE)

from readings_loader.wrappers import flatten  # noqa: E402

sys.path.insert(0, HERE)
# One definition of the dash cut guard for the page rule (label_source) and the label rule (label_split): ruling 22.
from label_source_rules_to_wrappers import CUT_WORDS, TAIL_IS_NAME  # noqa: E402

WRAPPERS = os.path.join(WAREHOUSE, "wrappers")
CIKS = ["0001287750", "0001803498", "0001812554", "0001837532", "0001838126"]
ARES, BCRED, BLUE_OWL, APOLLO, HPS = CIKS[0], CIKS[1], CIKS[2], CIKS[3], CIKS[4]

# Ares' instrument words (staging.hierarchy_condition_extra of its wrapper): the text after the cut comma holds one.
ARES_WORDS = (r"loan|notes?|units?|stock|shares?|interests?|warrants?|equity|certificates?|bonds?|debentures?"
              r"|membership|preferred|common|partnership|participation rights")
# A comma inside a number ("1,088,780 units") does not end the instrument text. DuckDB has no look-ahead, so the digit
# on each side of the comma is consumed with it: backtracking gives the same cut as a look-ahead would. The instrument
# text does not START with a digit, so the comma inside a count at the end of the issuer ("Acme 1,088,780 units") is not
# the cut comma either; an issuer that ends in a digit before ", " ("Acme Corp 2, First lien ...") is cut as before.
ARES_CHUNK = r"(?:[^,|]|\d,\d)"
# Blue Owl's instrument phrases (dispatch.issuer_name_strip_re of its wrapper), each required to be a real instrument
# phrase (controller ruling 14): a bare "senior", "unsecured", "common", "preferred", "class" or "series" does not cut,
# so "Foo, Senior Holdings LLC" is one issuer.  A bare "warrants" cuts only when it is the whole text or "to/for ..." follows. The phrases are the ones the wrapper lists, narrowed to the continuations
# the labels hold (q_l2f_bo_instr.sql lists the instrument texts the comma rule cuts).
BLUE_OWL_PHRASES = (
    r"(?:firs?t?|second)[\s-]lien\s+(?:senior\s+)?secured"
    r"|senior\s+(?:secured|convertible\s+notes?|(?:[a-d]\s+)?preferred)"
    r"|unsecured\s+(?:notes?|facility)"
    r"|subordinated\s+(?:floating\s+rate|notes?|debt)"
    r"|perpetual\s+preferred"
    r"|preferred\s+(?:stock|equity|units?|shares?)"
    r"|series\s+[a-z0-9-]+\s+(?:convertible\s+)?(?:preferred|common|units?)"
    r"|extended\s+series\s+[a-z0-9-]+\s+warrants?"
    r"|class\s+[a-z0-9-]+\s+(?:common|preferred|units?|interests?)"
    r"|common\s+(?:units?|equity|stock)"
    r"|(?:lp|l\.p\.|llc)\s+interests?"
    r"|limited\s+partner\s+interests?"
    r"|specialty\s+finance\s+(?:equity|debt)"
    r"|partnership\s+units?"
)
# What text after a phrase may follow: nothing (the phrase is the instrument), or text that ENDS in an instrument noun,
# optionally followed by a tranche letter ("term loan B"). So "Foo, Preferred Stock Holdings LLC" and "Foo, Common Units
# Corp" are one issuer each: their tail ends in a legal form. The nouns are the last words of every instrument text the
# rule cut in the labels (q_l2f2_bo_last_word.sql: loan, units, interest(s), stock, notes, equity, facility, warrants,
# investment, shares) and "debt" (the phrase Specialty finance debt). No real instrument text ended in a legal-form word
# (q_l2f2_bo_legal_tail.sql: 0), so the guard removes no correct cut.
BLUE_OWL_END = r"loans?|units?|interests?|stock|notes?|equity|facility|warrants?|investment|shares?|debt"
# Apollo's lien phrases (staging.hierarchy_instrument_re of its wrapper; "Frist" is a typo the filer made)
APOLLO_LIEN = (r"(?:First|Frist|Second)\s+Li(?:en|ne)\s+Secured\s+Debt|Unsecured\s+Debt|Subordinated\s+Debt"
               r"|Secured\s+Debt|Common\s+Equity|Preferred\s+Equity|First\s+Lien")
# Apollo's rate text (L11 A4). It starts at a heading word the filer spells "Interest Rate" (the wrapper's own anchor) or, in 168 labels measured on
# 2026-11-28 (q_l11_a4_before2.sql), with another spelling of it ("Rate", "Interest Date", "Interest type") or with no heading at all. A rate token
# starts the rate text whatever heading precedes it: a reference rate and a spread ("S+600", "E+525", "SONIA+500", "STIBOR+300": letters, a plus
# sign, digits) or a percentage ("6.25%", "0.00% Floor"). A letter group with a plus sign and no digit after it ("Class A+ Units") is not a rate
# token. The maturity text is "Maturity Date ..." or a bare date (m/d/yyyy) at the end of the label.
# L11 fix round 1 (review I1): the bare heading word "Interest" ("... Term Loan Interest S+411, 1.00% Floor") also starts the rate text, but only
# where a rate token follows it, so an instrument that ends in the word ("Common Equity - Membership Interest") keeps it.
APOLLO_RATE_TOKEN = r"(?:[A-Za-z]{1,6}\s*\+\s*\d|\d+(?:\.\d+)?\s*%)"
APOLLO_RATE = rf"Interest\s+Rate\s.*?|(?:(?:Interest\s+(?:Rate|Date|type)|Interest|Rate)\s*)?{APOLLO_RATE_TOKEN}.*?"
APOLLO_MATURITY = r"Maturity\s+Date\s.*|\d+/\d+/\d{4}"

PIPE_PATTERN = r"(?i)(?P<issuer>[^|]+?)\s*\|\s*(?P<instrument_text>[^|]+?)"
# Ares' pipe format (L11 A2): the label prints "Issuer, | Instrument" (a comma, then the pipe). The comma belongs to the separator, not to the
# issuer: the issuer group is lazy and an optional comma may stand between it and the pipe, so "Petvisor Holdings, LLC, | First lien" is the
# issuer "Petvisor Holdings, LLC" (the gap ", | " holds only declared separators: the rule declares "|" and ","). An issuer that ends in other
# punctuation ("Foo Inc.") keeps it. Blue Owl's pipe rule keeps PIPE_PATTERN: none of its issuers ends in a comma (0 of the 5 funds' label
# parts but Ares and Apollo, q_l11_a2_before.sql).
ARES_PIPE_PATTERN = r"(?i)(?P<issuer>[^|]+?)(?:\s*,)?\s*\|\s*(?P<instrument_text>[^|]+?)"
# BCRED, HPS (ruling 22): the pattern is the whole core; the issuer is cut at the separator by the rule's `cut`, with the SAME
# guard as the page rule: the LAST separator, the tail must hold an instrument word and must not end a company name.
WHOLE_CORE = r"(?i)(?P<issuer>[^|]+)"
# L11 fix round 1 (controller ruling 39): BCRED prints a comma between the name and the row number ("Kaseya, Inc., 1"); int_label cuts the number
# off, which leaves the comma at the end of the core. That comma belongs to the separator before the row number, not to the issuer: the issuer
# group is lazy and an optional comma may end the core (the rule declares "," a separator). An issuer that ends in other punctuation ("Inc.")
# keeps it; an inner comma stays. HPS keeps WHOLE_CORE: none of its label issuers ends in a comma (q_l11f_comma.sql).
WHOLE_CORE_TRAILING_COMMA = r"(?i)(?P<issuer>[^|]+?)(?:\s*,)?"
DASH_CUT = {"separator": " - ", "occurrence": "last", "instrument_words": CUT_WORDS, "tail_is_name": TAIL_IS_NAME}

SRC = "docs/baseline_text_label_inputs_2026-11-26.md section 3 and docs/baseline_text_label_2026-11-27.md section 2"
NOT_PROVEN = ("Not accepted by a check: grade untested. That it fits the label does not show that the cut is in the "
              "right place; no page was read by a person.")


def case(label, **parts):
    return {"label": label, "parts": parts}


def head_case(head, h1, h0, issuer, h0_cut, known_wrong=False):
    out = {"head": head, "h1": h1, "h0": h0, "issuer": issuer, "h0_cut": h0_cut}
    if known_wrong:
        out["known_wrong"] = True
    return out


def rule(fmt, valid_from, valid_to, pattern, parts, separators, cases, no_match, evidence, head_cut=None, cut=None):
    out = {"target": "label_split", "action": "label_split",
           "parameter": {"pattern": pattern, "parts": parts, "separators": separators, "format": fmt,
                         "source_grade": "untested", "cases": cases},
           "valid_from": valid_from}
    if head_cut:
        out["parameter"]["head_cut"] = head_cut
    if cut:
        out["parameter"]["cut"] = cut
    if valid_to:
        out["valid_to"] = valid_to
    out["evidence"] = evidence + " " + NOT_PROVEN
    out["label_examples_match"] = [c["label"] for c in cases]
    out["label_examples_no_match"] = no_match
    return out


def _dash_cases():
    return [
        case("Jayhawk Holdings, LP - A-2 Common Units", issuer="Jayhawk Holdings, LP", instrument_text="A-2 Common Units"),
        case("Hercules Borrower, LLC (dba The Vincit Group) - Class A Units",
             issuer="Hercules Borrower, LLC (dba The Vincit Group)", instrument_text="Class A Units"),
        case("Box Co-Invest Blocker, LLC - (BP Alpha Holdings, L.P.) - Class A Units",
             issuer="Box Co-Invest Blocker, LLC - (BP Alpha Holdings, L.P.)", instrument_text="Class A Units"),
        case("Kaseya, Inc.", issuer="Kaseya, Inc."),
        case("Pikes Peak CLO 3", issuer="Pikes Peak CLO 3"),
        # false positives of the cut: a company name printed with a dash
        case("Cadence - Southwick, Inc.", issuer="Cadence - Southwick, Inc."),
        case("Foo - Mezzanine Tranche", issuer="Foo - Mezzanine Tranche"),
        case("Foo - Common Cause Inc.", issuer="Foo - Common Cause Inc."),
        # the bracket guard (L11 A1): the closing bracket goes back to the issuer
        case("Foo (Bar - Class A Units)", issuer="Foo (Bar)", instrument_text="Class A Units"),
        case("GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP - Class A Common Units)",
             issuer="GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP)", instrument_text="Class A Common Units"),
        # false positives of the bracket guard, each stays whole
        case("Foo (Bar - Class A) Units", issuer="Foo (Bar - Class A) Units"),
        case("Foo - Class A Units)", issuer="Foo - Class A Units)"),
        case("Foo (Bar - Common Cause Inc.)", issuer="Foo (Bar - Common Cause Inc.)"),
        case("Foo (Bar - Mezzanine Tranche)", issuer="Foo (Bar - Mezzanine Tranche)"),
        # KNOWN WRONG NON-CUT (a limit, not a pass): a real instrument that ends in a legal form stays whole
        case("AGI Group Holdings LP - A2 Units Emerald JV LP", issuer="AGI Group Holdings LP - A2 Units Emerald JV LP"),
        # KNOWN WRONG CUT (a limit, not a pass): a company name with a list word that does not end in a legal form is cut
        case("Foo - Common Cause", issuer="Foo", instrument_text="Common Cause"),
    ]


DASH_CASES = _dash_cases()

RULES = {
    ARES: [
        rule("comma", "2022-09-30", "",
             rf"(?i)(?P<issuer>.+?)\s*,\s*(?P<instrument_text>(?:[^,|\d\s]{ARES_CHUNK}*)?(?:{ARES_WORDS}){ARES_CHUNK}*)",
             ["issuer", "instrument_text"], [","],
             [case("Centric Brands LLC and Centric Brands GP LLC, First lien senior secured loan",
                   issuer="Centric Brands LLC and Centric Brands GP LLC", instrument_text="First lien senior secured loan"),
              case("ACAS Equity Holdings Corporation, Common stock",
                   issuer="ACAS Equity Holdings Corporation", instrument_text="Common stock"),
              case("AHR Funding Holdings, Inc. and AHR Parent Holdings, LP, Series A preferred shares",
                   issuer="AHR Funding Holdings, Inc. and AHR Parent Holdings, LP", instrument_text="Series A preferred shares"),
              case("Elliott Davis Advisory, LLC and Elliott Davis Advisory HoldCo, LLC , First lien senior secured loan",
                   issuer="Elliott Davis Advisory, LLC and Elliott Davis Advisory HoldCo, LLC",
                   instrument_text="First lien senior secured loan"),
              case("Nordic Ferry Infrastructure AS, Senior subordinated loan",
                   issuer="Nordic Ferry Infrastructure AS", instrument_text="Senior subordinated loan"),
              case("Acme Corp, Warrant to purchase up to 1,088,780 units",
                   issuer="Acme Corp", instrument_text="Warrant to purchase up to 1,088,780 units"),
              # false positives of the digit-comma guard: an issuer that ends in a digit before the comma, a comma
              # between digits inside the issuer, and a count that begins the instrument
              case("Acme Corp 2, First lien senior secured loan", issuer="Acme Corp 2",
                   instrument_text="First lien senior secured loan"),
              case("Foo 1,2 Holdings, Common stock", issuer="Foo 1,2 Holdings", instrument_text="Common stock"),
              case("Foo, Warrant to purchase 1,088,780 units", issuer="Foo", instrument_text="Warrant to purchase 1,088,780 units")],
             ["ACAS Equity Holdings Corporation | Common stock",
              "Acme 1,088,780 units", "Acme, 1,088,780 units",
              "Opal Fuels Intermediate HoldCo LLC, and Opal Fuels Inc.",
              "Doxim Inc. First lien senior secured loan",
              "Acme Holdings, LLC"],
             f"Ares' comma format on the core text: the issuer is the text before the comma that starts the instrument "
             f"text, which must hold an instrument word (its wrapper's staging.hierarchy_extract, restated; {SRC}). A "
             f"comma between two digits does not end the instrument text, so a count such as 1,088,780 is not cut (the "
             f"old last-comma cut did). First quarter 2022-09-30. The format still occurs in the latest quarter, so the "
             f"rule has no end date."),
        rule("pipe", "2026-03-31", "", ARES_PIPE_PATTERN, ["issuer", "instrument_text"], ["|", ","],
             [case("Vista Higher Learning, LLC | First lien senior secured loan",
                   issuer="Vista Higher Learning, LLC", instrument_text="First lien senior secured loan"),
              case("ACAS Equity Holdings Corporation | Common stock",
                   issuer="ACAS Equity Holdings Corporation", instrument_text="Common stock"),
              # L11 A2: the comma before the pipe is the separator's, not the issuer's
              case("Petvisor Holdings, LLC, | First lien senior secured loan",
                   issuer="Petvisor Holdings, LLC", instrument_text="First lien senior secured loan"),
              case("Foo , | Common stock", issuer="Foo", instrument_text="Common stock"),
              # false positives: an issuer that ends in punctuation of its own keeps it; an inner comma stays
              case("Foo Inc. | Common stock", issuer="Foo Inc.", instrument_text="Common stock"),
              case("Foo, Bar & Co. | Common stock", issuer="Foo, Bar & Co.", instrument_text="Common stock")],
             ["Centric Brands LLC and Centric Brands GP LLC, First lien senior secured loan",
              "ACAS Equity Holdings Corporation | Common stock | Smith and Sons",
              "ACAS Equity Holdings Corporation"],
             f"Ares' pipe format on the core text: issuer, pipe, instrument ({SRC}). It first appears on one label of "
             f"2026-03-31, then fully from 2026-06-30; the first quarter it appears in is used."),
    ],
    BCRED: [
        rule("whole_or_dash", "2022-09-30", "", WHOLE_CORE_TRAILING_COMMA, ["issuer"], [" - ", ","],
             DASH_CASES + [
                 # ruling 39: the comma that ends the core is the separator's; false positives: "Inc." keeps its full stop, an inner
                 # comma stays, and a cut instrument loses only the trailing comma
                 case("Kaseya, Inc.,", issuer="Kaseya, Inc."),
                 case("Alera Group, Inc. ,", issuer="Alera Group, Inc."),
                 case("Foo Inc.", issuer="Foo Inc."),
                 case("Jayhawk Holdings, LP - A-2 Common Units,", issuer="Jayhawk Holdings, LP", instrument_text="A-2 Common Units")],
             ["Kaseya, Inc. | Hotel", "Align Precision Group, LLC | Smith and Sons"],
             f"BCRED's own format on the core text: the whole core is the issuer, or the text before the LAST ' - ' is the issuer "
             f"and the text after it the instrument, where that text holds an instrument word and does not end a company name "
             f"({SRC}; production's generic parser, with the guard of the page rule: controller ruling 22, which amends ruling "
             f"14). The guard is one definition shared with the label_source rule (CUT_WORDS, TAIL_IS_NAME in "
             f"label_source_rules_to_wrappers.py). Page and label now share this heuristic, so their agreement on the cut proves "
             f"less. It cannot detect a format change by itself. L11 fix round 1 (ruling 39): a comma that ends the core (left where "
             f"int_label cut the row number off) is the separator's, not the issuer's.",
             cut=DASH_CUT),    ],
    BLUE_OWL: [
        rule("comma", "2023-03-31", "2026-03-31",
             rf"(?i)(?P<issuer>[^|]+?)(?:\s*,\s*(?P<instrument_text>(?:{BLUE_OWL_PHRASES})\b(?:[^,|]*\b(?:{BLUE_OWL_END})(?:\s+[a-d])?)?|warrants?(?:\s+(?:to|for)\s+[^,|]*)?))?",
             ["issuer", "instrument_text"], [","],
             [case("AlphaSense, Inc., First lien senior secured delayed draw term loan", issuer="AlphaSense, Inc.",
                   instrument_text="First lien senior secured delayed draw term loan"),
              case("Hercules Borrower, LLC (dba The Vincit Group), First lien senior secured loan",
                   issuer="Hercules Borrower, LLC (dba The Vincit Group)", instrument_text="First lien senior secured loan"),
              case("Mario Midco Holdings, Inc. (dba Len the Plumber), Unsecured facility",
                   issuer="Mario Midco Holdings, Inc. (dba Len the Plumber)", instrument_text="Unsecured facility"),
              case("Romulus Intermediate Holdings 1 Inc. (dba PetVet Care Centers), Series A  Preferred Stock",
                   issuer="Romulus Intermediate Holdings 1 Inc. (dba PetVet Care Centers)",
                   instrument_text="Series A  Preferred Stock"),
              case("Zoro TopCo, Inc.", issuer="Zoro TopCo, Inc."),
              case("Foo, Senior Holdings LLC", issuer="Foo, Senior Holdings LLC"),
              case("Bar, Unsecured Creditors Trust", issuer="Bar, Unsecured Creditors Trust"),
              case("Baz Capital, Common Holdings Inc.", issuer="Baz Capital, Common Holdings Inc."),
              case("Qux, Class Action Fund LP", issuer="Qux, Class Action Fund LP"),
              case("Acme, Warrants Holdings Corp", issuer="Acme, Warrants Holdings Corp"),
              case("Foo, Preferred Stock Holdings LLC", issuer="Foo, Preferred Stock Holdings LLC"),
              case("Foo, Common Units Corp", issuer="Foo, Common Units Corp"),
              case("Foo, First lien senior secured delayed draw term loan B", issuer="Foo",
                   instrument_text="First lien senior secured delayed draw term loan B"),
              case("Foo Capital, Warrants", issuer="Foo Capital", instrument_text="Warrants"),
              case("Quux Holdings, Senior convertible notes", issuer="Quux Holdings",
                   instrument_text="Senior convertible notes")],
             ["Acrisure, LLC | First lien senior secured loan",
              "Jellyfish US Finco, Inc. (dba JTC) | First lien senior secured loan"],
             f"Blue Owl's comma format on the core text: the issuer is the text before the first comma that is followed by "
             f"an instrument phrase (its wrapper's dispatch.issuer_name_strip_re, restated); a label with no such phrase "
             f"is the whole issuer, as production reads it ('whole + strip'). Controller ruling 14: every phrase is a real "
             f"instrument phrase, so a bare 'Senior', 'Unsecured', 'Common', 'Class' or 'Series' after a comma does not "
             f"cut. First quarter 2023-03-31; last quarter it appears 2026-03-31. {SRC}."),
        rule("pipe", "2025-12-31", "", PIPE_PATTERN, ["issuer", "instrument_text"], ["|"],
             [case("Jellyfish US Finco, Inc. (dba JTC) | First lien senior secured loan",
                   issuer="Jellyfish US Finco, Inc. (dba JTC)", instrument_text="First lien senior secured loan"),
              case("25CXBFS SCSP (dba Xplor) | Limited Partner Interest", issuer="25CXBFS SCSP (dba Xplor)",
                   instrument_text="Limited Partner Interest")],
             ["EOS Finco S.A.R.L (dba Netceed), First lien senior secured delayed draw term loan",
              "Jellyfish US Finco, Inc. (dba JTC) | First lien senior secured loan | Smith and Sons",
              "Jellyfish US Finco, Inc. (dba JTC)",
              "VCI Asset Holdings LLC First lien senior secured loan"],
             f"Blue Owl's pipe format on the core text: issuer, pipe, instrument ({SRC}). From 2025-12-31 as the brief "
             f"says. Five labels of 2026-06-30 put the affiliation phrase before the instrument with no pipe between "
             f"the issuer and the instrument ('VCI Asset Holdings LLC |Non-Affiliated Issuer First lien ...'): once "
             f"int_label cuts the segment out, the core has no separator, and a cut on an instrument word alone would "
             f"be a guess, so they stay unparsed (task L6)."),
    ],
    APOLLO: [
        rule("marker_or_lien", "2023-03-31", "",
             rf"(?i)(?P<head>.+?)(?:\s*,)?(?:\s+-)?\s+(?P<instrument_text>(?:{APOLLO_LIEN}).*?)"
             rf"(?:\s+(?P<rate_text>{APOLLO_RATE}))?(?:\s+(?P<maturity_text>{APOLLO_MATURITY}))?",
             ["head", "instrument_text", "rate_text", "maturity_text"], [" ", "-", ","],
             [case("Software Avetta Artifact Bidco, Inc.  First Lien Secured Debt - Delayed Draw Interest Rate S+415, 0.50% Floor Maturity Date 07/28/2031",
                   head="Software Avetta Artifact Bidco, Inc.", instrument_text="First Lien Secured Debt - Delayed Draw",
                   rate_text="Interest Rate S+415, 0.50% Floor", maturity_text="Maturity Date 07/28/2031"),
              case("Electric Utilities Westinghouse Brookfield WEC Holdings Inc  - First Lien Secured Debt - Term Loan Interest Rate S+275, 0.00% Floor Maturity Date 1/27/2031",
                   head="Electric Utilities Westinghouse Brookfield WEC Holdings Inc",
                   instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="Interest Rate S+275, 0.00% Floor", maturity_text="Maturity Date 1/27/2031"),
              case("Insurance Galway Galway Borrower LLC First Lien Secured Debt - Term Loan Interest Rate S+450, 0.75% Floor Maturity Date 9/29/2028",
                   head="Insurance Galway Galway Borrower LLC", instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="Interest Rate S+450, 0.75% Floor", maturity_text="Maturity Date 9/29/2028"),
              case("Chemicals RMC RMC Topco LLC  Common Equity - Equity Unit", head="Chemicals RMC RMC Topco LLC",
                   instrument_text="Common Equity - Equity Unit"),
              # L11 A4: rate text with no "Interest Rate" heading, or with another spelling of it
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Term Loan S+600, 1.00% Floor", head="Software Foo Bidco, Inc.",
                   instrument_text="First Lien Secured Debt - Term Loan", rate_text="S+600, 1.00% Floor"),
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Delayed Draw Rate S+500, 0.75% Floor Maturity Date 7/1/2030",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Delayed Draw",
                   rate_text="Rate S+500, 0.75% Floor", maturity_text="Maturity Date 7/1/2030"),
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Term Loan Interest Date S+600, 1.00% Floor",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="Interest Date S+600, 1.00% Floor"),
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Revolver Interest type S+675 1.00% Floor",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Revolver",
                   rate_text="Interest type S+675 1.00% Floor"),
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Term Loan S+361, 1.00% Floor 8/31/2028",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="S+361, 1.00% Floor", maturity_text="8/31/2028"),
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Corporate Bond 6.25%",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Corporate Bond", rate_text="6.25%"),
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Term Loan SONIA+300 Cash plus 2.25% PIK, 0.00% Floor",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="SONIA+300 Cash plus 2.25% PIK, 0.00% Floor"),
              # false positives: a letter and a plus sign with no digit is part of the instrument; a number with no percent sign is too
              case("Software Foo Bidco, Inc.  Preferred Equity - Class A+ Units", head="Software Foo Bidco, Inc.",
                   instrument_text="Preferred Equity - Class A+ Units"),
              case("Software Foo Bidco, Inc.  Common Equity - Series 2 Units", head="Software Foo Bidco, Inc.",
                   instrument_text="Common Equity - Series 2 Units"),
              # L11 fix round 1 (I1): the bare heading word Interest before a rate token starts the rate text; false positive: an
              # instrument that ends in the word Interest (no rate token after it) keeps it
              case("Software Foo Bidco, Inc.  First Lien Secured Debt - Term Loan Interest S+411, 1.00% Floor",
                   head="Software Foo Bidco, Inc.", instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="Interest S+411, 1.00% Floor"),
              case("Software Foo Bidco, Inc.  Common Equity - Membership Interest", head="Software Foo Bidco, Inc.",
                   instrument_text="Common Equity - Membership Interest"),
              # L11 fix round 1 (ruling 39): a comma that ends the head is the separator's; the inner comma stays
              case("Distributors SupplyHouse LLC, SupplyHouse LLC,  First Lien Secured Debt - Term Loan Interest Rate S+400, 0.50% Floor Maturity Date 7/1/2032",
                   head="Distributors SupplyHouse LLC, SupplyHouse LLC", instrument_text="First Lien Secured Debt - Term Loan",
                   rate_text="Interest Rate S+400, 0.50% Floor", maturity_text="Maturity Date 7/1/2032")],
             ["Software Avetta Artifact Bidco, Inc.",
              "Software Avetta Artifact Bidco, Inc.  Interest Rate S+415, 0.50% Floor",
              "Software Avetta Artifact Bidco, Inc. Investment Type"],
             f"Apollo's one format on the core text (int_label has cut the phrase Investment Type out): industry, brand and "
             f"company (the part `head`), an optional dash left where the phrase stood ('Investment Type - First Lien'), "
             f"the instrument (a lien phrase, then its own text up to the rate text), the rate text from 'Interest Rate' "
             f"and the maturity text from 'Maturity Date' ({SRC}). The head is not cut here: task L3 cuts it at the "
             f"printed heading texts (owner 2026-11-27); the 733 brand pairs and the industry list are not loaded (a "
             f"test set for L8). The wrapper's two branches, the marker or a lien phrase, are one rule. First quarter "
             f"2023-03-31; every quarter. A marker spelling int_label does not locate ('Investment PPL Acquisition LLC "
             f"Type First Lien') leaves the word Type in the head. Task L3 fix round 2: head_cut. Level 0 is cut off only where "
             f"what remains holds a word outside not_a_name (legal forms and generic words; scripts/text/q_l3f2_remainders.sql "
             f"shows the remainders: 'Finance LLC', 'Group LLC', 'SE', ', Inc.' are the start of a legal name whose brand "
             f"heading the label does not repeat, 'Cotiviti, Inc.', 'Orthrus Ltd' are names after a brand). A label whose "
             f"text after level 1 does not begin with the printed level 0 heading is left unparsed (head_brand_not_found).",
             head_cut={
                 "not_a_name": ["llc", "inc", "ltd", "limited", "lp", "llp", "plc", "corp", "corporation", "co", "company",
                                "sa", "se", "nv", "bv", "ag", "gmbh", "sas", "sasu", "l", "p", "c",
                                "group", "holdings", "holding", "advisory", "finance", "software", "therapeutics"],
                 "cases": [
                     head_case("Software Avetta Artifact Bidco, Inc.", "Software", "Avetta", "Artifact Bidco, Inc.", True),
                     head_case("Insurance Galway Galway Borrower LLC", "Insurance", "Galway", "Galway Borrower LLC", True),
                     head_case("Air Freight & Logistics PrimeFlight PrimeFlight Acquisition, LLC", "Air Freight & Logistics",
                               "Primeflight", "PrimeFlight Acquisition, LLC", True),
                     # a short real name made of no listed word keeps its cut
                     head_case("Insurance Brandco Orthrus Ltd", "Insurance", "Brandco", "Orthrus Ltd", True),
                     # the brand heading is the start of the legal name: level 0 stays in the issuer (a legal name that begins
                     # with a word equal to a heading text keeps it)
                     head_case("Chemicals Tronox Finance LLC", "Chemicals", "Tronox", "Tronox Finance LLC", False),
                     head_case("Hotels, Restaurants & Leisure Delivery Hero SE", "Hotels, Restaurants & Leisure",
                               "Delivery Hero", "Delivery Hero SE", False),
                     head_case("Professional Services PARS Group LLC", "Professional Services", "PARS", "PARS Group LLC", False),
                     # a comma after the brand heading is a separator
                     head_case("Media Astound Broadband, Radiate Holdco, LLC", "Media", "Astound Broadband", "Radiate Holdco, LLC", True),
                     head_case("Software CohnReznick", "Software", "CohnReznick", "CohnReznick", False),
                     # KNOWN WRONG CUT (the opposite failure of not_a_name, a limit and not a pass): a brand heading shorter than the legal
                     # name, whose remainder holds an unlisted word, is cut although it begins the name. The case asserts the wrong
                     # cut. Measured on real labels: tests/baseline_int_label_head_cut_over_cut.sql (6 positions: ODA LLC, Finco
                     # Germany GmbH, Parent Company LLC).
                     head_case("Media Smile Brands Inc.", "Media", "Smile", "Brands Inc.", True, known_wrong=True),
                     # the label prints a brand the heading does not, or a different industry: no cut is guessed
                     head_case("Specialty Retail Sketchers Beach Acquisition Bidco LLC", "Specialty Retail", "Skechers", None, False),
                     head_case("Insurance Galway Borrower LLC", "Health Care", "Galway", None, False),
                 ]}),
    ],
    HPS: [
        rule("whole_or_dash", "2023-03-31", "", WHOLE_CORE, ["issuer"], [" - "], DASH_CASES,
             ["Kaseya, Inc. | Hotel", "Align Precision Group, LLC | Smith and Sons"],
             f"HPS's own format on the core text: the whole core is the issuer, or the text before the LAST ' - ' is the issuer "
             f"and the text after it the instrument, where that text holds an instrument word and does not end a company name "
             f"({SRC}; production's generic parser, with the guard of the page rule: controller ruling 22, which amends ruling "
             f"14). The guard is one definition shared with the label_source rule (CUT_WORDS, TAIL_IS_NAME in "
             f"label_source_rules_to_wrappers.py). Page and label now share this heuristic, so their agreement on the cut proves "
             f"less. It cannot detect a format change by itself.",
             cut=DASH_CUT),    ],
}


# Task L6: the evidence of a rule an agent proposed and the checks accepted starts with this text (scripts/text/accepted_rules_to_wrappers.py
# AGENT_RULE_MARK; pytests/test_name_rules_accepted.py checks the two are equal). This script keeps such entries and replaces all others.
AGENT_RULE_MARK = "Agent-proposed rule (text slice L task L6)."


def is_agent_rule(entry):
    return str(entry.get("evidence", "")).startswith(AGENT_RULE_MARK)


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
        # an entry an agent proposed and the checks accepted (task L6, accepted_rules_to_wrappers.py --kind name) is kept
        kept = [e for e in rules if e.get("target") != "label_split" or is_agent_rule(e)]
        first = next((i for i, e in enumerate(rules) if e.get("target") == "label_split" and not is_agent_rule(e)), len(kept))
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
