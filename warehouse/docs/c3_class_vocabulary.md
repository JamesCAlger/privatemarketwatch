# Class vocabulary (task C3), for the owner to read

Date 2026-11-29 (fix round 1 the same day). Branch `warehouse-text-slice-c`. Sheet: `docs/c3_class_vocabulary.csv` (459 lines).
Source of the rules: `scripts/text/class_vocabulary.csv` (the file to correct). Written into the wrapper copies by
`scripts/text/class_rules_to_wrappers.py`. Sheet export: `scripts/text/q_c3_6_owner_sheet.sql` through `l8_export_list.py`.

Every distinct printed instrument text, and every heading text that holds a class word, of the five funds (all quarters) is
mapped once, per fund, to category, lien and instrument type from the C2 lists (`docs/c2_value_lists.md`). A field left empty
means "this text does not state it". I mapped from the printed text and the list definitions only. I did not look at
production's value to choose a mapping. Production's values are shown beside mine only so you can see where we differ.
No page was read by a person. Agreement with production is consistency, not correctness.

**Issuer kind (controller ruling 11).** The column `issuer_kind` says that the printed text names the issuer as a fund, joint
venture or vehicle (`fund_vehicle`), which is a statement about who issued the instrument, apart from what the instrument is. For
these rows it replaces production's reading of words in issuer names; where the text does not say it, the issuer is a company by
default.

## How to read a line

| Column | Meaning |
|---|---|
| fund, cik, source | `instrument_text`: the printed instrument cell. `heading`: a heading above the position (any level) |
| text_printed, text_key | One printed spelling, and the match key (lower case; for headings also no spaces, no "(continued)", no bracketed mark). Matching is exact on the key: a new spelling shows as unmapped, never guessed |
| positions, fair_value_latest, first_quarter, last_quarter | Published positions (after corrections, all quarters) whose text matches the line; fair value in the fund's latest quarter |
| category, lien, instrument_type | My mapping. Empty = not stated by this text |
| issuer_kind | `fund_vehicle` where the text names a fund, joint venture or vehicle as the issuer; empty otherwise |
| under_category | A condition: the line applies only under a heading of these categories. Outside them the text states nothing |
| states_no_class | true: the text is deliberately mapped to nothing (the note says why) |
| prod_*_top, prod_*_n, tie | Production's most common value on those positions (empty counted as `(empty)`) and how many distinct values it holds there. On a tie the tied values are joined by "/" and `tie` is true |
| rollup_* | My fields rolled up to production's schema through the C2 roll-up |
| positions_agree, positions_differ | Counted position by position: my fields rolled up (with the issuer kind the page gives that position) against production's value on that position. A field counts only where my line states it |
| positions_differ_company_default | The same, with the issuer always a company (before ruling 11) |
| differs_from_production, difference | `yes`: at least one position differs; `no`: compared, none differs; `not_compared`: no category, lien or type stated, or no production row. `difference` is the line's most common difference |
| unsure, unsure_other | true: I was unsure; unsure_other is the other candidate. I took the less specific value or left the field empty |
| note | Why, for anything not plain |

A heading line is compared on its own: a heading that says "Equity Investments" is compared with production's value on every
position under it, although in task C4 a cell that says preferred will refine it (ruling 8). So heading lines show differences
that the read will not have.

## Coverage

All texts are mapped: 0 unmapped, 0 conflicts, 0 dead rules, 0 class-worded headings without a rule, in every fund; 0 positions
where a conditional-only text fires no rule (`q_c3_5_coverage_counts.sql`, test `class_text_conditional_unfired`).

| Fund | Instrument lines | Instrument positions | Lines for 90 pct | Lines for 99 pct | Share in first 20 lines | Heading lines |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 185 | 21,201 | 24 | 115 | 88.5 pct | 1 |
| BCRED | 84 | 1,847 | 46 | 74 | 73.0 pct | 32 |
| Blue Owl | 65 | 10,527 | 6 | 41 | 96.3 pct | 15 |
| Apollo | 21 | 8,064 | 4 | 11 | 100 pct | 7 |
| HPS | 30 | 307 | 20 | 28 | 90.2 pct | 19 |

BCRED and HPS print the class mostly in headings. 20 Apollo positions get no category from any text: they are cash rows (money
market funds, no instrument text, under a heading carried from the company above). Their category comes from the row's cash flag
in task C4 (ruling 14).

## Differences from production, by position

Counted position by position (`q_c3_8_difference_groups.sql`); a position under several lines counts once per line. 83 lines
differ on at least one position; 54 lines are not compared; 4 lines have a tie in production's top value. The largest groups:

| Group | Lines | Positions that differ | Where it comes from | Example (not a tie) |
|---|---:|---:|---|---|
| lien First Lien vs (empty) | 4 | 1,251 | Production's own rule: it reads the lien from the instrument words, and BCRED prints none on most rows; the heading says first lien | BCRED heading "First Lien Debt": 1,122 of 11,083 differ |
| asset_category EQUITY_COMMON vs EQUITY_PREFERRED | 23 | 1,102 | The roll-up (equity_unspecified and warrants roll up to common, C2 choices 9 and 15), mostly on heading lines that the cell will refine in C4 | Blue Owl heading "Equity Investments": 289 of 911 |
| asset_category EQUITY_COMMON vs FUND | 17 | 497 | The roll-up (equity never rolls up to FUND; the issuer kind sets exposure, not asset_category) against production's reading of issuer-name words | Ares "Limited partnership interest": 118 of 328 |
| lien Second Lien vs (empty) | 3 | 317 | Production's own rule (no lien printed in the cell; production also empties the lien where it calls the row structured credit) | BCRED heading "Second Lien Debt": 258 of 833 |
| asset_category EQUITY_COMMON vs LOAN | 4 | 228 | The roll-up (structured_equity to EQUITY_COMMON, C2 choice 7) | BCRED heading "Structured Finance Obligations - Equity Instruments - non-controlled/non-affiliated": 223 of 265 |

None of the five comes from a mapping choice of mine: each line's own reading is plain from its text. Smaller groups: a heading
type (Blue Owl "delayed draw debt commitments" against production's Revolver, 135), Ares member and LLC interests against OTHER
(81), LOAN against production's EQUITY_COMMON (64: the BCRED "Structured Finance Obligations" heading 38, "Blocker Note", "Loan instrument units"), joint venture headings FUND
against OTHER (28), a lien empty against Unsecured on Ares "Subordinated certificates" (25; the issuer is now a fund vehicle by
the page, so the roll-up drops the lien; with the company default 9), production lien or type disagreeing with a printed loan text
(Ares "First lien senior secured loan" against Second Lien 19, and others below 25 each).

**Equity against FUND, before and after ruling 11** (`q_c3_10_fund_group_issuer_kind.sql`; equity cell texts on positions where
production says FUND): 466 positions; the page states fund_vehicle on 145 of them (Ares 115, BCRED 16, Blue Owl 14). asset_category
agrees on 0 before and 0 after: the roll-up gives equity in a fund vehicle EQUITY_COMMON or EQUITY_PREFERRED, never FUND, and the
seed is not changed. exposure_type agrees on 2 before and 147 after.

How the 497 above and the 466 here relate (added 2026-11-30, task C12): they are two counts of the same group, made differently, so they
are not expected to be equal. 497 is the sum of `positions_differ` over the 17 sheet lines whose most common difference is "EQUITY_COMMON
vs FUND": instrument and heading lines, and a position under two such lines counts twice. 466 counts each position once, and only
positions whose equity cell text has a rule and where production says FUND. The gap of 31 was not split further.

## The unsure list (21 lines since the owner rulings of 2026-11-30; 22 after task C12; 20 before it)

| Fund | Text | Positions | Mine | Other candidate |
|---|---|---:|---|---|
| Ares | Class A to Class I redeemable shares (9 lines) | 14 each | equity_unspecified, shares | preferred_equity |
| Ares | Loan instrument units | 13 | loan, no type (ruling 13) | equity_unspecified |
| Ares | Series E-5 Convertible Shares | 9 | equity_unspecified, shares | preferred_equity |
| Apollo | Common Equity - Special Purpose Vehicles | 1 | common_equity, other, no issuer kind | issuer_kind fund_vehicle |
| Apollo | heading AL GCX Fund VIII (a brand; added task C12) | 4 | states no class | issuer_kind fund_vehicle |
| Apollo | heading AL NGPL Fund VIII (a brand; added task C12) | 2 | states no class | issuer_kind fund_vehicle |
| BCRED | Subordinated Notes | 212 | type bond_or_note, under a structured heading only | debt_security, subordinated |
| BCRED | Units | 37 | type units, under a structured heading only | equity_unspecified |
| BCRED | Blocker Note | 14 | debt_security, bond_or_note | equity_unspecified |
| BCRED | Royalty Equity | 5 | equity_unspecified, type other (final fix wave, ruling 49; it had no type and the label filled warrant) | no type |
| Blue Owl | Unsecured facility | 45 | debt_unspecified, unsecured, other | loan |
| Blue Owl | Investment partnership | 2 | equity_unspecified, lp_or_llc_interest, no issuer kind | issuer_kind fund_vehicle |
| HPS | Subordinated Note | 4 | type bond_or_note, under a structured heading only | debt_security, subordinated |

Removed from the list by controller rulings: the BCRED "First Lien" and "Second Lien" headings (ruling 10: debt_unspecified with
the lien), the industry headings naming funds or vehicles and Blue Owl "Joint ventures" (ruling 11: issuer kind, no category),
"Vehicle Units" and "Additional Vehicle Units" (ruling 11: the text names a vehicle), Apollo "First Lien Secured Debt - Delayed
Draw" and the Blue Owl revolving commitment headings (ruling 12).

Added to the list in task C12 (2026-11-30, from the C3 re-review): the two Apollo brand headings that name a "Fund". They still state no
class (no mapping changed); the flag only puts them in front of you, with the issuer kind as the other candidate. Their rule ids changed
(the rule id hashes the whole rule, `unsure_other` included); their rule keys and every finding id did not (a states_no_class line gives
no value, so no finding uses it).

## Owner rulings of 2026-11-30 (HANDOFF rulings 53 to 56)

- Ruling 53 (owner: "Economically I believe revolvers are loans"): Apollo "First Lien Secured Debt - Revolver" (1,433 positions) and the
  two Blue Owl "revolving debt commitments" headings (130) are now category loan (were debt_unspecified, ruling 12). The controller extended
  the answer to delayed draws: Apollo "First Lien Secured Debt - Delayed Draw" (1,295) and the two Blue Owl "delayed draw debt commitments"
  headings (332) are loan too. If that extension is wrong, those lines go back to debt_unspecified. "Delayed Draw Note" stays debt_security.
- Ruling 54 (owner: "(DD)" means delayed draw): Apollo "First Lien Secured Debt - Mortgage Loan (DD)" (5 positions) takes type
  delayed_draw and leaves the unsure list.
- Ruling 55 (owner: "I believe so", asked whether "Vehicle Units" names a fund vehicle): no mapping change; the two BCRED lines keep
  issuer kind fund_vehicle.
- Ruling 56 (owner: joint ventures and fund interests are economically the same): no vocabulary line changes its category. The read
  publishes fund_interest where a page source states the fund vehicle and the line's category is equity_unspecified, common_equity or
  preferred_equity (seed `class_category.fund_vehicle_category`). This sheet rolls up each LINE's own fields, so an equity line under a
  fund-vehicle heading (for example Ares "Limited partnership interest", Blue Owl "LLC Interest") still shows EQUITY_COMMON here, while the
  published value of those positions is now FUND. The "EQUITY_COMMON vs FUND" group above is the sheet's line-level count, not what is
  published.
- Ruling 57 (owner: "fund interest, for consistency"): the Ares "Subordinated certificates" and "Subordinated notes" lines (debt_security,
  subordinated) keep their mapping; under the fund-vehicle heading the read publishes them as fund_interest with the lien held. This sheet
  still shows their line-level roll-up (LOAN).

## Choices I made that you may want to change

- Bare class letters (BCRED 17 texts, HPS 8) have only a conditional rule: clo_tranche under a structured heading, nothing elsewhere.
- BCRED and HPS "Subordinated Notes" and BCRED "Units" carry the type only, under a structured heading (the heading gives the
  category; "subordinated" is not read as a lien on CLO equity). Ares "Subordinated notes" keep the cell's reading.
- "Asset based lending and fund finance" (Blue Owl, HPS) states no issuer kind: it names the borrower's business (lending against
  assets and to funds), and loans, facilities and lenders' equity sit under it.
- Ruling 12 is applied to "<lien> Secured Debt - <form>" texts whose form is not a bond or note (Revolver, Delayed Draw). Texts whose
  form says bond or note ("Corporate Bond", "Convertible Bond", "Delayed Draw Note") stay debt_security: they say bond or note.
  (Replaced for revolvers and delayed draws by ruling 53, 2026-11-30: they are loan.)
- Money market share-class names under BCRED's cash heading state no class. No line is dated.

## What you are asked to do

Read the first 100 lines (almost all Ares positions; the sheet is sorted by fund, then positions), the first 20 lines of each
other fund, every line with `differs_from_production` = yes, and every line with `unsure` = true. Write corrections into
`scripts/text/class_vocabulary.csv` (one row per text; empty field = not stated) or tell the controller. After an edit:
`class_rules_to_wrappers.py`, `load_readings.ps1`, a build.

## What this sheet cannot show

- That a mapping is right. A line can be wrong for every position that uses it; only the C4 heading-against-cell check tests it, and only where a fund prints both (corrected 2026-11-30: this said "the checks of tasks C4 to C7"; C6 was removed and C7 was not run).
- Which value a position gets: that needs the heading and the cell together (task C4).
- Agreement with production is consistency. Production's values come partly from words in issuer names.
- Heading texts with no screen word got no rule and are not listed (industries, brands, affiliation groups).
