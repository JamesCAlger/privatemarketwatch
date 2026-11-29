# Class vocabulary (task C3), for the owner to read

Date 2026-11-29. Branch `warehouse-text-slice-c`. Sheet: `docs/c3_class_vocabulary.csv` (457 lines). Source of the rules:
`scripts/text/class_vocabulary.csv` (the file to correct). Written into the wrapper copies by
`scripts/text/class_rules_to_wrappers.py`. Sheet export: `scripts/text/q_c3_6_owner_sheet.sql` through `l8_export_list.py`.

Every distinct printed instrument text, and every heading text that holds a class word, of the five funds (all quarters) is
mapped once, per fund, to category, lien and instrument type from the C2 lists (`docs/c2_value_lists.md`). A field left empty
means "this text does not state it". I mapped from the printed text and the list definitions only. I did not look at
production's value to choose a mapping. Production's values are shown beside mine only so you can see where we differ.
No page was read by a person. Agreement with production is consistency, not correctness.

## How to read a line

| Column | Meaning |
|---|---|
| fund, cik, source | `instrument_text`: the printed instrument cell. `heading`: a heading above the position (any level) |
| text_printed, text_key | One printed spelling, and the match key (lower case; for headings also no spaces, no "(continued)", no bracketed mark). Matching is exact on the key: a new spelling shows as unmapped, never guessed |
| positions, fair_value_latest, first_quarter, last_quarter | Published positions (after corrections, all quarters) whose text matches the line; fair value in the fund's latest quarter |
| category, lien, instrument_type | My mapping. Empty = not stated by this text |
| under_category | A condition: the line applies only under a heading of these categories. Outside them the text states nothing |
| states_no_class | True: the text is deliberately mapped to nothing (the note says why) |
| prod_*_top, prod_*_n | Production's most common value on those positions (empty counted as `(empty)`) and how many distinct values it holds there |
| rollup_* | My fields rolled up to production's schema through the C2 roll-up (issuer kind: fund vehicle for fund_interest, company otherwise) |
| differs_from_production, difference | `yes`: a field I state rolls up to a value other than production's most common value. `no`: compared, equal. `not_compared`: no category (lien-only or type-only line, states_no_class), or no production row |
| unsure, unsure_other | True: I was unsure; unsure_other is the other candidate. I took the less specific value or left the field empty |
| note | Why, for anything not plain |

Lien is compared only where my line states a lien; type only where it states a type.

## Coverage

All texts are mapped: 0 unmapped, 0 conflicts, 0 dead rules, 0 class-worded headings without a rule, in every fund
(`q_c3_5_coverage_counts.sql`).

| Fund | Instrument lines | Instrument positions | Lines for 90 pct | Lines for 99 pct | Share in first 20 lines | Heading lines |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 185 | 21,201 | 24 | 115 | 88.5 pct | 1 |
| BCRED | 84 | 1,847 | 46 | 74 | 73.0 pct | 32 |
| Blue Owl | 65 | 10,527 | 6 | 41 | 96.3 pct | 15 |
| Apollo | 21 | 8,064 | 4 | 11 | 100 pct | 5 |
| HPS | 30 | 307 | 20 | 28 | 90.2 pct | 19 |

BCRED and HPS print the class mostly in headings: their 32 and 19 heading lines cover most of their positions (a position sits
under several headings, so heading positions are not summed). Counts: `q_c3_7_sheet_summary.sql`.

## Differences from production

39 lines differ (`q_c3_8_difference_groups.sql`): Ares 24, BCRED 5, Blue Owl 4, Apollo 1, HPS 5 (1,012 positions on those lines). 53 lines are not compared; 365 compared lines agree.
The three largest groups:

1. **asset_category EQUITY_COMMON (mine) vs FUND (production)**: 12 lines, 492 positions. Example: Blue Owl "LP Interest",
   177 positions. I read LP and LLC interests as equity (ruling 1, C2 choice 12); production calls part of them FUND from words
   in the issuer name. Whether the issuer is a fund is the issuer kind (task C10), not the text.
2. **asset_category EQUITY_COMMON vs LOAN**: 2 lines, 268 positions. Example: BCRED heading "Structured Finance Obligations -
   Equity Instruments - non-controlled/non-affiliated", 265 positions. The heading says structured equity, which rolls up to
   EQUITY_COMMON (C2 choice 7); production holds LOAN on most of them.
3. **asset_category EQUITY_COMMON vs EQUITY_PREFERRED**: 14 lines, 128 positions. Example: Ares "Warrant to purchase shares of
   Series C preferred stock", 28 positions. A warrant is a warrant whatever it buys (C2 choice 9); production reads "preferred".

The rest: Ares "Member interest" and LLC texts vs OTHER (3 lines, 67); "Loan instrument units" and "Blocker Note" vs EQUITY_COMMON
(2 lines, 27); joint venture headings FUND vs OTHER (3 lines, 20); Ares "Subordinated notes" lien Unsecured vs empty (7); Blue
Owl "multi-draw term loan" Delayed Draw vs Term Loan (2); Ares "Senior secured notes" no lien vs First Lien (1).

## The unsure list (29 lines)

| Fund | Text | Positions | Mine | Other candidate |
|---|---|---:|---|---|
| Ares | Investment Funds and Vehicles (heading) | 228 | states no class (an industry heading) | fund_interest |
| Ares | Class A to Class I redeemable shares (9 lines) | 14 each | equity_unspecified, shares | preferred_equity |
| Ares | Loan instrument units | 13 | loan, units | equity_unspecified |
| Ares | Series E-5 Convertible Shares | 9 | equity_unspecified, shares | preferred_equity |
| Apollo | First Lien Secured Debt - Delayed Draw | 1,295 | debt_unspecified, first_lien, delayed_draw | loan |
| Apollo | First Lien Secured Debt - Mortgage Loan (DD) | 5 | loan, first_lien, no type | type delayed_draw |
| Apollo | Common Equity - Special Purpose Vehicles | 1 | common_equity, other | fund_interest |
| BCRED | First Lien (heading) | 810 | lien first_lien only | debt_unspecified |
| BCRED | Second Lien (heading) | 41 | lien second_lien only | debt_unspecified |
| BCRED | Subordinated Notes | 212 | type bond_or_note, under a structured heading only | debt_security, subordinated |
| BCRED | Units | 37 | type units, under a structured heading only | equity_unspecified |
| BCRED | Vehicle Units, Additional Vehicle Units | 16, 15 | equity_unspecified, units | fund_interest |
| BCRED | Blocker Note | 14 | debt_security, bond_or_note | equity_unspecified |
| BCRED | Royalty Equity | 5 | equity_unspecified, no type | type other |
| Blue Owl | Non-controlled/non-affiliated - revolving debt commitments (heading; and the affiliated one) | 129, 1 | debt_unspecified, revolver | loan |
| Blue Owl | Unsecured facility | 45 | debt_unspecified, unsecured, other | loan |
| Blue Owl | Investment partnership | 2 | equity_unspecified, lp_or_llc_interest | fund_interest |
| Blue Owl | Investment funds & vehicles (heading) | 1 | states no class | fund_interest |
| HPS | Subordinated Note | 4 | type bond_or_note, under a structured heading only | debt_security, subordinated |

Two of these are definitional, not about one text, and are yours or the controller's to decide:
- "First Lien" and "Second Lien" headings. The C2 sheet (section 5) says a heading that states a lien and no category gives the
  lien only. The debt_unspecified definition (ruling 5) says "names a debt class without saying loan, bond or note", which these
  do. I built what section 5 says.
- Industry headings that name funds or vehicles ("Investment Funds and Vehicles"). I read them as the issuer's industry (the issuer
  kind, task C10). Reading them as fund_interest would, with the class heading leading, make the Ares subordinated certificates
  and loans under that heading fund interests.

## Choices I made that you may want to change

- Bare class letters (BCRED 17 texts, HPS 8: "Class E", "Class ER", "Class A") have only a conditional rule: clo_tranche under a
  structured heading (any of the three structured categories), nothing elsewhere. Today they appear only under structured headings.
- BCRED and HPS "Subordinated Notes" and BCRED "Units" are printed only under structured headings. I gave them a conditional
  rule with the type only, so the heading gives the category and "subordinated" is not read as a lien on CLO equity. Ares
  "Subordinated notes" (no structured heading in that fund) keep the cell's reading: debt_security, subordinated.
- Share-class names of money market funds under BCRED's cash heading ("Class I", "Premier Class", "Investor Class") state no class.
- Headings that combine a class with an affiliation phrase have a line each (no pattern strips the affiliation).
- Headings that state a form ("delayed draw debt commitments", "revolving debt commitments") carry the type. The cell leads for
  type (owner answer 1), so the heading's type is used only where the cell is silent.
- "Equity and other" headings and their affiliation variants: equity_unspecified (controller ruling 9).
- No line is dated: I found no text whose meaning changes inside one fund.

## What you are asked to do

Read the first 100 lines (they hold almost all Ares positions; the sheet is sorted by fund, then positions), the first 20 lines of
each other fund, every line with `differs_from_production` = yes, and every line with `unsure` = True. Write corrections into
`scripts/text/class_vocabulary.csv` (one row per text; empty field = not stated) or tell the controller. After an edit:
`class_rules_to_wrappers.py`, `load_readings.ps1`, a build.

## What this sheet cannot show

- That a mapping is right. A line can be wrong for every position that uses it; the checks of tasks C4 to C7 test it against the
  other page source, the label, the fund's subtotals and a second reader.
- Which value a position gets. That needs the heading and the cell together (task C4); here a conditional line counts all
  positions that print its text.
- Agreement with production is consistency. Production's values come partly from words in issuer names.
- Heading texts with no class word were not given rules and are not listed (industries, brands, affiliation groups). A class
  stated in words outside the screen list (for example "Asset Backed Securities", an Apollo industry heading) is not seen.
