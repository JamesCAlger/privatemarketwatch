# Baseline, text slice I (industry), 2026-12-02

## Task I0: measurement only

Measured 2026-12-07 on `target/warehouse.duckdb` (full build of this branch's base, made 2026-12-07). No model, no rule, no
build. Queries are in `warehouse/scripts/text/q_i0_*.sql`. Run them from `warehouse/` with
`.venv/Scripts/python.exe scripts/slice5/run_sql_db.py target/warehouse.duckdb <file> <max_rows>` (read-only). The three
list CSVs are written by `scripts/text/i0_export_lists.py target/warehouse.duckdb`. `q_i0_25` and `q_i0_26` read two of
those CSVs, so run the export first.

Agreement of two readings here (heading, label, tagged member, production, a correction) is consistency, not correctness.
The same filer types the heading, the member and the label. No page was read by a person. Where a text is called "not an
industry", or a member is said to name a heading, that is a word or string test, listed for checking. It is not a rule.

**Population.** Positions published after corrections (`int_row_corrected.is_published`), all quarters, five funds
(`q_i0_9`):

| Fund | Published | Quarters | First | Last | Printed row | Placed after corrections | With a production row |
|---|---:|---:|---|---|---:|---:|---:|
| Ares | 21,201 | 17 | 2022-09-30 | 2026-09-30 | 21,191 | 10 | 19,777 |
| BCRED | 15,530 | 16 | 2022-09-30 | 2026-06-30 | 15,530 | 0 | 15,499 |
| Blue Owl | 10,527 | 15 | 2023-03-31 | 2026-09-30 | 10,527 | 0 | 9,719 |
| Apollo | 8,084 | 15 | 2023-03-31 | 2026-09-30 | 8,034 | 50 | 7,298 |
| HPS | 8,442 | 14 | 2023-03-31 | 2026-06-30 | 8,442 | 0 | 8,442 |

Production (`stg_holdings`) ends at 2026-06-30, so 2026-09-30 positions have no production value.

**Text cleaning used throughout** (q_i0_10 onward): remove trailing footnote marks such as "(24)", then " (continued)"
(any case, including the typo "(continued0"), then footnote marks again, and collapse white space. Texts are grouped
case-folded, and the commonest cased form is shown.

### Against the plan's "What was measured" table (2026-12-02)

| Plan row | Plan | Today | Query | Why different |
|---|---|---|---|---|
| 1 Industry level, pct equal to production | Ares 93.3, BCRED 60.3, Blue Owl 73.5, Apollo L1 90.2, HPS 97.1 | same | q_i0_1 | |
| 3 Distinct texts at the industry level | 42, 93, 43, 70, 90 | same (raw, case-folded); after cleaning BCRED 69, others unchanged | q_i0_1, q_i0_11 | The 93 includes the "(continued)" forms |
| 4 Industry blocks | Ares 390 tie, 4 not | Ares 391 tie, 4 not; BCRED 1,073 / 28; Blue Owl 794; Apollo 328 / 2 (6 filings); HPS 220 tie, 666 no membership | q_i0_5 | Ares +1 block: not established (no copy of the 2026-12-02 database) |
| 4 Positions in a tied industry block | Ares 21,039; BCRED 13,542 of 15,531 | Ares 21,045 of 21,201; BCRED 13,542 of 15,530; Blue Owl 8,253 of 10,527; Apollo 4,369 of 8,084; HPS 1,680 of 8,442 | q_i0_5, q_i0_9 | Ares +6 and BCRED -1 published: rebuilt since; the rows cannot be named without the old database |
| 5 Apollo label | 7,835 equal, 179 heading only | same | q_i0_7 | |
| 6 Production industry fill | 19,771/19,779 ... 8,433/8,442 | same | q_i0_2 | |
| 7 Texts with more than one production sector | Ares 2 (914), Blue Owl 3 (352), Apollo 1 (5), HPS 19 (4,694), BCRED 0 | same | q_i0_2 | |
| 8 Industry corrections | Apollo 101 (22 values), HPS 227 (1 value), deferred | same | q_i0_6 | |
| Owner answer 4 table | Blue Owl commitments 2,271 / 2,237 / 2,250 / 17, etc. | same for all six rows | q_i0_8 | |

Apollo industry blocks still sit in 6 filings. Either PR 27's dated rule is not in this build, or it does not add Apollo
blocks. This task cannot tell which.

## 1. Heading texts at each level, and the dated layout

Queries: `q_i0_1_heading_levels.sql` (per level), `q_i0_10_level_by_quarter.sql` (per quarter and level),
`q_i0_11_heading_inventory.sql` (CSV `docs/i0_heading_texts.csv`, 1,060 rows: every text at every level, with positions,
first and last quarter, quarters, production rows, equal to production, and production's commonest industry),
`q_i0_12_layout_by_quarter.sql` (texts new or gone per quarter, and table signatures), `q_i0_19_heading_vs_production_clean.sql`
(differences from production after cleaning), `q_i0_14_industry_level_totals.sql` (the sum check).

Positions with a heading at each level, and distinct cleaned texts (q_i0_1, q_i0_11):

| Fund | Level 0 | Level 1 | Level 2 |
|---|---|---|---|
| Ares | 21,181 positions, 42 texts | none | none |
| BCRED | 15,530, 69 | 15,336, 24 | 15,406, 13 |
| Blue Owl | 10,527, 43 | 8,256, 3 | 8,256, 3 |
| Apollo | 8,014, 677 (brand) | 8,014, 70 | none |
| HPS | 8,442, 90 | 8,442, 18 | 8,396, 8 |

**Which level is industry.** For each quarter, take the share of positions whose heading equals production's industry
(q_i0_10; quarters with production rows). Ares level 0 is 100.0 pct in every quarter. BCRED level 0 is 90.2 to 99.8 pct.
Blue Owl level 0 is 99.7 to 100 pct through 2024-09-30 and 60.6 to 69.3 pct from 2024-12-31. Apollo level 1 is 100.0 pct
in every quarter and level 0 is 0.0. HPS level 0 is 95.8 to 99.6 pct. Every other level is 0 to 3.3 pct. The industry
level never moves between levels. What changes over time is the vocabulary, and the non-industry sections that share the
level:

| Fund | Level | From | To | What the level holds (q_i0_10, q_i0_11, q_i0_12) |
|---|---|---|---|---|
| Ares | 0 | 2022-09-30 | 2022-12-31 | industry, "&" spelling ("Software & Services") |
| Ares | 0 | 2023-03-31 | 2024-09-30 | industry, "and" spelling (11 texts renamed at 2023-03-31, 614 positions) |
| Ares | 0 | 2024-12-31 | 2026-09-30 | industry, renamed list (6 new and 7 gone at 2024-12-31, 305 positions; e.g. "Health Care Services" becomes "Health Care Equipment and Services"). Four "&" forms come back in 2025-09-30 (three) and 2025-12-31 (one) |
| BCRED | 0 | 2022-09-30 | 2022-12-31 | industry, plus the class section "Structured Finance Obligations" (133 positions), joint ventures and cash |
| BCRED | 0 | 2023-03-31 | 2026-06-30 | industry, plus joint ventures and cash. "Financial Services" replaces "Diversified Financial Services" from 2024-09-30. Table signature changes at 2023-03-31, 2023-06-30 and 2024-09-30 do not change the level |
| Blue Owl | 0 | 2023-03-31 | 2024-09-30 | industry, plus "Joint ventures" from 2023-06-30 |
| Blue Owl | 0 | 2024-12-31 | 2026-09-30 | industry in the main table, plus a second table (commitments, its own signature) whose level 0 is affiliation plus commitment kind (section 2) |
| Apollo | 1 | 2023-03-31 | 2026-09-30 | industry (level 0 is the company group). One signature change at 2025-12-31 does not change the level |
| HPS | 0 | 2023-03-31 | 2025-09-30 | industry, its own non-GICS list ("Software and Computer Services", "Non-life Insurance"), plus "Structured Finance Investments" and joint ventures |
| HPS | 0 | 2025-12-31 | 2026-06-30 | industry, GICS list (48 new texts and 31 gone at 2025-12-31, 736 positions), plus "Structured Finance Investments" (2025-12-31), "Structured Finance" (from 2026-03-31) and joint ventures. One table signature across all 14 quarters |

Largest texts at the industry level (positions; q_i0_11, full list in the CSV):
- Ares: Software and Services 3,895; Commercial and Professional Services 2,466; Consumer Services 1,837; Financial Services 1,251; Health Care Services 1,166.
- BCRED: Software 2,658; Health Care Providers & Services 1,272; Financial Services 1,220; Professional Services 1,152; Commercial Services & Supplies 889.
- Blue Owl: Non-controlled/non-affiliated - debt commitments 1,762 (not an industry); Internet software and services 1,420; Healthcare providers and services 858; Insurance 748; Healthcare technology 503.
- Apollo (level 1): Software 993; Commercial Services & Supplies 624; Health Care Providers & Services 598; Financial Services 452; Insurance 363.
- HPS: Software and Computer Services 1,094; Industrial Support Services 669; Health Care Providers 528; Software 420; Non-life Insurance 413.

**Production's industry on these rows** (q_i0_19, after cleaning, positions with a production row). Ares and Apollo have
no position where a printed industry heading differs from production. Their 20 and 68 differences are positions with no
heading at the level (section 5). BCRED has 262 differences: 98 "Financial Services" positions at 2024-12-31 where
production has no industry, plus 133 structured finance and 31 joint venture positions. Blue Owl has 1,980, all of them
commitments or joint-venture positions. HPS has 244, all of them structured finance or joint-venture positions. Before
cleaning, BCRED's misses were mostly "(continued)" (q_i0_3: "Software (continued)" alone is 1,844 positions).

**Sum check** (q_i0_14). Positions with a heading at the industry level plus positions without one equal the published
positions, with `sum_check` 0 for every fund: Ares 21,181 + 20 = 21,201; BCRED 15,530 + 0; Blue Owl 10,527 + 0; Apollo
8,014 + 70 = 8,084; HPS 8,442 + 0.

What this cannot show: whether a printed heading names the company's real industry. Production's industry came from the
same headings, so agreeing with it is consistency only.

## 2. Texts at the industry level that are not industries

Queries: `q_i0_13_non_industry_texts.sql` (list), `q_i0_14_industry_level_totals.sql` (sum), `q_i0_8_non_industry_sections.sql`
(other evidence for the same issuer). The kinds come from a word pattern on the cleaned text: "commitment", "joint
venture", "structured finance", "cash". I read every text at the industry level in `i0_heading_texts.csv`, and no other
non-industry text appears there.

| Fund | Kind | Text | Positions | First | Last | Production row | Production has an industry |
|---|---|---|---:|---|---|---:|---:|
| BCRED | structured finance | Structured Finance Obligations | 133 | 2022-09-30 | 2022-12-31 | 133 | 133 |
| BCRED | joint venture | Investments in Joint Ventures | 24 | 2022-12-31 | 2026-06-30 | 24 | 24 |
| BCRED | joint venture | Investment in Joint Venture | 7 | 2022-09-30 | 2024-06-30 | 7 | 7 |
| BCRED | cash | Cash and Cash Equivalents | 30 | 2022-09-30 | 2026-06-30 | 0 | 0 |
| Blue Owl | commitments | Non-controlled/non-affiliated - debt commitments | 1,762 | 2025-06-30 | 2026-09-30 | 1,461 | 13 |
| Blue Owl | commitments | Non-controlled/non-affiliated - revolving debt commitments | 263 | 2024-12-31 | 2025-03-31 | 263 | 2 |
| Blue Owl | commitments | Non-controlled/non-affiliated - delayed draw debt commitments | 195 | 2024-12-31 | 2025-03-31 | 195 | 2 |
| Blue Owl | commitments | Non-controlled/non-affiliated - equity commitments | 17 | 2025-12-31 | 2026-09-30 | 11 | 0 |
| Blue Owl | commitments | Non-controlled/affiliated - debt commitments | 12 | 2025-06-30 | 2026-09-30 | 10 | 0 |
| Blue Owl | commitments | Controlled/affiliated - equity commitments | 11 | 2025-12-31 | 2026-09-30 | 7 | 0 |
| Blue Owl | commitments | Controlled/affiliated - debt commitments | 4 | 2025-12-31 | 2026-09-30 | 3 | 0 |
| Blue Owl | commitments | Non-controlled/affiliated - equity commitments | 3 | 2025-12-31 | 2026-09-30 | 2 | 0 |
| Blue Owl | commitments | Non-controlled/affiliated - revolving debt commitments | 2 | 2024-12-31 | 2025-03-31 | 2 | 0 |
| Blue Owl | commitments | Non-controlled/affiliated - delayed draw debt commitments | 2 | 2024-12-31 | 2025-03-31 | 2 | 0 |
| Blue Owl | joint venture | Joint ventures | 27 | 2023-06-30 | 2026-09-30 | 24 | 0 |
| HPS | structured finance | Structured Finance Investments | 229 | 2023-03-31 | 2025-12-31 | 229 | 229 |
| HPS | structured finance | Structured Finance | 41 | 2026-03-31 | 2026-06-30 | 41 | 41 |
| HPS | joint venture | Investments in Joint Ventures | 9 | 2024-06-30 | 2026-06-30 | 9 | 0 |
| HPS | joint venture | Investments in Joint Ventures - Controlled/Affiliated | 2 | 2023-12-31 | 2024-03-31 | 2 | 2 |

Blue Owl's commitment forms: 10 texts. They combine three affiliations (non-controlled/non-affiliated,
non-controlled/affiliated, controlled/affiliated) with four commitment kinds: "debt commitments" (from 2025-06-30),
"equity commitments" (from 2025-12-31), and "revolving debt commitments" and "delayed draw debt commitments" (2024-12-31
and 2025-03-31 only). Footnote marks are removed before grouping. Ares and Apollo print no non-industry section at the
industry level. Apollo's cash rows sit below the industry blocks with no heading (section 5).

Production holds an industry on the HPS structured finance rows (q_i0_19): "Structured Finance" on 227 rows (the 227
corrections of section 6), "Telecommunications Service Providers" on 37 and "Software" on 6. On BCRED's 133 structured
finance rows it holds a company industry (e.g. Trading Companies & Distributors 67). On BCRED's joint-venture rows it holds
"Specialty Retail" (31).

**Borderline texts** (also from q_i0_13). These name a kind of financing or vehicle, and production holds each of them as
the industry on every row it has: Ares "Investment Funds and Vehicles" 228; Blue Owl "Asset based lending and fund
finance" 110 and "Investment funds & vehicles" 1; Apollo "Asset Backed Securities" 10, "Special Purpose Entity" 9 and
"Financing" 5; HPS "Asset Based Lending and Fund Finance" 30. Apollo's three are its `printed_industry_labels` (section 4).
A rule decision for the owner (task I1).

**Sum check** (q_i0_14), with `sum_check` 0 for every fund:

| Fund | Published | Industry | Borderline | Commitments | Joint venture | Structured finance | Cash | No heading |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 20,953 | 228 | 0 | 0 | 0 | 0 | 20 |
| BCRED | 15,530 | 15,336 | 0 | 0 | 31 | 133 | 30 | 0 |
| Blue Owl | 10,527 | 8,118 | 111 | 2,271 | 27 | 0 | 0 | 0 |
| Apollo | 8,084 | 7,990 | 24 | 0 | 0 | 0 | 0 | 70 |
| HPS | 8,442 | 8,131 | 30 | 0 | 11 | 270 | 0 | 0 |

Other evidence for the same issuer (q_i0_8) reproduces the owner-answer-4 table exactly.

What this cannot show: whether a text the pattern calls an industry is one, for example "Investment Funds and Vehicles".
Nor can it show whether a section heading was left open past its last row, which would give the next rows the wrong
section.

## 3. Tagged industry subtotals

Queries: `q_i0_5_industry_blocks.sql` (blocks by status), `q_i0_18_industry_subtotal_pairs.sql` (CSV
`docs/i0_industry_subtotal_members.csv`, 435 rows: fund, status, member, heading, names_heading, blocks, quarters, other
axes, printed label), `q_i0_25_industry_subtotal_summary.sql` (summary of the CSV).

Axis. Every industry block (`int_block_check.innermost_kind = 'industry'`) has one member on
`us-gaap:EquitySecuritiesByIndustryAxis`. The other axes on the same context (q_i0_18 `other_axes`, one example per
pair) are InvestmentTypeAxis (BCRED, Blue Owl, HPS) and InvestmentIssuerAffiliationAxis (BCRED, Blue Owl, Apollo, HPS).
Ares tags industry alone.

Heading above the block: the nearest heading at the fund's industry level at or above the block's open row. HPS's 666
unlabelled subtotals have no open row, so the heading is taken from above their total row. `names_heading` is a string
test on the member's local name (prefix, "Member" and a trailing "Sector" removed) against the heading. Both are reduced
to letters and digits with "and" removed.

| Fund | Status | Blocks | Member equals heading | Contains | Differs |
|---|---|---:|---:|---:|---:|
| Ares | ties | 391 | 355 | 26 | 10 |
| Ares | not tied | 4 | 1 | 0 | 3 |
| BCRED | ties | 1,073 | 991 | 50 | 32 |
| BCRED | not tied | 28 | 26 | 2 | 0 |
| Blue Owl | ties | 794 | 673 | 95 | 26 |
| Apollo | ties | 328 | 325 | 0 | 3 |
| Apollo | not tied | 2 | 2 | 0 | 0 |
| HPS | ties | 220 | 211 | 4 | 5 |
| HPS | no membership | 666 | 333 | 218 | 115 |

"Contains" is mostly a generic us-gaap sector member inside a longer heading, for example `HealthcareSectorMember` over
"Health Care Services". My reading of the "differs" rows (all are in the CSV):

- Same industry under another name (string test only): BCRED `AutomotiveSector` over "Auto Components" or "Automobile
  Components" (12) and `ContainerAndPackagingSector` over "Containers & Packaging" (16). Blue Owl
  `ContainerAndPackagingSector` (22). HPS `CommercialAndIndustrialSector` over "Commercial Services & Supplies" (2 tied,
  1 unlabelled). HPS unlabelled, where a us-gaap sector member sits over an HPS non-GICS name: Automotive over
  "Automobiles and Parts" 12, CommercialAndIndustrial over "Industrial Support Services" 48, Energy over "Electricity" 6,
  FinancialServices over "Finance and Credit Services" 11, FoodAndBeverage over "Food Producers" 11,
  PharmaceuticalAndBiotechnology over "Pharmaceuticals and Biotechnology" 15 (the singular breaks the string test),
  Utility over "Gas, Water and Multi-utilities" 11.
- Member names a company: Ares, 5 members on the industry axis (VPROP, WRE Sports, A365RM Holdco, A760203 N.B. LTD., Opal
  Fuels), 7 blocks, 3 of them not tied. Apollo `NARSMember` under "Transportation Infrastructure" (2). One of these
  (Ares `A365RMHoldcoLLCMember`, 2026-06-30) closes the "Technology Hardware and Equipment" heading early (section 5).
- Member keeps an older industry name: Ares `RetailingAndDistribution` (4) and `ConsumerStaplesDistributionAndRetail` (1)
  over "Consumer Distribution and Retail", and `PowerGeneration` over "Independent Power and Renewable Electricity
  Producers" (1).
- Member names a different industry (a block opened in the wrong place, or a tagging error; not decided here): BCRED
  Airlines over "Auto Components" (2025-03-31), BroadlineRetail over "Building Products" (2025-12-31), ITServices over
  "Professional Services" (2024-12-31), Media over "Wireless Telecommunication Services" (2026-06-30, open row heading
  "First Lien Debt - non-controlled/affiliated"). Blue Owl Education over "Specialty retail" (2025-03-31, open row "Debt
  Investments(5)") and Retail over "Telecommunications" (3, 2026-03-31 to 2026-09-30). Apollo SpecializedREITs over
  "Special Purpose Entity" (2025-09-30). HPS CommercialAndIndustrial over "Software and Computer Services" (3, 2023-09-30
  to 2024-03-31, open row "Second Lien Debt - Non-Controlled/Affiliated").

HPS's 666 unlabelled subtotals cover 102 (member, heading) pairs in 12 filings (q_i0_18, q_i0_5), all from 2023-03-31 to
2025-12-31. In 551 blocks (333 equal, 218 contains) the member and the heading above match by string. Under the non-GICS
list, matching the other 115 by member needs a member-to-heading table (task I3, owner answer 3).

What this cannot show: whether a tied block's rows are the right rows. Offsetting errors can tie. Nor can it show whether
a member that matches the heading by string means the same industry, or whether a "differs" pair is the filer's error or
this layer's block placement.

## 4. Existing wrapper rules (spec 19-T7)

Queries: `q_i0_20_wrapper_industry_rules.sql` (one row per listed text, with coverage) and `q_i0_24_wrapper_rule_totals.sql`
(totals). Source: the wrapper copies `warehouse/wrappers/<cik>.json`, read only. Ares, BCRED and Blue Owl have none of
these keys.

| Fund | Rule | What it holds | Published positions whose industry heading is in it | Production rows |
|---|---|---|---:|---:|
| Apollo | `source_encodings.printed_industry_labels` | 3 texts: "Asset Backed Securities", "Special Purpose Entity", "Financing" | 24 of 8,084 | 24 |
| Apollo | `staging.extra_industry_labels` | 16 industry texts the label parser also recognises (e.g. "Financial Services" 452 positions, "Personal Care Products" 158; includes the 3 above) | 1,156 of 8,084 | 1,065 |
| Apollo | `dispatch.industry_from_identifier_re` (also present, not in the brief) | a pattern that reads the industry from the start of the member text | n/a | 7,213 match, 7,202 of them with extracted_industry equal to the captured text |
| HPS | `source_encodings.printed_industry_labels` | 35 texts: the non-GICS list ("Software and Computer Services" 1,094 positions, "Industrial Support Services" 669, ...) and "Structured Finance" | 5,530 of 8,442 | 5,755 |
| HPS | `source_encodings.gics_industry_carry_back` | ["through 2025-09-30"]: a company's later GICS heading is carried back to its rows on or before that date | 6,008 positions dated on or before 2025-09-30 (scope only) | 6,008 rows in scope |

In production, `printed_industry_labels` keeps these texts as the industry where a filing's labels mostly do not map to
GICS (`pipeline/unified_holdings.py`, `_apply_printed_industry`). The carry-back changes `gics_sub_industry`, never the
industry text. The files cannot show how many of the 6,008 rows the carry-back changed (section 7). For HPS "Structured
Finance", production has 227 rows against 41 positions under that heading. Those 227 are the corrected rows of section 6:
190 sit under "Structured Finance Investments" and 37 under "Structured Finance". The other 4 "Structured Finance"
positions have "Software" in production (q_i0_19). Text slice C counted 5,719 HPS
positions for the same 35 texts (`baseline_text_class_2026-11-29.md`, section 3). That count was not re-run on its own
basis, so the difference from 5,530 is not explained here.

What this cannot show: whether any listed text is right as an industry, or what production would do without the rule.

## 5. Positions with no heading at the industry level

Queries: `q_i0_15_no_heading.sql` (per fund, quarter and case), `q_i0_16_corrected_page_headings.sql` (the positions
placed after corrections), `q_i0_17_no_heading_rows.sql` (printed rows with no heading at any level),
`q_i0_4_ares_close_rows.sql` (the Ares 2026-06-30 cause), `q_i0_14_industry_level_totals.sql` (sum).

Only Ares (20) and Apollo (70) have positions with no heading at the industry level. BCRED, Blue Owl and HPS have none.
Per quarter (q_i0_15):

| Fund | Quarter | Placed after corrections | Printed, no heading at any level |
|---|---|---:|---:|
| Ares | 2022-09-30 | 2 | 0 |
| Ares | 2023-03-31 | 0 | 1 |
| Ares | 2025-03-31 | 4 | 0 |
| Ares | 2025-06-30 | 4 | 0 |
| Ares | 2026-06-30 | 0 | 9 |
| Apollo | 2023-03-31 to 2026-09-30 (15 quarters) | 50 (1 to 6 a quarter, none in 2026-09-30) | 20 (1 to 3 a quarter, every quarter except 2024-03-31) |

Totals: Ares 10 + 10 = 20; Apollo 50 + 20 = 70. These equal the "no heading" column of q_i0_14. No position has headings
at other levels but none at the industry level.

**The 60 positions placed after corrections** (`int_name_corrected_page_cell`: Ares 10, Apollo 50). `int_position_heading`
holds positions of `int_page_position` only. Running its own rule on the placed row (q_i0_16) gives all 60 a heading at
the industry level. In each case it is the nearest heading at that level, and no reset or close drops it. 52 equal
production's industry. The other 8 are Ares rows in 2025-03-31 and 2025-06-30 where production has a row but no
industry. Task I2 can read them through the same rule (pattern of L11 part B).

**The 30 printed rows with no heading at any level** (q_i0_17):
- Apollo 20: money-market and cash-equivalent rows (State Street, Goldman Sachs Financial Square, US Bank) printed after
  the last industry block. Production's industry on 10 of them is the company group above, not an industry ("Swissport"
  3, "GAT" 2, "GSI" 4, "Alliance Ground International" 1). On 8 it is empty, and the 2 rows of 2026-09-30 have no
  production row. A company group is not an industry, which matters for task I7.
- Ares 2026-06-30, 9 rows (2105 to 2114): the heading "Technology Hardware and Equipment" (row 2101) is dropped by a
  total row at 2104, read as a level-0 close (`kind_level`). That total's context carries the company member
  `arcc:A365RMHoldcoLLCMember` on the industry axis (q_i0_4). This is a company subtotal tagged as an industry, so the
  close is wrong for these 9 rows. Production has "Technology Hardware and Equipment" on all 9. This is a defect of the
  totals layer's close rule (slice T4), not a missing heading. Not fixed here.
- Ares 2023-03-31, 1 row in a second schedule (schedule 2) that has no headings at all. Production: "Consumer Services".

What this cannot show: whether a heading the rule finds for a placed or closed row is the right one. It is only the
nearest one.

## 6. Industry corrections

Queries: `q_i0_6_industry_corrections.sql` (by store and outcome), `q_i0_23_industry_corrections.sql` (CSV
`docs/i0_industry_corrections.csv`, 328 rows: one per correction, with key, status, heading and production value),
`q_i0_26_industry_corrections_summary.sql` (summary).

Status today: all 328 are screen `deferred` / `field_not_held`, and `int_correction_application` gives `deferred`. Every
target is a published position. No sector corrections exist (q_i0_6 also matches "gics" and "sector": no rows).

| Fund | Store | Key | Corrections | Values | Equal to the printed heading | Differ | No heading | Equal to production |
|---|---|---|---:|---:|---:|---:|---:|---:|
| Apollo | row_corrections | identifier_native | 100 | 22 | 100 | 0 | 0 | 100 |
| Apollo | row_corrections | production_bridge (target unresolved by the screen) | 1 | 1 ("Entertainment") | 0 | 0 | 1 | 1 |
| HPS | row_corrections_by_context | context | 227 | 1 ("Structured Finance") | 37 | 190 | 0 | 227 |

Apollo by value (q_i0_26): Health Care Providers & Services 23, Electrical Equipment 22, Asset Backed Securities 10,
Special Purpose Entity 9, Specialty Retail 8, Financing 5, Machinery 3, then 15 values with 1 or 2 each. The one with no
heading is a position placed after corrections (2025-03-31). Its placed row's heading is "Entertainment" (q_i0_16), which
equals the value.

HPS: the 190 that differ all sit under "Structured Finance Investments" (2023-03-31 to 2025-12-31). The value is
"Structured Finance", so the two differ only by the word "Investments". The 37 that agree sit under "Structured Finance"
(2026-03-31 on). Under owner answer 5, the 190 are listed with both values and not applied.

Every value equals production's value, so production cannot test the corrections. Only the printed heading can.

What this cannot show: whether a correction was right. Agreeing with the heading is consistency. HPS's "Structured
Finance" is a section name, not an industry, whichever form is printed.

## 7. Production's two GICS paths

Queries: `q_i0_2_production_sector.sql` (fill and multi-sector texts), `q_i0_21_production_gics_paths.sql` (path per row),
`q_i0_22_gics_path_texts.sql` (the texts behind each path). Read only: `data/output/gics_label_cache.csv`,
`data/output/company_gics_cache.csv`, `data/reference/gics_hierarchy.json`. The caches are today's files and may have
changed since the production build behind `stg_holdings`.

How production sets it (`pipeline/unified_holdings.py`): first the company path sets `gics_sub_industry` from
`company_gics_cache.csv`, by normalised issuer name. Then the label path replaces it wherever `extracted_industry` maps
(alias table, exact GICS name, `gics_label_cache.csv`). Then the HPS carry-back runs. `gics_sector` is the sector of the
sub-industry in the hierarchy file on every row: `sector_matches_sub` equals `with_sub` and the mismatch count is 0. So
whichever path set the sub-industry also set the sector. The output keeps no column saying which path ran. The query
rebuilds both candidates and assigns a path per row (rules in its header). "Inferred" means the path is read from a
pattern, not reproduced: every row of a text carrying one sub-industry across two or more issuers points to the label
path, and a text carrying several points to the company path.

Production rows (not `underlying_schedule`):

| Fund | Rows | With sub-industry | Label, reproduced | Label, inferred | Company, reproduced | Company, inferred | Cannot tell | None |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 19,779 | 18,643 | 10,873 | 7,639 | 126 | 5 | 0 | 1,136 |
| BCRED | 15,499 | 15,415 | 13,876 | 1,454 | 26 | 22 | 37 | 84 |
| Blue Owl | 9,719 | 9,434 | 3,277 | 4,099 | 2,003 | 54 | 1 | 285 |
| Apollo | 7,298 | 7,270 | 6,311 | 945 | 9 | 5 | 0 | 28 |
| HPS | 8,442 | 8,015 | 2,932 | 304 | 1,710 | 3,003 | 66 | 427 |

- Label path set the sector on most rows of Ares (18,512 of 18,643), BCRED (15,330 of 15,415) and Apollo (7,256 of
  7,270). On Blue Owl it set 7,376 of 9,434, and the company path most of the other 2,057. Of those, 1,723 are rows where
  production has no industry text (q_i0_22). The commitments rows are where Blue Owl's production rows lack an industry
  (section 2), but this query does not join to headings, so it does not confirm that all 1,723 are commitments.
- HPS: the company path set 4,713 of 8,015 (q_i0_21). 4,680 of those rows are dated on or before 2025-09-30, when HPS
  printed its non-GICS list, so the carry-back may have set some of them. The files cannot separate carry-back from
  company path.
- "Inferred" rows are counted, not proven. The label path's alias table is Python code and is not read here, and the
  company key cannot be reproduced where production used the filed name or `canonical_name`, which `stg_holdings` does
  not carry. Rows the data cannot attribute: 104 cannot tell (BCRED 37, Blue Owl 1, HPS 66), plus every inferred row
  (Ares 7,644, BCRED 1,476, Blue Owl 4,153, Apollo 950, HPS 3,307).
- Rows with no sub-industry (none): Ares 1,136, mainly texts the label path does not map and the company cache does not
  hold ("Consumer Distribution and Retail" 467, "Sports, Media and Entertainment" 322, "Consumer Staples Distribution
  and Retail" 227, "Power Generation" 114). HPS 427 ("Structured Finance" 142).
- `label_company_agree` (q_i0_21): label rows where the company candidate gives the same sub-industry. Ares 1,360,
  BCRED 3,668, Blue Owl 2,241, Apollo 1,362, HPS 684.

Texts that carry more than one production sector (q_i0_2): Ares 2 (914 rows), Blue Owl 3 (352), Apollo 1 (5), HPS 19
(4,694), BCRED 0. These are the company-path texts of q_i0_22, for example HPS "Industrial Support Services" (556 rows
with 9 sub-industries in 5 sectors) and Ares "Sports, Media and Entertainment".

What this cannot show: whether production's sector is right for the company. Nor can it show, for inferred rows, which
path actually ran: it shows which path the row's value is consistent with.

## 8. I1 rules (industry_heading, industry_member)

Task I1, 2026-12-07. Rules as data in the wrapper copies `warehouse/wrappers/<cik>.json`, written by
`scripts/text/industry_rules_to_wrappers.py` from the one rule file `scripts/text/industry_rules.json` (loader version 16).
Typed models `int_industry_heading_rule`, `int_industry_heading_not_industry`, `int_industry_member_rule`; the read of each
published position through its rule is `int_industry_heading_match`. Owner sheet `docs/i1_industry_headings.csv` (319 rows,
written by `scripts/text/i1_export_sheet.py` from `q_i1_3_owner_sheet.sql`). Queries `scripts/text/q_i1_*.sql`.

**Rule shapes.**
- `industry_heading`: fund, valid_from (required), valid_to (open allowed), the heading level that carries the industry, and
  the not-industry texts at that level as `{key, kind, text_printed}` (key: macro `page_heading_key`; kind: cash, commitments,
  joint_venture, section, structured_finance). Any other heading at the level is the industry as printed (macro
  `industry_text`), graded later; no text is guessed. Rules are dated by layout era (section 1): an era's list holds the
  non-industry texts printed in that era (`q_i1_1`). Two rules of one fund may not overlap.
- `industry_member`: fund, dates, a member as filed and the printed industry it names (`industry_key`, `industry_printed`).
  Written only for members that do not name the heading by string (macros `industry_member_name_key` and
  `industry_heading_name_key`: letters and digits, the letters "and" removed, the member's prefix, "Member" and a trailing
  "Sector" dropped). A string-equal member needs no row; a row for one is an error (test `industry_member_rule_redundant`).
  A member that names a company, another industry or a non-industry section gets no row. Dates: the first quarter the pair
  was seen; closed at the last quarter where the member later sits over another text (`q_i1_2`).

**Rule counts** (`q_i1_5`):

| Fund | industry_heading rules | Level | Not-industry entries (summed over rules) | industry_member rules |
|---|---:|---:|---|---:|
| Ares | 1 (from 2022-09-30) | 0 | 0 | 7 |
| BCRED | 2 (2022-09-30 to 2022-12-31; from 2023-03-31) | 0 | 7: cash 2, joint_venture 4, structured_finance 1 | 10 |
| Blue Owl | 2 (2023-03-31 to 2024-09-30; from 2024-12-31) | 0 | 12: commitments 10, joint_venture 2 | 9 |
| Apollo | 1 (from 2023-03-31) | 1 | 0 | 0 |
| HPS | 2 (2023-03-31 to 2025-09-30; from 2025-12-31) | 0 | 6: joint_venture 3, structured_finance 3 | 32 |

**Acceptance** (`q_i1_4`; test `industry_heading_unmatched_fund_ceiling`, ceiling 0 in every fund, error): every published
position matches exactly one `industry_heading` rule at its report date. `sum_check` 0 for every fund.

| Fund | Published | Industry | Commitments | Joint venture | Structured finance | Cash | No heading at level | No rule | Several rules | Industry texts (case kept) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 21,181 | 0 | 0 | 0 | 0 | 20 | 0 | 0 | 42 |
| BCRED | 15,530 | 15,336 | 0 | 31 | 133 | 30 | 0 | 0 | 0 | 65 |
| Blue Owl | 10,527 | 8,229 | 2,271 | 27 | 0 | 0 | 0 | 0 | 0 | 34 |
| Apollo | 8,084 | 8,014 | 0 | 0 | 0 | 0 | 70 | 0 | 0 | 70 |
| HPS | 8,442 | 8,161 | 0 | 11 | 270 | 0 | 0 | 0 | 0 | 86 |

These equal section 2's sum check with borderline texts counted as industries (Blue Owl 8,118 + 111; HPS 8,131 + 30;
Ares 20,953 + 228). "No heading at level" is section 5's 20 and 70: positions placed after corrections (task I2 reads
them through the corrected page) and printed rows with no heading (Apollo cash rows, the Ares 2026-06-30 close defect).

**Members** (`q_i1_6`, blocks of `int_block_check` innermost_kind industry, all statuses):

| Fund | Blocks | Name equal | A rule names the heading | A rule names another industry | No rule (listed) |
|---|---:|---:|---:|---:|---:|
| Ares | 395 | 356 | 32 | 0 | 7 |
| BCRED | 1,101 | 1,017 | 80 | 0 | 4 |
| Blue Owl | 794 | 673 | 117 | 3 | 1 |
| Apollo | 330 | 327 | 0 | 0 | 3 |
| HPS | 886 | 544 | 326 | 3 | 13 |

Listed for task I3, with no rule row: Ares 5 company members (VPROP, WRE Sports, Opal Fuels, A365RM Holdco, A760203 N.B.);
BCRED 4 members naming another industry (Airlines over Auto Components, BroadlineRetail over Building Products, ITServices
over Professional Services, Media over Wireless Telecommunication Services); Blue Owl Education over Specialty retail, and
RetailSector over Telecommunications (a rule maps RetailSector to Specialty retail); Apollo NARS (a company) and
SpecializedREITs over Special Purpose Entity; HPS CommercialAndIndustrial over Software and Computer Services (a rule maps it
to Industrial Support Services) and two structured finance members over the structured finance sections (not industries).

Judgement calls in the member rules: three Ares members keep an older industry name after the 2024-12-31 rename
(ConsumerStaplesDistributionAndRetail and RetailingAndDistribution over "Consumer Distribution and Retail", PowerGeneration
over "Independent Power and Renewable Electricity Producers"). They are written as synonyms, not as another industry. A
generic sector member over a narrower fund word (HealthcareSector over "Health Care Providers") is written as a synonym, per
the brief.

**Owner sheet.** One row per fund, level, text (cleaned as `industry_text`, case kept) and decision: positions, first and last
quarter, rule ids, production's commonest industry and its share. `owner_question` is computed: `vehicle_or_financing_text`
on 7 texts read as industries (Ares "Investment Funds and Vehicles", Blue Owl "Asset based lending and fund finance" and
"Investment funds & vehicles", Apollo "Asset Backed Securities", "Special Purpose Entity", "Financing", HPS "Asset Based
Lending and Fund Finance"); `production_reads_section_as_industry` on HPS "Structured Finance Investments" and "Structured
Finance" (production holds "Structured Finance" as the industry on 190 and 37 of those rows; these are the 227 corrections
of section 6). The build reads them meanwhile as the rule says, graded `untested`.

Tests (all error on any row unless a ceiling is named): `industry_heading_rule_overlap`, `industry_member_rule_overlap`,
`industry_rule_key_matches_printed`, `industry_member_rule_redundant`, `industry_member_rule_dead` (member filed on no industry
block of the fund in the rule's dates), `industry_heading_not_industry_dead` (entry matches no published heading in its
dates), `int_industry_heading_match_one_row`, `industry_text_macro_cases`, `industry_heading_unmatched_fund_ceiling`; unit
test `int_industry_heading_match_cases`; pytest `pytests/test_industry_rules.py` (shapes, refusals, overlaps, generator
`--check`, rule file against wrappers).

What this cannot show: whether a decision is right. The not-industry lists and member synonyms are string and word
judgements from query output; no page was read by a person. A text left as an industry (for example "Investment Funds and
Vehicles") is read as printed, not checked. A new non-industry text printed inside an open rule's dates (a new commitment
form, a new joint venture wording) is read as an industry until a rule lists it; the dead-entry test does not catch a
missing entry. The member rules say what a member names; whether the rows under the block are the right rows is the block
check (task I3). Agreement with production is consistency, not correctness: production read the same headings.

## 9. I2 read

Task I2, 2026-12-07, with fix round 1 (owner decision 2026-12-07). Measured on `target/warehouse.duckdb` (queries
`scripts/text/q_i2_*.sql`; full build `logs/slice_i_I2_fix1_build.log`, last line in the task report).

**Owner decision 2026-12-07: no fill from production.** Step 3 of owner answer 4 (production's industry) is removed. Rows the
two issuer steps cannot fill stay empty with a reason. Production's industry is compared with this layer in task I7 only;
`int_industry_read` does not read it.

**Names.** The models are `int_industry_read`, `int_industry_held`, `int_industry_finding` and `int_industry_corrected_page`,
not `int_text_industry_*` as the plan wrote. They sit on the corrected side: the population is `int_row_corrected`, which
reaches production through the correction keys. Controller ruling of 2026-12-07, following the slice C ruling 17 precedent
(`int_class_position`); the guard `test_no_text_model_reads_production` is left as it is. Condition of the ruling:
`industry_text` and `industry_source` come only from the page and rule models (`int_industry_heading_match`,
`int_industry_corrected_page`) and the label part; `int_row_corrected` gives the population only. Test
`int_industry_read_text_from_page` recomputes `industry_text` from those models and fails on any other value.

**How it reads.**
- `industry_text`: the heading at the fund's industry level through its `industry_heading` rule (task I1), as the fund's text.
  The page read leads. Where it keeps no heading at the level and the position was placed on a printed row after corrections
  (`int_name_corrected_page_cell`), that row is read through the same macros (`position_heading`, the body of
  `int_position_heading`; `industry_heading_read`, the body of `int_industry_heading_match`; both moved into macros unchanged,
  `q_i2_6` gives the section 1 counts again). Where still no heading is kept at the level, the label's heading part at that
  level is used (source `label`), unless it is a not-industry text of the rule. Grade `untested` on every row (task I3).
- `industry_filled`: owner answer 4 without its production step. Issuer = `int_name_corrected` issuer, matched case-folded and
  nothing else. Same filing: used only where the issuer sits under exactly one printed industry in the filing. Other filing:
  the fund's nearest other filing by report date in which the issuer sits under a printed industry (equal distance: the
  earlier date, then the lower accession), used only where it sits under exactly one there. A step where the issuer sits
  under two or more industries is left empty and listed in `fill_skipped`; the next step is tried. Else empty, with
  `fill_empty_reason` `no_issuer_name`, `issuer_under_several_industries` or `no_issuer_under_an_industry`.
- Task I1's macro gave the empty text for `heading_text` and `heading_key` where no heading is kept (90 rows), against its own
  header; the moved macro gives null there.

**Read** (`q_i2_2`). Published positions equal section 1 in every fund.

| Fund | Published | Source heading | Source label | No industry_text | Not-industry section | No heading at level | Read by corrected page | Label agrees | Label differs |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 21,191 | 0 | 10 | 0 | 10 | 10 | 0 | 0 |
| BCRED | 15,530 | 15,336 | 0 | 194 | 194 | 0 | 0 | 0 | 0 |
| Blue Owl | 10,527 | 8,229 | 0 | 2,298 | 2,298 | 0 | 0 | 0 | 0 |
| Apollo | 8,084 | 8,064 | 0 | 20 | 0 | 20 | 50 | 7,835 | 0 |
| HPS | 8,442 | 8,161 | 0 | 281 | 281 | 0 | 0 | 0 | 0 |

Against section 8: the 60 placed positions (Ares 10, Apollo 50) now have `industry_text` from the corrected page read, as
section 5 measured. What stays with no heading: Ares 10 (9 rows of 2026-06-30 whose heading a company subtotal tagged as an
industry closes, slice T4 close rule; 1 row in a 2023-03-31 schedule with no headings), Apollo 20 (cash and money market rows
after the last industry block). No label part is used as `industry_text` today: every Apollo position with a label industry
part also has a heading, and all 7,835 agree. Only Apollo's labels carry a heading part (`q_i2_1`).

**Fill** (`q_i2_3`, `q_i2_4`; after the owner decision):

| Fund | Printed | Same filing | Other filing | Empty | Empty, why (all `no_issuer_under_an_industry`) |
|---|---:|---:|---:|---:|---|
| Ares | 21,191 | 0 | 10 | 0 | |
| BCRED | 15,336 | 0 | 123 | 71 | cash 30, joint ventures 31, structured finance 10 |
| Blue Owl | 8,229 | 2,237 | 13 | 48 | joint ventures 27, commitments 21 |
| Apollo | 8,064 | 0 | 0 | 20 | cash and money market rows with no heading |
| HPS | 8,161 | 0 | 0 | 281 | structured finance 270, joint ventures 11 |

`fill_skipped` (issuer under two or more industries in the filing a step reached): 0 rows in every fund. `no_issuer_name` and
`issuer_under_several_industries`: 0 rows.

Against the plan's owner-answer-4 table (`q_i0_8`):

| Fund | Section | Plan: positions / same filing / any filing / production | Read: same filing / other filing / empty | Difference |
|---|---|---|---|---|
| Blue Owl | commitments | 2,271 / 2,237 / 2,250 / 17 | 2,237 / 13 / 21 | Issuer steps as the plan: 2,237 + 13 = 2,250. Production not used (owner decision) |
| Blue Owl | joint ventures | 27 / 0 / 0 / 0 | 0 / 0 / 27 | None |
| BCRED | structured finance | 133 / 0 / 123 / 133 | 0 / 123 / 10 | The 10 the plan's production column would fill stay empty (owner decision) |
| BCRED | joint ventures | 31 / 0 / 0 / 31 | 0 / 0 / 31 | Likewise, 31 empty |
| HPS | structured finance | 270 / 0 / 0 / 270 | 0 / 0 / 270 | Likewise, 270 empty |
| HPS | joint ventures | 11 / 0 / 0 / 2 | 0 / 0 / 11 | Likewise, 11 empty |

Rows not in the plan's table: BCRED cash 30 (empty); Ares 10 and Apollo 20 with no heading (Ares all 10 from another filing;
Apollo 20 empty).

**Held and findings** (`q_i2_5`): 0 held rows and 0 findings. `label_differs_from_heading` 0 (all 7,835 Apollo label parts
agree); `corrected_page_differs_from_page` 0 (no position has both a page heading and a corrected page heading at the level).
The finding model is in the ledger (macro `ledger_finding_sources`).

**Ceilings** (error, `dbt_project.yml`): `industry_text_missing_max` Ares 10, BCRED 194, Blue Owl 2,298, Apollo 20, HPS 281;
`industry_filled_missing_max` Ares 0, BCRED 71, Blue Owl 48, Apollo 20, HPS 281 (owner decision 2026-12-07: no fill from
production; with the production step they were BCRED 30, Apollo 10, HPS 9).

**Tests.** Unit tests `int_industry_read_cases` (printed never overwritten; same filing beats other filing; a row no issuer
step can fill stays empty with its reason (no issuer under an industry, no issuer name, issuer under two industries);
an issuer under two industries in the same filing is skipped, and in its only other filing too; equal distance takes the
earlier filing; a similar issuer name, "Acme Holdings" for "Acme", is not used; label agrees, differs, fills where no heading,
is refused when it is a not-industry text, is not compared at another level; the corrected page read is used only where the
page has no heading; an unpublished position has no row) and `int_industry_corrected_page_cases` (a placed row reads its
heading, a not-industry heading, a heading of another schedule is not taken, a position on several rows reads none). Data
tests `int_industry_read_one_row`, `int_industry_read_text_from_page`, `int_industry_held_finding_complete`,
`int_industry_finding_ids_stable`, the two ceilings. Pytest `test_industry_rules.py`: both entry points call the macros.

What this cannot show: a heading that is wrong the same way in every quarter (the same filer prints it each time; task I3
checks only which rows sit under it). The label check is not independent (the label is cut at the printed headings). An issuer
fill assumes that a company's industry is the same across its positions and filings, which is not tested; the case-folded name
match misses a company printed under two spellings and joins two companies printed under one name. Agreement of heading and label
is consistency, not correctness. No page was read by a person.
