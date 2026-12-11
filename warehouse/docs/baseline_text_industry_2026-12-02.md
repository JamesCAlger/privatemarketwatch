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

## 10. I3 block check

Task I3, 2026-12-07. Measured on `target/warehouse.duckdb` after the full build `logs/slice_i_I3_build.log` (`PASS=1995 WARN=146
ERROR=0 TOTAL=2141`). Queries `scripts/text/q_i3_*.sql`.

The check is against a number the filer computed separately: an industry block ties when its rows sum to the printed industry
subtotal. It tests which rows sit under a heading, not that the heading names the right industry. The name test (label or member
against the heading) is a test between texts and tags the same filer wrote; how independent it is depends on the route (see the
paragraph "How independent the name test is, per route" below: only `member_string` is independent of the heading read).

**Models.** `int_industry_block`: one row per `int_block_check` block whose innermost kind is industry; block status, the printed
label (without "Total") and the tagged industry member (string test, macros `industry_member_name_key` and
`industry_heading_name_key`, or an `industry_member` rule in force), `named_by` (member_string, else label, else member_rule since
2026-12-08; label first before, see the correction below),
the industries of its published positions, and `check_status`: not_tied, no_industry_text, several_industries, no_name,
named_same, names_another. `int_industry_read` now takes the read from `int_industry_read_ungraded` (task I2's body, unchanged
except that the grade column is gone; one model could not both feed the check and take the grade from it) and adds `grade`,
`industry_block_status`, `checked_by`, `checked_block_id`, `checked_member_rule_id`. A position is `checked` when it has an
industry_text, sits in a named_same block and in no tied block that names another industry or holds several. Held rows and
findings: `tied_block_names_another_industry` and `tied_block_holds_several_industries` in `int_industry_held` /
`int_industry_finding`.

**Industry blocks by check status** (`q_i3_2`; blocks, published positions in them; route order before 2026-12-08, see the
correction below):

| Fund | named_same: label | member_string | member_rule | names_another | several_industries | no_industry_text | not_tied |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ares | 0 | 355 (17,815) | 32 (3,222) | 4 (14) | 0 | 0 | 4 (148) |
| BCRED | 0 | 991 (12,765) | 78 (753) | 3 (23) | 1 (3) | 0 | 28 (436) |
| Blue Owl | 0 | 660 (7,474) | 117 (749) | 3 (3) | 0 | 14 (27) | 0 |
| Apollo | 326 (4,369) | 0 | 0 | 2 (12) | 0 | 0 | 2 (122) |
| HPS | 181 (1,566) | 366 (2,790) | 325 (3,802) | 0 | 0 | 14 (270) | 0 |

no_name: 0 blocks. no_industry_text: Blue Owl's joint venture member blocks (27 positions) and HPS's structured finance blocks
(270), whose headings are not-industry entries of the rule. Label and member disagree on 5 tied blocks (label names it, member
does not: Apollo 1, "Total Special Purpose Entity" over SpecializedREITsMember, 2025-09-30; member names it, label does not:
Blue Owl 1, HPS 3, labels that name a class or affiliation total on an industry-tagged context); the label was used first until
2026-12-08 (correction below).

**Published positions by grade** (`q_i3_3`; the by-route columns use the order before 2026-12-08, see the correction below):

| Fund | Published | checked | by label | by member_string | by member_rule | untested: names_another | several | no_industry_text | named_same, no text | not_tied only | no industry block |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 21,022 | 0 | 17,800 | 3,222 | 14 | 0 | 0 | 9 | 66 | 90 |
| BCRED | 15,530 | 13,516 | 0 | 12,763 | 753 | 23 | 3 | 0 | 0 | 436 | 1,552 |
| Blue Owl | 10,527 | 8,223 | 0 | 7,474 | 749 | 3 | 0 | 27 | 0 | 0 | 2,274 |
| Apollo | 8,084 | 4,357 | 4,357 | 0 | 0 | 12 | 0 | 0 | 0 | 122 | 3,593 |
| HPS | 8,442 | 8,158 | 1,566 | 2,790 | 3,802 | 0 | 0 | 270 | 0 | 0 | 14 |

"named_same, no text": Ares's 9 rows of 2026-06-30 with no heading at the level (section 9) sit in a tied block named by its
member but have no industry_text to grade.

**Against the plan's row 4** (published positions in at least one tied industry block, `q_i3_3`): Ares 21,045 of 21,201 (plan
21,039: I0 measured 21,045 on this branch, the +6 explained there), BCRED 13,542 of 15,530 (plan 13,542 of 15,531, one fewer
published since), Blue Owl 8,253 of 10,527 (same), Apollo 4,369 of 8,084 (same; Apollo's 2023 to 2025 industry blocks wait for
PR 27), HPS 8,428 of 8,442 (plan 1,680): part B gives HPS's 666 unlabelled subtotals their members and all tie. Checked is lower
than "in a tied block" by the names_another, several_industries, no_industry_text and no-text rows above.

**How independent the name test is, per route** (fix round 1, review of 2026-12-07; `q_i3_11_checked_by_route.sql`):
- `label`: every label-named block on the five funds is opened by `general:label_match` (Apollo 328, HPS 181 blocks), which
  opens the block at the heading whose key equals the label key. The label agrees with the heading by construction.
- `member_rule`: the I1 `industry_member` rules were written by pairing each tagged member with the nearest heading of the fund's
  industry level above the total row (`q_i1_2_member_heading_pairs.sql`), across all filings, HPS's holdout filings included.
  That is the heading the blocks open at, so the rule agrees with the heading by construction.
- `member_string`: the only route where the name tests the heading read (a member string the filer tagged against a heading it
  printed, neither derived from the other here).
On the label and member_rule routes `checked` rests on the tie alone.

| Fund | checked by label | by member_rule | by member_string | Name independent of the heading read |
|---|---:|---:|---:|---|
| Ares | 0 | 3,222 | 17,800 | member_string only |
| BCRED | 0 | 753 | 12,763 | member_string only |
| Blue Owl | 0 | 749 | 7,474 | member_string only |
| Apollo | 4,357 | 0 | 0 | member_string only (none here) |
| HPS | 1,566 | 3,802 | 2,790 | member_string only |

**Correction, 2026-12-08 (final fix wave, after the whole-branch review): the route order.** The tables above were measured with
the route order label, member_string, member_rule. That order put the label first, so a block whose label AND tagged member both
name the industry was recorded as `label`, which hid the independent evidence. The route order was changed on 2026-12-08: the route
now reports the strongest independent evidence first, `member_string`, then `label`, then `member_rule` (`int_industry_block.named_by`,
the deciding block of `int_industry_read`, the route of `int_industry_fund_period_share`). The grade did not change: checked per fund
is still Ares 21,022, BCRED 13,516, Blue Owl 8,223, Apollo 4,357, HPS 8,158 (`q_fin_1_route_by_fund.sql`, part checked_total). The
share checked by an independent name test rose for the funds whose blocks carry both a label and a naming member: Apollo 325 of its
326 named_same blocks (4,368 positions) and HPS 177 blocks (1,490 positions) have a label and a member that both name the industry
by string (part both_name). Re-measured on the build `logs/slice_i_final_fix_build.log` (`PASS=2103 WARN=147 ERROR=0 TOTAL=2250`):

| Fund | named_same blocks: member_string | label | member_rule | checked by member_string | by label | by member_rule | (before: label / member_string) |
|---|---:|---:|---:|---:|---:|---:|---|
| Ares | 355 (17,815) | 0 | 32 (3,222) | 17,800 | 0 | 3,222 | 0 / 17,800, unchanged |
| BCRED | 991 (12,765) | 0 | 78 (753) | 12,763 | 0 | 753 | 0 / 12,763, unchanged |
| Blue Owl | 660 (7,474) | 0 | 117 (749) | 7,474 | 0 | 749 | 0 / 7,474, unchanged |
| Apollo | 325 (4,368) | 1 (1) | 0 | 4,356 | 1 | 0 | 4,357 / 0 |
| HPS | 543 (4,280) | 4 (76) | 325 (3,802) | 4,280 | 76 | 3,802 | 1,566 / 2,790 |

The remaining label blocks: Apollo's one is "Total Special Purpose Entity" over SpecializedREITsMember (the member names another
thing); HPS's four have a label naming the industry and a member that names it only through a rule (label comes before
member_rule). Even on `member_string` the name is independent of the heading read but it is a string test between two things the
same filer wrote: a filer who mislabels both the same way passes.

**Label and member name different things** (new column `label_member_differ`, `q_fin_2_label_member_differ.sql`): 5 tied
named_same blocks, the five the I3 review counted. Apollo 1 (2025-09-30, label "Total Special Purpose Entity" names the industry,
member SpecializedREITsMember does not; route label); Blue Owl 1 (2025-03-31, member orcic:EducationMember names Education, label
"Total non-controlled/affiliated portfolio company debt investments" does not; route member_string); HPS 3 (2023-09-30, 2023-12-31,
2024-03-31, member us-gaap:CommercialAndIndustrialSectorMember names Industrial Support Services through a rule, label "Total Second
Lien Debt - Non-Controlled/Affiliated" does not; route member_rule). Not findings (the I3 brief allowed "label or member"); listed
for the owner as a question. `no_name` now also covers a null label key with no member (0 blocks today, unit case k130).

**Findings** (`q_i3_7`; one per fund, constraint, heading rule and block member, over all quarters; 9 findings, 55 held rows):

| Fund | Constraint | Member | Positions | Quarters |
|---|---|---|---:|---|
| Ares | names another | A365RMHoldcoLLC (company), over Technology Hardware and Equipment | 2 | 2026-06-30 |
| Ares | names another | A760203N.B.LTD. (company), over Consumer Durables and Apparel | 4 | 2025-06-30 |
| Ares | names another | OpalFuelsIntermediateHoldCoLLCAndOpalFuelsInc. (company), over Gas Utilities | 8 | 2025-03-31 to 2025-06-30 |
| BCRED | several industries | MediaSector, over Aerospace & Defense and Media (label "Total First Lien Debt - non-controlled/affiliated") | 3 | 2026-06-30 |
| BCRED | names another | AirlinesSector, over Auto Components | 2 | 2025-03-31 |
| BCRED | names another | BroadlineRetailSector, over Building Products | 17 | 2025-12-31 |
| BCRED | names another | ITServicesSector, over Professional Services | 4 | 2024-12-31 |
| Blue Owl | names another | us-gaap:RetailSector (rule: Specialty retail), over Telecommunications | 3 | 2026-03-31 to 2026-09-30 |
| Apollo | names another | NARS (company), over Transportation Infrastructure | 12 | 2025-09-30 to 2025-12-31 |

These are the I0/I1 "differs" pairs that still tie. The Ares VPROP and WRE Sports members are on not-tied blocks and are not
graded by them. Whether a finding is the filer's tagging error or this layer's block placement is not decided here.

**Part B: HPS unlabelled industry subtotals.** Owner answer 3. Layout used: the existing `unlabelled_open`, `opens_at
nearest_heading`, `level` 0, kinds `[industry]`, dated to 2025-12-31 (from 2026-03-31 HPS labels its industry totals). No new
layout: in the fitted filings each unlabelled industry subtotal sits directly below its level-0 industry heading, so "the heading
the tagged member names" is the nearest level-0 heading. Ares, BCRED and Blue Owl use the same layout. The member is not used to
open the block, but that does not make the name test independent on every block: where named_by is member_rule, the rule was
written from the same nearest heading (route list above), so only the member_string blocks test the name. Written from two filings, `0001628280-26-020206` (2025-12-31) and `0001838126-25-000073`
(2025-09-30), the latest of each heading-rule era with unlabelled subtotals; both moved from holdout to fitted in
`scripts/totals/holdout_2026-11-30.csv` in the same commit. The 10 older HPS filings stay holdout. The rule was not edited after
the holdout was read.

| Filings | Unlabelled industry blocks (`q_i3_1`) | Tie | named_same (`q_i3_9`) | of which member_string (`q_i3_11`) | of which member_rule | no_industry_text | names another |
|---|---:|---:|---:|---:|---:|---:|---:|
| Fitted (2) | 155 | 155 | 153 | 123 | 30 | 2 | 0 |
| Holdout (10) | 545 | 545 | 535 | 243 | 292 (not unseen evidence) | 10 | 0 |

The tie is the unseen evidence: 545 of 545 holdout blocks. The holdout named_same count is unseen evidence for the 243
member_string blocks only; the 292 member_rule blocks agree by construction, because the I1 rules were written from these
filings' headings.

The 700 blocks are the 666 that had no membership plus 34 that the general member_match step had opened and tied; the rule now
opens all of them (it comes before the general step). Holdout tie rate 545 of 545: unseen evidence for this rule only. HPS
ceilings (`q_i3_6`): `block_no_membership_max` 677 -> 11 (the 11 affiliation totals stay), `block_layout_findings_max` 3 -> 1;
`block_not_tied_max` unchanged (HPS has no not-tied block). The other four funds' no_membership, not_tied and layout finding counts
(`q_i3_6`) equal their ceilings, unchanged.

**Part C: industry_member rule dates** (`q_i3_4`). Each rule's `valid_to` is now the last quarter its (member, industry) pair was
seen on an industry block of the fund (member filed, a published position under the block printed under the rule's industry),
or open where that quarter is the fund's latest filing. 39 of 58 rules changed (all were open; 12 open rules stay open, the 7
closed ones already ended at their last quarter). Examples: HPS `us-gaap:EnergySectorMember` to Electricity now ends 2023-09-30;
Blue Owl's four `us-gaap-supplement:*` rules end 2023-03-31; the three Ares renamed members end 2024-12-31, 2024-12-31 and
2025-12-31. The dead-rule test `industry_member_rule_dead` now checks the pair: 0 rows. Grades did not move with the dates (the
changes only close quarters where the pair was not seen).

**Owner sheet** `docs/i3_industry_members.csv` (58 rows, `i3_export_sheet.py` from `q_i3_5`): per rule, fund, member, target,
dates, blocks it names, of which tied, positions checked through it, and `owner_question`, computed as string tests:
`member_word_not_in_target` (22 rules, among them HPS Energy over Electricity and the three Ares renamed members),
`member_word_in_other_industry` (6: HPS Insurance (two members) over Life Insurance while Non-life Insurance is printed, Blue Owl Automotive,
BCRED Consumer, HPS Construction (two members)), `member_over_several_industries` (2: Blue Owl Automotive over Automotive and Automotive services,
3 quarters; Blue Owl Retail over Specialty retail and Telecommunications, 3 quarters); 29 of 58 rules carry a reason (`q_i3_10`). Positions checked only through a rule with
an owner question (`q_i3_8`): Ares 390, BCRED 599, Blue Owl 495, HPS 1,141; through a rule without one: Ares 2,832, BCRED 154,
Blue Owl 254, HPS 2,661. `checked_by` and `checked_member_rule_id` on the read let a mart separate them.

**Tests.** Unit tests `int_industry_block_cases` (named by label, member string, member rule; tied and named another; not tied;
two industries; no industry text; no name; FALSE POSITIVES: a member rule outside its dates is not a match, a member on a class
axis is not the industry member, a tied issuer block has no row), `int_industry_read_grade_cases` (checked; names another,
several, not tied untested; nested blocks: one naming another keeps the row untested; evidence then innermost decide; a not-tied
outer block neither checks nor blocks), `int_industry_held_block_cases`, `int_industry_finding_cases` (first with rows: two
constraints in one fund, one finding over two filings, the null valid_from key). Task I2's `int_industry_read_cases` now runs on
`int_industry_read_ungraded`, unchanged. Data tests: `block_id` unique, accepted values of the new columns, the pair-based dead
test.

What this cannot show: offsetting errors inside one industry (a row missing and another wrongly added with equal value still
tie); a correct set of rows under a misnamed heading where the member is also misnamed (label, member and heading would agree);
a member worth 0 (it changes no sum); a block that ties by offsetting errors. A tie is consistency with the filer's own subtotal,
not correctness, and the name test is not a reading of meaning; on the label and member_rule routes it agrees by construction
(paragraph "How independent the name test is, per route" above). No page was read by a person.

## 11. I4 freshness

Task I4, 2026-12-07. Measured on `target/warehouse.duckdb` after the full build `logs/slice_i_I4_build.log` (`PASS=2004 WARN=146
ERROR=0 TOTAL=2150`). Queries `scripts/text/q_i4_*.sql`.

**Model.** `int_industry_freshness` reads `int_industry_read` and writes nothing back: no value, grade or fill changes. No slice L
or C model lists industry changes; the pattern copied is `int_text_class_freshness` (slice C task C5): keyed on text, the set of
values under the key in the previous quarter against the set in this quarter. Here the key is the printed issuer
(`int_industry_read.issuer`, case-folded and trimmed) and the values are its `industry_text` keys (macro `page_heading_key`: case,
spacing and "(continued)" are not changes; "&" against "and" is). Only the printed `industry_text` is compared, never
`industry_filled`. A pair is the fund's previous report date and this one (gap at most 3 months; every fund files every quarter,
so no pair is dropped for a gap). An issuer absent in the previous quarter is not compared.

`change_kind`:
- `fund_rename`: one row per fund, quarter, before text and after text. At least `industry_rename_min_issuers` (3) issuers and at
  least `industry_rename_min_share` (0.9) of the issuers compared in the pair that carried the before text moved to the after
  text. 0.9 lets one issuer that really moved inside a renamed list not stop the rename; 3 stops two issuers that moved together
  being read as a rename. An issuer whose whole change the renames explain has no row of its own.
- `issuer_moved`: the issuer's set changed and the pair's renames do not explain it (one industry to another, or several to
  several).
- `issuer_split_or_merged`: the same where one side has one industry and the other several.
`label_changed`: whether the issuer's label industry part changed too, where the label carries one; null otherwise.

**What is compared** (`q_i4_2`; issuer pairs = an issuer printed in two consecutive quarters):

| Fund | Issuer pairs | Compared | Skipped, no industry_text on a side | Unchanged | Changed | Positions with no issuer |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 7,700 | 7,688 | 12 | 7,230 | 458 | 0 |
| BCRED | 9,345 | 9,182 | 163 | 9,037 | 145 | 0 |
| Blue Owl | 4,836 | 4,794 | 42 | 4,779 | 15 | 0 |
| Apollo | 3,968 | 3,954 | 14 | 3,823 | 131 | 0 |
| HPS | 3,795 | 3,581 | 214 | 3,212 | 369 | 0 |

**Rows by change_kind** (`q_i4_1`; rename rows count the issuers in them):

| Fund | fund_rename rows (issuers) | issuer_moved | issuer_split_or_merged |
|---|---:|---:|---:|
| Ares | 24 (437) | 21 | 0 |
| BCRED | 2 (95) | 48 | 2 |
| Blue Owl | 0 | 15 | 0 |
| Apollo | 1 (4) | 127 | 0 |
| HPS | 6 (80) | 289 | 0 |

The issuer_moved counts are the warn ceilings `industry_freshness_moved_max`. Changed pairs (`q_i4_2`) less issuer rows are the
issuers fully explained by a rename (Ares 458 - 21 = 437, BCRED 145 - 50 = 95, Apollo 131 - 127 = 4, HPS 369 - 289 = 80).

Do not add the two columns of the table: an issuer that followed a rename and also moved otherwise is counted in the rename row's
`issuers` and listed as an issuer row as well.

Decision (controller ruling, fix round 1): industries are compared on `page_heading_key`, not on `industry_heading_name_key`, so
"&" against "and" stays visible as a rename.

**Renames against section 1** (`q_i4_8_renames_vs_section1.sql`; the four named dates and their section 1 figures are copied into
the query from section 1, not computed; every rename row is matched by fund and date, so this is a date match, not a text match):

| Fund | Date | Named in section 1 | Section 1 says | Renames | Issuers | Positions before / after |
|---|---|---|---|---:|---:|---|
| Ares | 2023-03-31 | yes | "&" to "and": 11 texts renamed, 614 positions | 11 | 239 | 578 / 593 |
| Ares | 2024-12-31 | yes | renamed list: 6 new and 7 gone, 305 positions | 4 | 105 | 266 / 271 |
| BCRED | 2024-09-30 | yes | "Financial Services" replaces "Diversified Financial Services" | 1 | 92 | 98 / 98 |
| HPS | 2025-12-31 | yes | non-GICS to GICS: 48 new texts and 31 gone, 736 positions | 5 | 69 | 143 / 145 |
| Ares | 2025-03-31 | no | | 1 | 20 | 53 / 53 |
| Ares | 2025-09-30 | no | | 4 | 36 | 93 / 98 |
| Ares | 2025-12-31 | no | | 3 | 32 | 89 / 90 |
| Ares | 2026-03-31 | no | | 1 | 5 | 9 / 9 |
| BCRED | 2026-03-31 | no | | 1 | 3 | 3 / 4 |
| Apollo | 2023-06-30 | no | | 1 | 4 | 6 / 6 |
| HPS | 2026-03-31 | no | | 1 | 11 | 32 / 31 |

Named dates with no rename: none. Renames on a named date: 21 rows; on other dates: 12 rows (33 in all, as `q_i4_3`).

Where the figures do not reconcile (both given, neither corrected):
- Ares 2023-03-31: section 1 counts 11 texts renamed and 614 positions. Here 11 renames, but only 9 are "&" to "and" spellings;
  the other two are new names ("Diversified Financials" to "Financial Services", "Food & Staples Retailing" to "Consumer Staples
  Distribution and Retail"). Whether section 1's 11 are the same 11 texts is not shown by either query. Positions: 614 against
  578 before / 593 after; this model counts only issuers printed in both quarters and counted in a rename, section 1 counts
  every position under the texts. Not reconciled.
- Ares 2024-12-31: section 1 has 6 new and 7 gone texts, 305 positions. Here 4 renames (4 old texts, 3 new: two old texts both
  go to Consumer Distribution and Retail), 266 / 271 positions. The rest of the change is issuer rows (Power Generation went to
  two texts: Independent Power and Renewable Electricity Producers 6 issuers, Gas Utilities 2, `q_i4_6`; 15 of Ares's 21
  issuer_moved rows are at this date, `q_i4_5`). Not reconciled text by text.
- BCRED 2024-09-30: section 1 gives no count. Here 92 of 95 carrying issuers; the other three moved elsewhere (issuer rows).
- HPS 2025-12-31: section 1 has 48 new and 31 gone texts, 736 positions. Here 5 renames, 69 issuers, 143 / 145 positions. The
  rest is a list re-mapping where one old text went to several new ones, so no new text took 90 pct: 269 of HPS's 289
  issuer_moved rows are at this date (`q_i4_5`). Largest (`q_i4_6`): Software and Computer Services to Software 54 issuers, to IT
  Services 6, to Health Care Technology 3; Industrial Support Services to Commercial Services & Supplies 18, Professional
  Services 10, Financial Services 6, Trading Companies & Distributors 4.
- Renames on other dates: Ares 2025-03-31 Media and Entertainment to Sports, Media and Entertainment; the Ares "&" forms that
  section 1 says come back show as renames back and forth (four "and" to "&" at 2025-09-30, three "&" to "and" at 2025-12-31,
  one at 2026-03-31); BCRED 2026-03-31 Airlines to "Airlines (Passenger Airlines)"; HPS 2026-03-31 Aerospace and Defense to
  Aerospace & Defense; Apollo 2023-06-30 Personal Products to Personal Care Products. Section 1 names none of these as a
  vocabulary change. Blue Owl: no rename.

**Apollo's label part** (`q_i4_7`): `label_changed` is true on all 127 issuer_moved rows and on the rename. Slice L cuts Apollo's
label at the printed headings, so the label changes with the heading by construction: it is no second reading. The condition of
the plan ("the issuer's other industry-bearing text does not change") holds on no Apollo row. No other fund has a label part.
Apollo's issuer_moved rows cluster at 2025-03-31 (51 of 127, `q_i4_5`); why is not established here.

**Ten largest issuer_moved rows by positions** (`q_i4_4`):

| Fund | Quarter | Issuer | Before | After | Positions before / after |
|---|---|---|---|---|---|
| Ares | 2024-12-31 | Shur-Co Acquisition, Inc. and Shur-Co Holdco, Inc. | Transportation | Consumer Distribution and Retail | 6 / 6 |
| Apollo | 2025-03-31 | TZ Buyer LLC | Commercial Services & Supplies | Household Products | 6 / 6 |
| HPS | 2024-12-31 | Meralm Bidco AB | Industrial Support Services | Software and Computer Services | 6 / 6 |
| HPS | 2025-12-31 | Bamboo US BidCo LLC | Medical Equipment and Services | Life Sciences Tools & Services | 6 / 6 |
| HPS | 2025-12-31 | Empower Payments Investor, LLC | Industrial Support Services | Financial Services | 5 / 7 |
| HPS | 2025-12-31 | Kona Buyer, LLC | Software and Computer Services | Software | 6 / 6 |
| HPS | 2025-12-31 | Meralm Bidco AB | Software and Computer Services | IT Services | 6 / 6 |
| HPS | 2025-12-31 | Truck-Lite Co, LLC | Industrial Transportation | Electrical Equipment | 6 / 6 |
| Apollo | 2025-03-31 | Gateway US Holdings, Inc. | Health Care Providers & Services | Diversified Consumer Services | 6 / 5 |
| HPS | 2025-12-31 | Yes Energy LLC | Finance and Credit Services | Capital Markets | 6 / 5 |

**Tests.** Unit test `int_industry_freshness_cases`: an issuer that moves (listed, issuer name differing only in case); an issuer
that does not (not listed); FALSE POSITIVE: three issuers renamed together give one fund_rename row and no issuer rows; two
issuers moved together (below the minimum of 3) give two issuer rows; the share bar (9 of 10 is a rename, 8 of 10 is not, eight
issuer rows); a change only in case or "(continued)" (not listed); split and merge; an issuer that followed a rename and also
moved (counted in the rename and listed); an issuer absent for a quarter (not compared); no industry_text on one side (not
compared); a 9-month gap (not compared); label_changed true and false. With `industry_rename_min_share` set to 0.8 the unit test
fails (checked once). Data tests: one row per item (`int_industry_freshness_one_row`), not null and accepted values, the warn
ceiling `industry_freshness_moved_fund_ceiling`.

What this cannot show: which quarter is right (a move can be the filer correcting an old error or making a new one); an issuer
whose printed name changed between quarters (it is a new issuer and is not matched); an issuer absent for a quarter; a rename
carried by fewer than 3 issuers (listed as issuer rows, not as a rename); a change of meaning where the text stays the same. The
rename test is a count over texts the same filer typed, not a reading of meaning. No page was read by a person.

## 12. I5 sector mapping

Task I5, 2026-12-07. Measured on `target/warehouse.duckdb` after the full build `logs/slice_i_I5_build.log` (`PASS=2035 WARN=146
ERROR=0 TOTAL=2181`). Queries `scripts/text/q_i5_*.sql`. Inputs read only by scripts, never by a model: production's label cache
`data/output/gics_label_cache.csv` (2,519 lines with the header, sha256 4869f77a...a64a, dated 2026-11-10) and `stg_holdings` (the sheet's
production columns).

**Rule kind and model.** Rule kind `industry_gics` (loader version 17): per fund, text key (macro `page_heading_key`) and dates,
`gics_sector`, `gics_industry_group`, `gics_sub_industry` ("" where the text names none), `draft_source`, note. Rules live in
`scripts/text/industry_gics_rules.json` (a sibling of the I1 rule file, written by the drafting script; the I1 generator
`industry_rules_to_wrappers.py` writes both files' rules into the wrapper copies). The GICS list is the new seed
`gics_hierarchy` (161 sub-industries, 73 industries, 25 industry groups, 11 sectors), generated by `scripts/text/make_gics_seed.py`
from `data/reference/gics_hierarchy.json`, the file production reads. `int_industry_gics` maps each published position's
`industry_filled` through the rule in force with the same key; `gics_status` mapped, unmapped, several_rules (0), no_industry;
grade `untested` on every row. No production GICS value, label cache or company cache is on the model's path. `stg_holdings`
is upstream only through the correction target bridge (`int_correction_target`, under `int_row_corrected`), which uses
production to locate the row a correction targets (corrected 2026-12-07 in task I5b, I5 review B2; the first text said
production is not read upstream, which was not true).

**The seed's limits** (I5 review B2). The seed is built from `data/reference/gics_hierarchy.json`, which is older than current
GICS: Food Distributors sits under the industry Food Products; it holds "Specialty Stores"; it holds a sub-industry "Specialized
REITs", which is not a GICS sub-industry; it has no industry "Paper & Forest Products", so BCRED's and Apollo's texts of that
name can never validate against it; and a pre-2023 name such as "Internet & Direct Marketing Retail" is not in it, so the gate's
contradiction rule (rule 4: a text that names a GICS name) does not catch it. None of the five funds' production wrappers
carries `dispatch.industry_label_gics` (checked 2026-12-07, `data/overrides/bdc_xbrl_wrappers/<cik>.json`), so that table was
not used in drafting.

**How rows were drafted** (`scripts/text/i5_draft_gics_rules.py`, texts from `q_i5_2`): one row per fund and text key, only
where production's cache holds the text and the gate passes. Cache lookup: the exact text first (as production does), else the
text case-folded (ours, marked `_casefold`; the cache holds most labels lower case, written by production's run over tagged member
names). Gate: the cache's sub-industry is in the GICS list and not 'Other' or 'aggregate'; sector and group are its parents in the
list; the sub-industry is kept only where the text's name key equals the sub-industry's (lower case, "&" read as "and", only
letters and digits: "Software" names the industry, so its row has no sub-industry); a GICS name the text itself names may not be
contradicted (a named industry or group must sit under the drafted group and sector); all case-folded rows and all spellings of
one key must agree. No mapping was written by hand. Re-running the script keeps every existing row byte for byte and drafts only
keys with no row (run twice, no change).

266 rules: draft_source label_cache_alias 119, exact 26, fuzzy 14, llm 49, alias_casefold 23, exact_casefold 7,
fuzzy_casefold 6, llm_casefold 22. 75 rules carry a sub-industry, 191 do not.

**Scale by the kind of cache row** (I5 review B2, `q_i5_7_by_draft_source.sql`, measured 2026-12-07; the groups overlap): every
rule has positions (266 rules, 59,174 mapped positions). A case-folded match of any source: 58 rules, 17,062 positions. A rule
resting on an `llm` or `fuzzy` cache row (exact or case-folded): 91 rules, 11,946 positions. Of those, `llm_casefold` or
`fuzzy_casefold`: 28 rules, 3,772 positions; production's own label path does not reach these for a printed heading (it looks
the exact text up). The owner sheet tags these texts `draft_from_llm_or_fuzzy_casefold` (28 texts).

**Owner sheet tags added in task I5b** (I5 review B1, `docs/i5_industry_gics.csv` regenerated): `draft_from_llm_or_fuzzy_casefold`
(28 texts); `production_has_no_sector` (2 texts: no position under the text has a production sector: Apollo "Asset Backed
Securities", 10, an asset class drafted to Financials; HPS "Leisure Goods", 10); `sub_industry_narrows` (4 texts: the rule's
sub-industry sits in a GICS industry with more than one sub-industry in the seed: Ares "Health Care Services" 1,166 positions,
BCRED "Diversified Financial Services" 662, Apollo "Diversified Financial Services" 2, Apollo "Specialized REITs" 1). The drafting script now refuses a key when any spelling the cache holds fails the gate or
disagrees, and takes `industry_printed` from the drafted spelling (I5 review B3); re-drafting all 295 keys from scratch with the
changed script gives the 266 stored rows byte for byte (2 keys have two spellings, both Blue Owl, both agree), and the script
run leaves the rule file unchanged. The re-draft check is kept as `scripts/text/i5_redraft_check.py` (I5b fix round 1; run from
`warehouse/`: `.venv\Scripts\python.exe scripts\text\i5_redraft_check.py target\warehouse.duckdb`; writes nothing, exit 1 when a
stored row would differ, be refused or a new row be drafted); re-run 2026-12-07: `keys 295; several spellings 2; stored rows
re-drafted identical 266; differ 0; new 0`. The reviewer's independent check is kept as `q_i5_8_rules_vs_cache.sql` (every rule against
production's label cache, exact else case-folded, and the seed): 0 mismatches (I5 review B4). The wrapper evidence of
`industry_gics` rows now says the cache was looked up on the exact text, else case-folded.

**Per fund** (`q_i5_3`, positions all quarters):

| Fund | Positions | Mapped positions (texts) | Unmapped positions (texts) | No industry | With sub-industry | alias | exact | fuzzy | llm | of which casefold |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 18,663 (36) | 2,538 (6) | 0 | 1,198 | 10,066 | 0 | 63 | 1,551 | 6,983 |
| BCRED | 15,530 | 15,215 (61) | 244 (4) | 71 | 3,610 | 10,405 | 1,383 | 1,085 | 2,299 | 43 |
| Blue Owl | 10,527 | 10,311 (30) | 168 (2) | 48 | 1,099 | 4,147 | 0 | 0 | 0 | 6,164 |
| Apollo | 8,084 | 7,884 (65) | 180 (5) | 20 | 1,655 | 4,847 | 621 | 880 | 1,512 | 24 |
| HPS | 8,442 | 7,101 (74) | 1,060 (12) | 281 | 559 | 2,287 | 182 | 164 | 620 | 3,848 |

The alias, exact, fuzzy and llm columns count positions whose rule matched the exact text; the casefold column counts the rest
of the mapped positions (any source). No industry is the I2 ceiling `industry_filled_missing_max`. Unmapped positions are the
ceilings `industry_gics_unmapped_max` (several_rules is 0).

**Unmapped texts** (`docs/i5_industry_gics.csv`, owner_question unmapped):

| Fund | Text | Positions | Why |
|---|---|---:|---|
| Ares | Consumer Distribution and Retail | 598 | cache Other |
| Ares | Consumer Durables and Apparel | 596 | gate: the cache's Consumer Staples Merchandise Retail is not under the group the text names |
| Ares | Insurance Services | 532 | cache Other |
| Ares | Sports, Media and Entertainment | 455 | not in cache |
| Ares | Consumer Staples Distribution and Retail | 231 | gate: cache rows Food Distributors (under Food, Beverage & Tobacco in the repository's list) and Food Retail |
| Ares | Consumer Durables & Apparel | 126 | cache Other |
| BCRED | Real Estate Management & Development | 170 | cache Other |
| BCRED | Paper & Forest Products | 37 | cache Other |
| BCRED | Household Durables | 29 | cache Other (exact row) |
| BCRED | Airlines (Passenger Airlines) | 8 | not in cache |
| Blue Owl | Consumer products | 167 | cache rows disagree (one Other) |
| Blue Owl | Investment funds & vehicles | 1 | not in cache |
| Apollo | Household Durables | 84 | cache Other (exact row) |
| Apollo | Real Estate Management & Development | 60 | cache Other |
| Apollo | Paper & Forest Products | 22 | cache Other |
| Apollo | Special Purpose Entity | 9 | cache Other |
| Apollo | Financing | 5 | cache Other |
| HPS | Non-life Insurance | 413 | not in cache |
| HPS | General Industrials | 146 | not in cache |
| HPS | Retailers | 97 | cache Other |
| HPS | Industrial Transportation | 69 | not in cache |
| HPS | Personal Care, Drug and Grocery Stores | 69 | not in cache |
| HPS | Construction and Materials | 61 | not in cache |
| HPS | Finance and Credit Services | 52 | not in cache |
| HPS | Gas, Water and Multi-utilities | 43 | not in cache |
| HPS | Real Estate Investment and Services | 43 | cache Other |
| HPS | Oil, Gas and Coal | 31 | not in cache |
| HPS | Real Estate Management & Development | 24 | cache Other |
| HPS | Household Durables | 12 | cache Other (exact row) |

Several of these are GICS names themselves ("Household Durables", "Real Estate Management & Development", "Paper & Forest
Products") that the cache holds as Other. They stay unmapped: a mapping not derivable from the cache through the gate is the
owner's, not this script's. The HPS texts are its own pre-2025-12-31 list (ICB-style), mostly not in the cache.

**Multi-sector texts against the plan** (`q_i5_5`, `q_i5_6`):

| Fund | Plan basis: texts (rows) | Sheet basis: texts (positions) | Sheet texts mapped |
|---|---:|---:|---:|
| Ares | 2 (914) | 3 (1,281) | 1 |
| BCRED | 0 | 1 (662) | 1 |
| Blue Owl | 3 (352) | 26 (9,636) | 25 |
| Apollo | 1 (5) | 1 (5) | 0 |
| HPS | 19 (4,694) | 19 (4,655) | 10 |

The plan basis (production's own text over production rows, as `q_i0_2`) reproduces the plan's counts exactly. The sheet basis
is the warehouse's `industry_filled` over published positions with production's sector per position. The differences
(`q_i5_6`, minority-sector positions): Blue Owl's extra texts come from commitment positions filled from the same issuer in the
same filing (534 minority positions in 26 texts, production has no industry text there and took the sector from the company);
BCRED's one text from 123 structured finance positions filled from another filing; Ares's third text from 1 position filled
from another filing. HPS's 19 are the plan's 19 company-path texts (476 minority positions, all printed); 9 of them are
unmapped, and the sheet shows production's split for all 19 (owner_question production_several_sectors).

The draft differs from production's commonest sector on 7 texts (owner_question differs_from_production_majority): Ares "Data
Centers" (6), BCRED "Internet & Direct Marketing Retail" (40), Blue Owl "Leisure and entertainment" (122) and "Advertising and
media" (96), HPS "Personal Goods" (49), "Alternative Energy" (29), "Household Goods and Home Construction" (27).

**Tests.** `industry_gics_unmapped_fund_ceiling` (error above the ceiling per fund); `int_industry_gics_one_row`;
`industry_gics_rule_names_valid` (every rule's names in the GICS list and under each other; error on any row);
`industry_gics_rule_overlap`; `industry_rule_key_matches_printed` (extended to industry_gics); `gics_hierarchy_one_parent` and
the seed's unique test. Unit test `int_industry_gics_cases`: mapped by key, case and "(continued)"; FALSE POSITIVES: fund 2's
rule does not map fund 1's same text; a rule outside its dates (before and after) does not map; "Software & Services" does not
map a rule for "Software"; two rules in force give several_rules and no sector. Pytest `pytests/test_industry_gics.py`: the
loader's shape checks and overlap refusal, the seed `--check` and two-parent refusal, the rule file against the wrappers, every
drafted row passes the gate again, and the gate's cases (drafted with and without sub-industry, case-folded, refusals for not in
cache, Other, aggregate, a name not in the list, an unknown source, a text naming another GICS name, disagreeing case-folded rows
and spellings).

What this cannot show: that a fund's industry word means one GICS sector for every company under it (the HPS 19 and the Blue
Owl filled positions show production's company path disagreeing inside one text). A draft copied from production's label cache
agrees with production's label path by construction, so that agreement is not evidence; the case-folded rows also take llm and
fuzzy cache rows that production's own label path does not reach for printed headings. The gate checks names and hierarchy
only, not meaning. The repository's GICS list is older than the current GICS (Food Distributors sits under Food Products), and
the check is only as good as that list. No row is accepted by the owner yet.

## 13. I5b company path

Task I5b, 2026-12-07. Measured on `target/warehouse.duckdb` after the full build `logs/slice_i_I5b_build.log` (`PASS=2054
WARN=146 ERROR=0 TOTAL=2200`). Queries `scripts/text/q_i5b_*.sql`. Input: production's company cache
`data/output/company_gics_cache.csv` (184,709 lines with the header, sha256 465fb2fdd6e9..., file dated 2026-06-23), declared as source
`pipeline.company_gics_cache` and read only by `stg_company_gics`.

**The cache** (`q_i5b_1`): 184,708 rows, 184,708 distinct keys, no key held twice (so `stg_company_gics` keeps every row; its
keep-the-latest rule has nothing to choose), no empty key. Sources: llm 128,241; extracted_industry 18,244; keyword 18,047;
cc_skill 9,910; web_search 6,639; cc_review 3,523; cc_review_auto 73; cc_skill_rekeyed 20; property_exposure_review 9;
structured_finance_review 2. Every sub-industry value is in the seed except 'Other' (84,077 rows).

**Models.** `stg_company_gics` (typed view, unique key). `int_industry_company_gics`: one row per published position of
`int_industry_read`, the issuer through macro `company_name_key`, then the cache by exact key; `company_gics_sub_industry`,
`_industry`, `_industry_group`, `_sector` (seed `gics_hierarchy`), `company_gics_cache_value` (the raw value, also on not_gics
rows), `company_gics_source`, `company_gics_confidence`, `company_status` (hit, not_gics, no_cache_entry, no_issuer_name).
`int_industry_gics_differ`: positions where `text_gics_sector` and `company_gics_sector` are both present and differ, with both
readings, the industry text, the issuer and the source. A listing, not a finding: nothing goes to a held or finding model or the
ledger. `int_industry_read` and `int_industry_gics` do not read the cache or the company models (pytest).

**The key.** Macro `company_name_key` is a SQL copy of `pipeline/gics_classification.py` `_normalize_company_name` (read, not
run): lower case; strip; up to three times remove one legal-form word at the end with an optional comma and white space before it
and a full stop after it, then strip; white space runs to one space; strip; remove trailing `.,;:-`. Python's Unicode white space
and its Unicode word boundary before the legal word are reproduced explicitly (RE2's are ASCII). Two Python behaviours are not
reproduced (case folding of dotless i and long s, and the two-character lower case of a capital dotted I); they occur in 0 issuers
and 0 cache keys (`q_i5b_2`). Production's further lookups when the issuer name misses (a short name before a loan word, the name
as filed, the entity canonical name) are not reproduced: the warehouse looks up the exact key of its own issuer only.

How exactly it reproduces production's key (no Python run, so measured on production's own names and keys):
- Production's issuer names (`q_i5b_6`, every fund in `private_markets_holdings`): of 93,009 distinct CORPORATE names, 82,932
  (89.17 pct) have their SQL key in the cache. Production fills the cache with its own key of exactly these names, so a key the
  SQL built differently would show as a miss. The misses (`q_i5b_7`): 214 names whose SQL key equals a cache key once all
  punctuation and spaces are removed (for example `gc waves holdings inc (mercer)` against the cache's
  `gc waves holdings, inc. (mercer)`): in every example looked at, the two differ in the source name's punctuation, which the
  Python leaves alone too, so these are other spellings in the cache, not a normalisation difference; 62 keys of two characters
  or less (production does not classify those); 1 opaque numeric id (skipped by production); 9,800 others, which look like
  names production never sent to its classifier in this form (for example `DTT ENTERPRISES, LLC` gives `dtt`, which the cache does
  not hold). The SQL cannot tell a never-classified name from a key Python would build differently, so the 89 pct is a lower bound
  on agreement, not proof of it.
- The cache keys under the macro (`q_i5b_8`): 184,584 of 184,708 keys (99.93 pct) are unchanged by it. The 124 it changes are
  keys production's normalisation did not write in that form: hand-entered review keys that still hold a legal form or a final
  full stop (cc_review 48, cc_skill 59, for example `jayhawk buyer, llc`, `ciddan s.a.r.l.`), keys where Python's three passes
  stopped before the last legal word (`hah group`, from four legal words), and keys with a trailing space after the final rstrip
  (`javelin buyer inc `). No example shows the SQL removing something Python keeps.
- Comparing the SQL key's cache value with production's `gics_sub_industry` on its holdings rows (`q_i5b_5`) is not a usable test:
  production's final sub-industry also comes from its label path and fallbacks (1,364 of 2,649 hitting names differ). Recorded,
  not used.

**Per fund, positions by company_status** (`q_i5b_3`, all quarters):

| Fund | Positions | hit | not_gics | no_cache_entry | no_issuer_name | Hit pct | Keys missing |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 3,974 | 3,034 | 14,193 | 0 | 18.7 | 561 |
| BCRED | 15,530 | 9,864 | 4,734 | 932 | 0 | 63.5 | 85 |
| Blue Owl | 10,527 | 8,354 | 1,513 | 660 | 0 | 79.4 | 109 |
| Apollo | 8,084 | 3,388 | 2,823 | 1,873 | 0 | 41.9 | 185 |
| HPS | 8,442 | 4,195 | 2,855 | 1,392 | 0 | 49.7 | 85 |
| All | 63,784 | 29,775 | 14,959 | 19,050 | 0 | 46.7 | 1,004 |

no_cache_entry means the exact key of the warehouse's issuer is not a cache key; it is the ceiling
`company_gics_no_cache_entry_max`. It is mostly the shape of the join, not a count of new companies (corrected in fix round 1;
the first text called these companies production's LLM pass has not classified). The cache is keyed on production's as-filed
names, which often carry a row number or an instrument (`turing holdco, inc. 1`, `cielo bidco limited , first lien term loan 1`,
`q_i5b_4`), and production reaches them by its filed-name and short-name lookups, which the warehouse does not reproduce.

Split of the no_cache_entry positions (`q_i5b_15_miss_split.sql`): each position joined to production's rows of the same
accession and context, put in the first class that holds, in this order: (1) no production row; (2) the key of production's
issuer_name is a cache key (a true difference in the input string); (3) the key of production's canonical_name is a cache key;
(4) production holds a label anyway, through a lookup the warehouse does not reproduce; (5) production leaves it unclassified too.

| Fund | no_cache_entry | 1 no production row | 2 production issuer key in cache | 3 canonical key in cache | 4 production label by another lookup | 5 production unclassified too |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 14,193 | 957 | 74 | 662 | 11,607 | 893 |
| BCRED | 932 | 22 | 25 | 112 | 773 | 0 |
| Blue Owl | 660 | 63 | 0 | 261 | 297 | 39 |
| Apollo | 1,873 | 262 | 35 | 388 | 1,161 | 27 |
| HPS | 1,392 | 0 | 37 | 38 | 1,238 | 79 |
| All | 19,050 | 1,304 | 171 | 1,461 | 15,076 | 1,038 |

These equal the reviewer's independent count class for class. In 17,315 of the 19,050 positions (90.9 pct) the warehouse issuer
is the same string as production's issuer_name on the same row (the reviewer counted 17,363; the 48 between the two are not
explained here: the reviewer's string comparison is not recorded; `q_i5b_15` compares exactly). Only class 5 (1,038) and class 1
(1,304, which cannot be told apart) are candidates for a company production's classifier has not seen. The per-fund ceiling is a
measurement of the join, not a count of new companies. Examples of the join's shape: Ares's issuers join several companies
(`High Street Buyer, Inc. and High Street Holdco LLC`; the cache holds `high street buyer` and the long form with the
instrument); Blue Owl's carry a dba (`Oranje Holdco, Inc. (dba KnowBe4)`; the cache holds the form with ` 1` and
`oranje holdco`). The exact-key rule leaves these out on purpose (a prefix or nearest match is not a reading of production's key).
The cache can also hold different values for one company's filed forms (for example the Eagle Football keys hold 'Other',
'Movies & Entertainment' and 'Diversified Support Services' for numbered forms of one loan). not_gics is a cache value 'Other'.

**Hits by source** (`q_i5b_10`, share of the fund's hits):

| Fund | cc_review | extracted_industry | web_search | llm | cc_skill | keyword |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 1,052 (26.5) | 920 (23.2) | 881 (22.2) | 668 (16.8) | 266 (6.7) | 187 (4.7) |
| BCRED | 3,517 (35.7) | 1,822 (18.5) | 2,613 (26.5) | 1,518 (15.4) | 8 (0.1) | 386 (3.9) |
| Blue Owl | 2,474 (29.6) | 1,004 (12.0) | 2,796 (33.5) | 1,509 (18.1) | 120 (1.4) | 451 (5.4) |
| Apollo | 755 (22.3) | 1,101 (32.5) | 651 (19.2) | 711 (21.0) | 18 (0.5) | 152 (4.5) |
| HPS | 1,188 (28.3) | 1,235 (29.4) | 1,193 (28.4) | 438 (10.4) | 6 (0.1) | 135 (3.2) |

12 to 33 pct of each fund's hits rest on a cache row copied from a printed industry (extracted_industry): for those the company
path is not independent of the text path. The LLM alone (llm) gives 10 to 21 pct; web search 19 to 34 pct; production's review
passes (cc_review) 22 to 36 pct.

**Positions with no cache entry per fund and quarter** (`q_i5b_11`; full list with the five largest keys per quarter in
`docs/i5b_company_gics_no_cache_entry.csv`, 77 rows, `scripts/text/i5b_export_no_cache_entry.py`, which compiles the query with
dbt; since fix round 1 with a column per class of the split above). At 2026-03-31: Ares 927 of 1,419 (65.3 pct, 325 keys), Apollo
181 of 778 (23.3 pct), HPS 158 of 813 (19.4 pct), BCRED 109 of 1,291 (8.4 pct), Blue Owl 12 of 864 (1.4 pct). The latest quarter
of each fund: Ares 2026-09-30 957 of 1,422 (67.3 pct), Apollo 2026-09-30 262 of 786 (33.3 pct), HPS 2026-06-30 170 of 796 (21.4
pct), BCRED 2026-06-30 128 of 1,234 (10.4 pct), Blue Owl 2026-09-30 63 of 807 (7.8 pct).

The figure for "new companies per fund and quarter" is column `c5_prod_unclassified` (production unclassified too), with
`c1_no_production_row` beside it. At 2026-03-31: Ares 88, Blue Owl 3, Apollo 1, BCRED 0, HPS 0 (and BCRED 2 with no production
row). In each fund's latest quarter production has no rows yet for Ares, Apollo and Blue Owl (2026-09-30: all 957, 262 and 63 are
class 1, not attributable); HPS 2026-06-30 and BCRED 2026-06-30 have 0 in class 5. The cache file is dated 2026-06-23.

**Where the two sectors differ** (`q_i5b_12`, `q_i5b_14`; positions with both sectors present):

| Fund | Both present | Agree | Differ | Agree pct | Agree pct, cache row not copied from printed industry | Agree pct, copied (extracted_industry) |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 3,506 | 2,275 | 1,231 | 64.9 | 63.5 | 69.0 |
| BCRED | 9,710 | 6,708 | 3,002 | 69.1 | 65.6 | 84.0 |
| Blue Owl | 8,237 | 5,639 | 2,598 | 68.5 | 67.0 | 79.5 |
| Apollo | 3,292 | 2,492 | 800 | 75.7 | 71.7 | 84.0 |
| HPS | 3,557 | 2,630 | 927 | 73.9 | 67.7 | 87.3 |

Ten largest differing pairs per fund (industry text: text sector against company sector, positions):
- Ares: Software and Services IT/Industrials 222; Software and Services IT/Health Care 119; Financial Services Financials/Industrials
  91; Software and Services IT/Consumer Discretionary 77; Household and Personal Products Consumer Staples/Consumer Discretionary 54;
  Food and Beverage Consumer Staples/Real Estate 50; Insurance Financials/Industrials 46; Software and Services IT/Real Estate 41;
  Capital Goods Industrials/IT 37; Retailing and Distribution Consumer Discretionary/Consumer Staples 36.
- BCRED: Software IT/Industrials 307; Distributors Consumer Discretionary/Industrials 155; Software IT/Financials 138; Professional
  Services Industrials/Financials 109; Software IT/Health Care 109; Software IT/Communication Services 92; Insurance
  Financials/Industrials 86; IT Services IT/Industrials 84; Health Care Technology Health Care/Financials 82; Health Care Providers
  & Services Health Care/Industrials 73.
- Blue Owl: Financial services Financials/Industrials 189; Household products Consumer Staples/Industrials 111; Business services
  Industrials/IT 108; Healthcare technology Health Care/Industrials 106; Internet software and services IT/Industrials 98;
  Healthcare providers and services Health Care/Industrials 96; Financial services Financials/IT 89; Healthcare equipment and
  services Health Care/Materials 82; Buildings and real estate Real Estate/Industrials 79; Insurance Financials/Health Care 78.
- Apollo: Professional Services Industrials/Financials 61; Financial Services Financials/Industrials 52; IT Services IT/Industrials
  51; Diversified Consumer Services Consumer Discretionary/Health Care 44; Software IT/Industrials 44; Health Care Equipment &
  Supplies Health Care/Industrials 34; Health Care Providers & Services Health Care/Industrials 34; Software IT/Health Care 28;
  Aerospace & Defense Industrials/Energy 26; Commercial Services & Supplies Industrials/IT 25.
- HPS: Software and Computer Services IT/Industrials 90; Investment Banking and Brokerage Services Financials/Industrials 51; Medical
  Equipment and Services Health Care/Industrials 33; Software IT/Industrials 31; Pharmaceuticals and Biotechnology Health
  Care/Industrials 27; Software and Computer Services IT/Materials 25; Software and Computer Services IT/Real Estate 23; Consumer
  Services Consumer Discretionary/Communication Services 22; Industrial Engineering Industrials/IT 22; Industrial Support Services
  Industrials/Financials 21.

A difference says the fund's word for the industry and production's classifier of the company give different sectors; it does not
say which is right, and many are expected (a software company serving industrial customers). Even the copied rows differ 13 to 31
pct of the time: an extracted_industry row was copied from some fund's printed industry for that company name, not necessarily
this fund's text, or through another text path.

**Positions with no industry_filled** (`q_i5b_13`; the I2 ceiling after the owner's decision): BCRED 71: 10 get a company sector
(llm, all Financials: cash 7, structured finance 3), 7 not_gics, 54 no entry (all 31 joint ventures). Blue Owl 48: 20 get one
(joint ventures, web_search, Financials), 25 not_gics (all 21 commitments), 3 no entry. Apollo 20: 0 (1 not_gics, 19 no entry).
HPS 281: 59 get one (joint ventures 11 of 11, cc_review; structured finance 48 of 270, cc_review, llm, web_search; all
Financials), 217 not_gics, 5 no entry. In all, 89 of the 420 positions with no industry text get a company sector, all Financials.
These rows are fund vehicles, cash and structured finance, where a company sector is a weak notion; it is kept beside the empty
text, never filled into `industry_filled`.

**Tests.** `stg_company_gics`: unique and not_null key, not_null sub-industry and source. `int_industry_company_gics`: not_null
keys and status, accepted status values; ceiling test `company_gics_no_cache_entry_fund_ceiling` (error above, per fund).
`int_industry_gics_differ`: not_null keys and both sectors. Unit test `int_industry_company_gics_cases` (real cache keys where
marked): a hit ('Aegion Corporation'); a legal-form pair joined as production joins it ('Aegion Corp.', same key); a legal-form
pair kept apart as production keeps it ('Berlin Packaging L.L.C.' gives `berlin packaging l.l.c`, 'Berlin Packaging LLC' gives
`berlin packaging`: two cache rows with two sub-industries in the real cache); FALSE POSITIVES: 'Acme' not matched by the longer
cache key `acme widgets`, 'Acme Widgets Services' not matched by the shorter one; a miss; not_gics with the raw value kept; a hit
from an extracted_industry row keeps that source; no_issuer_name for a null issuer and for 'Inc.'. Unit test
`int_industry_gics_differ_cases`: two listed (one with source extracted_industry), FALSE POSITIVES not listed: same sector with
different sub-industries, no text sector, no company sector. Data test `company_name_key_cases` (reads no model; in the CI
fixture too): 12 real cache keys and 15 cases read off the Python by hand, among them FALSE POSITIVES: a legal word inside a longer
word ('Disco', 'Fooinc') and after a non-ASCII letter ('Cafeag' with e-acute: Python sees no word boundary, RE2 would). CI fixture
`tests/ci_fixture_expected_company_gics.sql`. Pytest (`pytests/test_text_models_no_production.py`, extended; no earlier pytest
checked writes, so the write checks are new): only `stg_company_gics` calls the cache source; no text-path model
(`int_industry_read`, `int_industry_read_ungraded`, `int_industry_gics`, `int_industry_gics_rule`, any `int_text_*` or covered
model) has the company models above it; no model, macro or data test holds a SQL write statement (COPY TO, EXPORT DATABASE,
ATTACH) or an external materialization, and the profile's database files are not under `data/`; the only Python under
`warehouse/` that names the cache file is the CI fixture runner, which copies the fixture's own cache into its work folder; each
check with a planted violation and a false positive.

**Owner question (fix round 1).** Should the warehouse reproduce production's filed-name and short-name lookups to raise coverage?
They would reach most of class 4 above (15,076 positions). But the cache holds different values for one company's filed forms
(the Eagle Football keys: 'Other', 'Movies & Entertainment', 'Diversified Support Services'), so a rule for choosing between them
would be needed first (production's own rule takes the filed form only where every filed form of the issuer carries one label).
Until the owner decides, the warehouse keeps the exact key of its own issuer.

What this cannot show: whether production's company label is right. An LLM reading a name alone is a guess, and so is a web search
read by a model; neither is checked against the company's own business here. Agreement between the two paths where the cache row
was copied from the printed industry (extracted_industry) is not evidence: it compares fund text with fund text. Agreement or
difference elsewhere is consistency between two readings, not correctness of either. The exact-key join leaves out companies the
cache holds under another spelling, so a no_cache_entry position is not proof the company was never classified. Production's key
merges names that differ only by words its suffix list removes ('Holdings', 'Group', 'International', 'Company' as well as legal
forms: 'Ascensus Group Holdings, Inc.' and 'Ascensus Holdings, Inc.' share the key `ascensus`); the warehouse inherits that by
design. Pre-2023 GICS names still in the seed (for example "Specialty Stores") count as a hit, so a hit is not proof the name is
current GICS.

## 14. I6 corrections

Task I6 (2026-12-07). The 328 industry corrections (`extracted_industry`) are a test set for the read (spec 19-T11), in the pattern
of the class corrections (task C10). Seed `correction_field` step `industry` (was `deferred`); `int_correction_screen` passes them
on (two corrections of one position conflict when their page keys differ); `int_correction_industry` compares each with the
printed industry of the read (`industry_text` of macro `industry_printed_read`, the definition `int_industry_read` uses: the
printed part of `int_industry_read_ungraded` moved into a macro unchanged, because the read's fill reads `int_name_corrected`,
which reads `int_correction_application`, a cycle). The key is `page_heading_key`: case, "(continued)", bracketed marks and
spacing are not differences. `int_correction_application` takes the outcome. Owner answer 5: a correction the read does not
reproduce is `no_op` `held_for_owner`, listed with both values in `docs/i6_industry_corrections.csv`
(`scripts/text/i6_export_list.py`, query `q_i6_5_owner_list.sql`) and applied to nothing. `int_industry_corrected` (one row per
published position) carries the industry after corrections, equal to the read on every row, with the correction beside it.

Outcomes per fund and store (`q_i6_1_outcomes.sql`):

| Fund | Store | Key | Outcome | Corrections |
|---|---|---|---|---:|
| Apollo | row_corrections | identifier_native | no_op reproduced_by_read | 100 |
| Apollo | row_corrections | production_bridge | no_op reproduced_by_read | 1 |
| HPS | row_corrections_by_context | context | no_op held_for_owner | 227 |

The Apollo bridge row is the position placed after corrections (2025-03-31): its industry_text comes from the corrected page read
("Entertainment") and equals the value. None is rejected, not published or a withdrawal.

Held rows by value (`q_i6_3_held_by_value.sql`), all HPS, value "Structured Finance":

| Printed heading | Rule reads it as | Value vs heading (page key) | industry_text | Corrections | Quarters |
|---|---|---|---|---:|---|
| Structured Finance Investments | not_industry (structured_finance) | differs | (none) | 190 | 2023-03-31 to 2025-12-31 |
| Structured Finance | not_industry (structured_finance) | equal | (none) | 37 | 2026-03-31 to 2026-06-30 |

The 37 equal the printed heading but are still held: the HPS `industry_heading` rule lists "Structured Finance" as a not_industry
entry, so the read gives no industry for those positions, and the correction names one. Section 6 (task I0) counted them as
"equal to the printed heading"; under the I6 rule (reproduced only where the correction equals the read's `industry_text`) they
are held. The owner list carries two question texts on the 227 rows (one for the 190 under "Structured Finance Investments", one
for the 37 under "Structured Finance", differing only in the heading named; corrected in task I9, the text said "the same question
for all 227"), but they ask for one
decision: is "Structured Finance" to be an industry for these positions? Yes would be a change to the HPS `industry_heading` rule
(its not_industry entries), not 227 row corrections.

Reproduced rows: 22 Apollo values (corrected in task I9, the text said 24; `q_i6_3` lists 22 Apollo rows, the bridge row's
"Entertainment" among them), each equal to the printed heading and to `industry_text` (`q_i6_3`), largest Health Care
Providers & Services 23, Electrical Equipment 22, Asset Backed Securities 10.

Deferred counts (`q_i6_2_all_outcomes.sql`, var `correction_outcome_max`): `deferred|field_not_held` 1,478 -> 1,150 (-328, a fall
as expected), `no_op|reproduced_by_read` 772 -> 873 (+101), new pair `no_op|held_for_owner` 0 -> 227. 101 + 227 = 328. No other
pair moved. Per-fund ceilings: var `industry_correction_outcome_max` (test `baseline_int_correction_industry_outcomes`, warn).
`int_industry_corrected` (`q_i6_4_corrected_check.sql`): no position's industry_text or industry_filled differs from the read.

Tests: `int_correction_industry_not_deferred` (0), `int_industry_corrected_equals_read` (0; to be relaxed when the owner releases
corrections), `int_industry_corrected_one_row`, `int_correction_outcome_listed` (held_for_owner added); unit tests
`int_correction_industry_decisions` (reproduced, held, held under a not_industry heading whether the value equals it or not,
target not a position, not published, withdrawals, no heading; FALSE POSITIVES: '(Continued)', case and spacing reproduced; a
screen-rejected correction and a correction of another field give no row), `int_industry_corrected_cases` (the read stands on
reproduced and held; an applied outcome, none today, would set the value: releasing is a status change), and three industry
cases in `int_correction_application_outcomes`. CI fixture: one agreeing ('technology (Continued)' under Technology: reproduced)
and one differing ('Health Care Services' under Healthcare: held) correction.

What this cannot show: whether a typed correction was right. `reproduced` means the correction and the page agree, which is
consistency: both can be wrong the same way. Production's value equals every correction (section 6), so production cannot test
them; only the page can. Whether "Structured Finance" is an industry is the owner's question; nothing here answers it.

## 15. I7 against production

Task I7 (2026-12-07), with fix round 1 the same day. Measured on `target/warehouse.duckdb` after the full build of fix round 1
(`logs/dbt.log`: `Done. PASS=2103 WARN=147 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=2250`; no warning from `cmp_industry`). Queries
`scripts/text/q_i7_*.sql`. The first build (`logs/slice_i_I7_build.log`, `PASS=2087 WARN=147 ERROR=0 TOTAL=2234`) gave the same counts
on every field except company_sector, whose changes are listed under "Fix round 1" below.

**Model.** `cmp_industry`: one row per published position (`int_industry_corrected`, all quarters) and field, six fields:
`industry_text` and `industry_filled` against production's `extracted_industry`; `sector`, `industry_group`, `sub_industry` (the text
path, `int_industry_gics`) against production's `gics_sector`, its industry group and `gics_sub_industry`; `company_sector` (the company
path, `int_industry_company_gics`) against `gics_sector`. Production stores no industry group: it is derived from production's
sub-industry through the seed `gics_hierarchy` for the comparison only. Production's row: `cmp_row_set` both sides, published basis,
outside `cmp_excluded_quarter`, as `cmp_name` and `cmp_class`. Status agree, differ, only_here, only_production, both_empty, not_compared.
Text fields are compared raw (agree = same characters) and by the read's key (`page_heading_key`), so a difference in case or
"(continued)" only is a difference with cause `continued_suffix`, never an agreement by accident. Nothing outside the comparison reads
the model (pytest); not built in the CI fixture (it reads production), its unit test runs there.

**production_gics_path.** No model reads production's label cache, so production's path is inferred from production's rows and the
warehouse's own columns. Column `production_gics_path_basis` names the signal; the first that holds sets the path:

| Order | Basis | Path | Signal |
|---:|---|---|---|
| 1 | no_sub_industry | none | production holds no sub-industry |
| 2 | two_issuers | label | the text carries one sub-industry across two or more issuers in the fund (the label path gives one value per text) |
| 3 | several_sub_industries | company | the text carries more than one sub-industry in the fund (so the label path did not set it) |
| 4 | no_text | company | production holds no industry text |
| 5 | gics_name | label | production's text has the key of production's own sub-industry, a GICS name (production's label path maps exact GICS names, section 7) |
| 6 | exact_draft_rule | label | the position's industry_filled has production's text key and maps through a rule drafted from the exact text (not `_casefold`) to production's sub-industry, or, where the rule holds none, to production's sector and industry group |
| 7 | company_value | company | production's sub-industry equals the warehouse's company-cache value (reproduced) |
| 8 | none_holds | cannot_tell | anything else |

Signals 5 and 6 are fix round 1; they need no second issuer. Signal 6 is itself by construction: the rule was copied from production's
label cache, so it shows which path is consistent with the data, not which path production ran. A case-folded draft is never a label
signal (production's label path does not look the printed text up case-folded). The issuer count uses production's issuer_name as
stored: HPS's numbered names ("X 1", "X 2") count as separate issuers. Inferred, not reproduced. The HPS carry-back (section 4) cannot
be told from the company path; both show as `company`.

Bases over compared positions (`q_i7_13`): two_issuers Ares 18,512, BCRED 15,291, Blue Owl 7,376, Apollo 7,211, HPS 2,521;
several_sub_industries 125, 26, 304, 5, 5,361; no_text 2, 22, 1,736, 0, 9; gics_name 0, 20, 0, 40, 23; exact_draft_rule 0, 19, 0, 5, 35;
company_value 4, 0, 17, 9, 0; none_holds 0, 37, 1, 0, 66; no_sub_industry 1,136, 84, 285, 28, 427.

**Causes, in order** (first test that holds; `tests_matched` lists every test that holds):

| # | Cause | Fields | Rule |
|---|---|---|---|
| 1 | continued_suffix | text | the values differ, their keys are equal |
| 2 | correction | text | the position has an industry correction whose value has production's key; this layer's value has another key or none |
| 3 | non_industry_section | text, text GICS | the read's status is not_industry (commitments, joint venture, structured finance, cash) |
| 4 | production_value_not_a_fund_industry | text | production's value has a key that no industry_text of the fund has (any quarter) |
| 5 | this_layer_no_heading | text, text GICS | the read's status is no_heading_at_level |
| 6 | production_no_industry | text | this layer has a value, production none |
| 7 | this_layer_unmapped | text GICS | gics_status unmapped |
| 8 | rule_names_no_sub_industry | sub_industry | the rule maps the text but holds no sub-industry; production holds one |
| 9 | production_no_sector | text GICS, company | this layer has a value, production no sub-industry |
| 10 | draft_from_casefold_cache_row | text GICS | label path, same text key on both sides, the rule's draft_source ends `_casefold` |
| 11 | production_label_path | text GICS, company | production_gics_path label |
| 12 | company_cache_other | company | company_status not_gics (the cache holds Other) |
| 13 | production_company_path | text GICS; company | text GICS: production_gics_path company. company_sector: path company with basis company_value or no_text (reproduced, or production has no text) |
| 14 | production_company_value_not_reproduced | company | path company and the warehouse's lookup of production's company cache is a hit with another value or has no entry (cause_detail hit_other_value, no_cache_entry) |
| 15 | not_yet_explained | all | anything else |
| - | production_no_row | all | every not_compared row (excluded quarter, one side only, no production row): counted, not a difference |

Causes added to the plan's list, each because the data shows a class the list does not cover: `production_value_not_a_fund_industry`
(Apollo's 10 cash rows where production's industry is a company-group name), `this_layer_no_heading` (the Ares 10 of section 9),
`production_no_industry` (BCRED 98 at 2024-12-31 and Ares 8 where production has a row but no industry), `rule_names_no_sub_industry`
(191 of 266 rules hold no sub-industry, section 12), `production_no_sector`, `draft_from_casefold_cache_row`, `company_cache_other`,
`production_company_value_not_reproduced` (fix round 1).

**Overlaps of non_industry_section** (`q_i7_11`): on the text GICS fields non_industry_section is assigned although a production-path
cause also holds on these rows (tests_matched):

| Fund | Field | non_industry_section | also production_label_path | also production_company_path |
|---|---|---:|---:|---:|
| BCRED | sector | 164 | 164 | 0 |
| BCRED | industry_group | 164 | 164 | 0 |
| BCRED | sub_industry | 164 | 164 | 0 |
| Blue Owl | sector | 796 | 0 | 599 |
| Blue Owl | industry_group | 963 | 0 | 766 |
| Blue Owl | sub_industry | 1,707 | 0 | 1,694 |
| HPS | sector | 128 | 6 | 122 |
| HPS | industry_group | 128 | 6 | 122 |
| HPS | sub_industry | 128 | 6 | 122 |

The order puts the section first: these positions' text comes from the issuer's other heading (or none), not from the heading above
them, and that is the difference the row shows first.

**Per fund and field** (`q_i7_1`, positions all quarters; NYE = not_yet_explained):

| Fund | Field | Positions | Compared | Agree | Differ | Only here | Only production | Both empty | Not compared | NYE |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | industry_text | 21,201 | 19,779 | 19,761 | 0 | 8 | 10 | 0 | 1,422 | 0 |
| Ares | industry_filled | 21,201 | 19,779 | 19,770 | 1 | 8 | 0 | 0 | 1,422 | 0 |
| Ares | sector | 21,201 | 19,779 | 17,307 | 5 | 118 | 1,331 | 1,018 | 1,422 | 0 |
| Ares | industry_group | 21,201 | 19,779 | 17,307 | 5 | 118 | 1,331 | 1,018 | 1,422 | 0 |
| Ares | sub_industry | 21,201 | 19,779 | 1,194 | 0 | 0 | 17,449 | 1,136 | 1,422 | 0 |
| Ares | company_sector | 21,201 | 19,779 | 2,520 | 1,208 | 0 | 14,915 | 1,136 | 1,422 | 0 |
| BCRED | industry_text | 15,530 | 15,499 | 15,237 | 0 | 98 | 164 | 0 | 31 | 0 |
| BCRED | industry_filled | 15,530 | 15,499 | 15,237 | 123 | 98 | 41 | 0 | 31 | 0 |
| BCRED | sector | 15,530 | 15,499 | 14,969 | 163 | 82 | 283 | 2 | 31 | 0 |
| BCRED | industry_group | 15,530 | 15,499 | 14,943 | 189 | 82 | 283 | 2 | 31 | 0 |
| BCRED | sub_industry | 15,530 | 15,499 | 3,486 | 123 | 0 | 11,806 | 84 | 31 | 0 |
| BCRED | company_sector | 15,530 | 15,499 | 6,809 | 3,048 | 0 | 5,558 | 84 | 31 | 0 |
| Blue Owl | industry_text | 10,527 | 9,719 | 7,739 | 0 | 0 | 17 | 1,963 | 808 | 0 |
| Blue Owl | industry_filled | 10,527 | 9,719 | 7,739 | 17 | 1,918 | 0 | 45 | 808 | 0 |
| Blue Owl | sector | 10,527 | 9,719 | 8,546 | 715 | 255 | 173 | 30 | 808 | 0 |
| Blue Owl | industry_group | 10,527 | 9,719 | 8,334 | 927 | 255 | 173 | 30 | 808 | 0 |
| Blue Owl | sub_industry | 10,527 | 9,719 | 882 | 123 | 13 | 8,429 | 272 | 808 | 0 |
| Blue Owl | company_sector | 10,527 | 9,719 | 5,950 | 1,762 | 3 | 1,722 | 282 | 808 | 1 |
| Apollo | industry_text | 8,084 | 7,298 | 7,280 | 0 | 0 | 10 | 8 | 786 | 0 |
| Apollo | industry_filled | 8,084 | 7,298 | 7,280 | 0 | 0 | 10 | 8 | 786 | 0 |
| Apollo | sector | 8,084 | 7,298 | 7,107 | 0 | 10 | 163 | 18 | 786 | 0 |
| Apollo | industry_group | 8,084 | 7,298 | 7,107 | 0 | 10 | 163 | 18 | 786 | 0 |
| Apollo | sub_industry | 8,084 | 7,298 | 1,473 | 0 | 0 | 5,797 | 28 | 786 | 0 |
| Apollo | company_sector | 8,084 | 7,298 | 2,371 | 771 | 0 | 4,128 | 28 | 786 | 0 |
| HPS | industry_text | 8,442 | 8,442 | 8,161 | 0 | 0 | 272 | 9 | 0 | 0 |
| HPS | industry_filled | 8,442 | 8,442 | 8,161 | 0 | 0 | 272 | 9 | 0 | 0 |
| HPS | sector | 8,442 | 8,442 | 6,456 | 439 | 206 | 1,120 | 221 | 0 | 29 |
| HPS | industry_group | 8,442 | 8,442 | 6,191 | 704 | 206 | 1,120 | 221 | 0 | 29 |
| HPS | sub_industry | 8,442 | 8,442 | 559 | 0 | 0 | 7,456 | 427 | 0 | 0 |
| HPS | company_sector | 8,442 | 8,442 | 3,202 | 993 | 0 | 3,820 | 427 | 0 | 55 |

Not compared = production_no_row (`q_i7_9`): Ares 1,422, Blue Owl 807 and Apollo 786 are 2026-09-30, a quarter production has no rows for
(excluded_quarter); BCRED 31 (1 to 5 a quarter) and Blue Owl 1 are published on one side only (one_side).

**Differences by cause** (`q_i7_2`; all are also the numbers of var `cmp_industry_max`, `q_i7_3`). Zero causes are left out.
- industry_text: Ares production_no_industry 8, this_layer_no_heading 10. BCRED production_no_industry 98, non_industry_section 164
  (structured finance 133, joint ventures 31). Blue Owl non_industry_section 17 (commitments). Apollo production_value_not_a_fund_industry
  10 (cash rows, production holds the company group). HPS correction 227 ("Structured Finance"), non_industry_section 45.
  continued_suffix 0 in every fund: production's extracted_industry already drops "(continued)", and no case-only difference exists.
- industry_filled: as industry_text, except Ares this_layer_no_heading 1 (a no-heading row filled from another filing with another
  industry; the other 9 agree), BCRED non_industry_section 164 (123 filled from another filing with a value production does not hold, 41
  empty), Blue Owl non_industry_section 1,935 (1,918 commitments filled from the issuer where production has no text, 17 differ).
- sector: Ares this_layer_unmapped 1,331, production_no_sector 118, draft_from_casefold_cache_row 4 ("Data Centers"),
  this_layer_no_heading 1. BCRED this_layer_unmapped 242, non_industry_section 164, production_no_sector 82, production_label_path 40
  ("Internet & Direct Marketing Retail"). Blue Owl non_industry_section 796, production_company_path 155, this_layer_unmapped 134,
  production_no_sector 58. Apollo this_layer_unmapped 163, production_no_sector 10. HPS this_layer_unmapped 992, production_company_path 410,
  production_no_sector 206, non_industry_section 128, not_yet_explained 29.
- industry_group: as sector, plus BCRED production_company_path 26, Blue Owl non_industry_section 963 and production_company_path 200,
  HPS production_company_path 675 (rows where the sector agrees and the group does not).
- sub_industry: rule_names_no_sub_industry Ares 16,108, BCRED 11,523, Blue Owl 6,724, Apollo 5,634, HPS 6,336; this_layer_unmapped as
  sector; non_industry_section BCRED 164, Blue Owl 1,707, HPS 128; Ares this_layer_no_heading 10. No mapped sub-industry differs from
  production's.
- company_sector: production_label_path Ares 16,118, BCRED 8,584, Blue Owl 3,429, Apollo 4,894, HPS 1,689; production_company_path Blue
  Owl 10 (all basis no_text); production_company_value_not_reproduced Blue Owl 32 (no_cache_entry 32), HPS 1,406 (hit_other_value 652,
  no_cache_entry 754); company_cache_other Ares 5, BCRED 22, Blue Owl 12, Apollo 5, HPS 1,663; production_no_sector Blue Owl 3;
  not_yet_explained Blue Owl 1, HPS 55. Of the HPS production_company_value_not_reproduced rows, 648 of the 652 hit_other_value rows and
  728 of the 754 no_cache_entry rows are dated on or before 2025-09-30 (`q_i7_12`), the period of production's HPS carry-back
  (`gics_industry_carry_back`, section 4): for those rows the carry-back cannot be told from the company path. All 1,406 have basis
  several_sub_industries: production's text carries more than one sub-industry, and the warehouse's exact-key lookup does not give
  production's value. No company_sector row is reproduced and different: "production's sub equals the company value" is agreement there.

**Ten largest differing pairs per fund, industry text** (`q_i7_10`; field industry_text, status differ, only_here or only_production;
"(empty)" for a missing side; fewer than ten exist in every fund):

| Fund | This layer | Production | Cause | Positions |
|---|---|---|---|---:|
| Ares | (empty) | Technology Hardware and Equipment | this_layer_no_heading | 9 |
| Ares | Consumer Durables and Apparel | (empty) | production_no_industry | 2 |
| Ares | Consumer Services | (empty) | production_no_industry | 2 |
| Ares | Energy | (empty) | production_no_industry | 2 |
| Ares | Household and Personal Products | (empty) | production_no_industry | 2 |
| Ares | (empty) | Consumer Services | this_layer_no_heading | 1 |
| BCRED | Financial Services | (empty) | production_no_industry | 98 |
| BCRED | (empty) | Trading Companies & Distributors | non_industry_section | 67 |
| BCRED | (empty) | Transportation Infrastructure | non_industry_section | 66 |
| BCRED | (empty) | Specialty Retail | non_industry_section | 31 |
| Blue Owl | (empty) | U.S. Retirement and Benefits Partners | non_industry_section | 14 |
| Blue Owl | (empty) | STS Aviation Group | non_industry_section | 3 |
| Apollo | (empty) | GSI | production_value_not_a_fund_industry | 4 |
| Apollo | (empty) | Swissport | production_value_not_a_fund_industry | 3 |
| Apollo | (empty) | GAT | production_value_not_a_fund_industry | 2 |
| Apollo | (empty) | Alliance Ground International | production_value_not_a_fund_industry | 1 |
| HPS | (empty) | Structured Finance | correction | 227 |
| HPS | (empty) | Telecommunications Service Providers | non_industry_section | 37 |
| HPS | (empty) | Software | non_industry_section | 6 |
| HPS | (empty) | Travel and Leisure | non_industry_section | 2 |

No industry_text differs with both sides present. Blue Owl's two production values are company names on commitment rows.

**Ten largest differing pairs per fund, sector** (`q_i7_8`; field sector, status differ, with this layer's industry_filled and
production's text; Apollo has none):

| Fund | industry_filled | Production text | This layer | Production | Cause | Positions |
|---|---|---|---|---|---|---:|
| Ares | Data Centers | Data Centers | Real Estate | Information Technology | draft_from_casefold_cache_row | 4 |
| Ares | Commercial & Professional Services | Consumer Services | Industrials | Consumer Discretionary | this_layer_no_heading | 1 |
| BCRED | Diversified Financial Services | Trading Companies & Distributors | Financials | Industrials | non_industry_section | 67 |
| BCRED | Diversified Financial Services | Transportation Infrastructure | Financials | Industrials | non_industry_section | 56 |
| BCRED | Internet & Direct Marketing Retail | Internet & Direct Marketing Retail | Information Technology | Consumer Discretionary | production_label_path | 40 |
| Blue Owl | Financial services | (empty) | Financials | Industrials | non_industry_section | 55 |
| Blue Owl | Leisure and entertainment | Leisure and entertainment | Communication Services | Consumer Discretionary | production_company_path | 40 |
| Blue Owl | Internet software and services | (empty) | Information Technology | Industrials | non_industry_section | 38 |
| Blue Owl | Healthcare technology | (empty) | Health Care | Industrials | non_industry_section | 30 |
| Blue Owl | Leisure and entertainment | (empty) | Communication Services | Consumer Discretionary | non_industry_section | 30 |
| Blue Owl | Healthcare equipment and services | (empty) | Health Care | Materials | non_industry_section | 27 |
| Blue Owl | Infrastructure and environmental services | Infrastructure and environmental services | Industrials | Information Technology | production_company_path | 27 |
| Blue Owl | Advertising and media | Advertising and media | Communication Services | Information Technology | production_company_path | 24 |
| Blue Owl | Financial services | (empty) | Financials | Information Technology | non_industry_section | 22 |
| Blue Owl | Household products | (empty) | Consumer Staples | Industrials | non_industry_section | 22 |
| HPS | Industrial Support Services | Industrial Support Services | Industrials | Financials | production_company_path | 54 |
| HPS | Personal Goods | Personal Goods | Consumer Staples | Consumer Discretionary | production_company_path | 49 |
| HPS | Software and Computer Services | Software and Computer Services | Information Technology | Health Care | production_company_path | 38 |
| HPS | Investment Banking and Brokerage Services | Investment Banking and Brokerage Services | Financials | Industrials | production_company_path | 34 |
| HPS | Media | Media | Communication Services | Real Estate | production_company_path | 30 |
| HPS | Alternative Energy | Alternative Energy | Utilities | Materials | not_yet_explained | 29 |
| HPS | Pharmaceuticals and Biotechnology | Pharmaceuticals and Biotechnology | Health Care | Industrials | production_company_path | 27 |
| HPS | Software and Computer Services | Software and Computer Services | Information Technology | Materials | production_company_path | 25 |
| HPS | Household Goods and Home Construction | Household Goods and Home Construction | Consumer Discretionary | Industrials | production_company_path | 20 |
| HPS | Software and Computer Services | Software and Computer Services | Information Technology | Industrials | production_company_path | 20 |

Over all fields (`q_i7_5`), the largest differing pairs in every fund but HPS are company_sector rows under production_label_path
(production's label path set the sector from the text; the company cache gives another), for example Ares Industrials/Information
Technology 232, BCRED Industrials/Information Technology 447, Blue Owl Industrials/Financials 207, Apollo Industrials/Information
Technology 88.

**not_yet_explained** (114 rows after fix round 1, 175 before; every one listed in `docs/i7_not_yet_explained.csv`, query `q_i7_4`):
Blue Owl company_sector 1, HPS sector 29, industry_group 29, company_sector 55. All have basis none_holds (cannot_tell). HPS sector and
industry_group: "Alternative Energy", single-issuer text, whose exact draft maps to Utilities while production holds Materials
(Specialty Chemicals), so no label signal holds. company_sector: HPS "Alternative Energy" 29, "Electronic and Electrical Equipment" 12
and "Real Estate and Investment Services" 2 (case-folded drafts: not a label signal), "Household Durables" 12 (unmapped); Blue Owl
"Investment funds & vehicles" 1 (unmapped). No cause was made for them. Ceiling per fund and field in `cmp_industry_max`.

**Agreement and how it was made** (`q_i7_6`, `q_i7_7`). Every `industry_gics` rule was drafted from production's label cache (section
12). Where the draft took the exact text (draft_source not `_casefold`), agreement with production's label path on a text GICS field
is by construction. Sector agreement split by draft and by production_gics_path:

| Fund | Agree | Exact draft | of which label path | of which company path | Case-folded draft | of which label path | of which company path | Other path |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 17,307 | 10,929 | 10,927 | 2 | 6,378 | 6,378 | 0 | 0 |
| BCRED | 14,969 | 14,932 | 14,910 | 22 | 37 | 11 | 26 | 0 |
| Blue Owl | 8,546 | 3,538 | 3,180 | 358 | 5,008 | 4,063 | 945 | 0 |
| Apollo | 7,107 | 7,093 | 7,093 | 0 | 14 | 14 | 0 | 0 |
| HPS | 6,456 | 3,176 | 2,483 | 693 | 3,280 | 66 | 3,189 | 25 |

("Other path" is cannot_tell, counted once, not split by draft.) The exact-draft, label-path column (Ares 10,927, BCRED 14,910, Blue Owl
3,180, Apollo 7,093, HPS 2,483) is agreement by construction; part of it is label path only because of signal exact_draft_rule, which
is the same rule agreeing, so it adds no evidence. The case-folded drafts rest on a cache row production's label path does not look up
for the printed text; their agreement under the label path (Ares 6,378, Blue Owl 4,063) still comes from the same cache, so it is not
independent either. Agreement where production took the company path (HPS 3,882, Blue Owl 1,303) compares the fund's word with
production's company classifier: two readings, not proof, and not fully independent, because production's company cache itself holds
rows drafted from a printed industry (source extracted_industry, section 13). company_sector agrees on Ares 2,520, BCRED 6,809, Blue
Owl 5,950, Apollo 2,371, HPS 3,202 rows; of these 616, 1,529, 771, 848 and 1,105 rest on a company cache row copied from a printed
industry (source extracted_industry), so text is compared with text there.

**Tests.** Unit test `cmp_industry_causes` (25 positions after fix round 1, six rows each: agree; one case per cause; FALSE POSITIVES:
a case-only and a "(continued)" difference are continued_suffix, never not_yet_explained; a correction whose value is not production's
is not correction; production's value that is a fund industry is not production_value_not_a_fund_industry; an exact draft under the
label path is not draft_from_casefold_cache_row; a case-folded draft is no label signal (ec1: not_yet_explained); every-empty rows under
a not_industry section get no cause; positions in an excluded quarter and on one side only are production_no_row, not differences;
label path from gics_name (gn1) and from exact_draft_rule (ed1) on single-issuer texts; CAUSE ORDER: correction before
non_industry_section, non_industry_section before production_no_industry, rule_names_no_sub_industry and production_company_path,
production_value_not_a_fund_industry before this_layer_no_heading, rule_names_no_sub_industry before production_label_path,
production_label_path before company_cache_other, company_cache_other before production_company_path, production_company_path (basis
no_text) before production_company_value_not_reproduced (cn1); cp1 and cv1 give the new cause with no entry and with another value). A
planted wrong cause fails it. Data tests: `cmp_industry_key_and_cause` (one row per position and field, all positions, a cause exactly
on difference and not_compared rows, the cause among tests_matched, values equal to int_industry_corrected's, agree rows equal,
cause_detail exactly on the new cause and equal to the lookup outcome), accepted values (cause, cause_detail, production_gics_path,
production_gics_path_basis), `baseline_cmp_industry_above` (error) and `baseline_cmp_industry_moved` (warn). Pytest
`pytests/test_cmp_industry.py`: nothing outside the comparison reads the model; every fund, field and cause has a recorded number; the
not_yet_explained numbers equal the listed rows; each check with a planted violation.

**Fix round 1** (review of 2026-12-07). Two label signals that need no second issuer (gics_name, exact_draft_rule) and column
production_gics_path_basis; on company_sector, production_company_path kept only where reproduced or production has no text, the rest
production_company_value_not_reproduced with cause_detail. Moves, all on company_sector (text and text GICS fields unchanged):
not_yet_explained BCRED 8 -> 0, Apollo 18 -> 0, HPS 90 -> 55, Blue Owl 1 -> 1 (175 -> 114 over all fields); production_label_path
BCRED 8,565 -> 8,584, Apollo 4,868 -> 4,894, HPS 1,631 -> 1,689; company_cache_other BCRED 33 -> 22, Apollo 13 -> 5, HPS 1,686 -> 1,663
(rows now under a label signal, which comes first); production_company_path Blue Owl 42 -> 10, HPS 1,406 -> 0;
production_company_value_not_reproduced Blue Owl 0 -> 32, HPS 0 -> 1,406. No not_yet_explained count rose.

What this cannot show: correctness. Agreement with production is consistency: production's industry came from the same printed headings,
and where a draft rule was copied from production's label cache, agreement on sector is by construction (counted above apart from the
rows whose draft production's label path does not reach). production_gics_path is inferred from a pattern in production's rows, not
reproduced: the label cache is not read, the alias table is Python code, and the carry-back cannot be told from the company path. A cause
names what differs and where, not which side is right.

## 16. I8 marts

Task I8 (2026-12-07). Measured on `target/warehouse.duckdb` after the full build `logs/slice_i_I8_build.log` (`PASS=2101 WARN=147
ERROR=0 TOTAL=2248`; the 147 warnings are the same tests as on the I7 build, none from this task). Queries `scripts/text/q_i8_*.sql`.

controller ruling 2026-12-07: the fact's rows are production's; warehouse industry columns are joined on with the prefix wh_; fund-period shares are computed on the warehouse's row coverage basis

**fact_observation.** Its rows stay production's (`stg_holdings`; `fact_observation_matches_staging` unchanged). New columns, joined on
accession and context id to the warehouse's published position after corrections: `wh_position_matched`, `wh_industry_text`,
`wh_industry_filled`, `wh_industry_fill_source`, `wh_industry_grade`, `wh_industry_checked_by` (from `int_industry_corrected`, fill source
and route from `int_industry_read`), `wh_text_gics_sector`, `_industry_group`, `_sub_industry`, `_status`, `_draft_source`
(`int_industry_gics`), `wh_company_gics_sector`, `_industry_group`, `_sub_industry`, `_status`, `_source` (`int_industry_company_gics`).
Production's own `industry_as_filed`, `gics_sector_as_read`, `gics_sub_industry_as_read` sit beside them, unchanged. Test
`fact_observation_wh_join_one_match`: the row count equals `stg_holdings`, no key matches two warehouse rows in any of the four models,
`wh_position_matched` is true exactly where the key exists.

**Warehouse positions with no production row** (`q_i8_1`, all quarters; absolute fair value of each side's own reading, USD million):

| Fund | Warehouse positions | Matched to a production row | No production row | Warehouse abs FV | of which no production row | Production published rows | Production abs FV | Production rows with no warehouse position |
|---|---|---|---|---|---|---|---|---|
| Ares | 21,201 | 19,777 | 1,424 | 432,556.1 | 29,333.8 | 19,779 | 403,343.5 | 2 (121.2) |
| BCRED | 15,530 | 15,499 | 31 | 994,081.4 | 3,781.1 | 15,499 | 990,300.3 | 0 |
| Blue Owl | 10,527 | 9,719 | 808 | 385,870.6 | 35,147.2 | 9,719 | 350,723.5 | 0 |
| Apollo | 8,084 | 7,298 | 786 | 232,373.1 | 26,105.7 | 7,298 | 206,267.4 | 0 |
| HPS | 8,442 | 8,442 | 0 | 218,721.9 | 0 | 8,442 | 218,721.9 | 0 |

The fact cannot show these warehouse positions: they have no production row, so they are not in `fact_observation`. Most are the
2026-09-30 quarter of Ares (1,422), Blue Owl (807) and Apollo (786), which production has not built (`q_i8_4`).

**fact_fund_period.** Eight shares from `int_industry_fund_period_share` (one row per fund and date of `int_row_coverage`), on the basis
of the coverage shares: absolute fair value of the published positions after corrections, with cash rows; a position with no counted
value counts nowhere; null when the denominator is 0. `industry_share_printed` (industry_text after corrections), `_filled`, `_checked`
(grade checked), `_checked_label`, `_checked_member_string`, `_checked_member_rule` (by the route of the deciding block; the three sum to
`_checked`), `_text_sector`, `_company_sector`. Each industry input is reduced to one row per position before it is counted.

Latest date in the mart with shares, per fund (`q_i8_2`, pct of published absolute fair value):

| Fund | Date | Printed | Filled | Checked | by label | by member_string | by member_rule | Text sector | Company sector | In a tied block |
|---|---|---|---|---|---|---|---|---|---|---|
| Ares | 2026-06-30 | 99.75 | 100.00 | 99.51 | 0.00 | 89.65 | 9.86 | 89.61 | 18.78 | 100.00 |
| BCRED | 2026-06-30 | 97.84 | 97.84 | 95.39 | 0.00 | 92.37 | 3.02 | 96.38 | 81.98 | 100.00 |
| Blue Owl | 2026-06-30 | 98.95 | 99.01 | 98.95 | 0.00 | 91.15 | 7.79 | 97.76 | 92.55 | 100.00 |
| Apollo | 2026-06-30 | 98.42 | 98.42 | 96.43 | 96.43 | 0.00 | 0.00 | 97.13 | 41.43 | 98.42 |
| HPS | 2026-06-30 | 97.95 | 97.95 | 97.95 | 97.95 | 0.00 | 0.00 | 97.23 | 53.28 | 100.00 |

All dates pooled (`q_i8_3`, pooled numerator over pooled denominator, from the model; it includes the 2026-09-30 dates outside the mart):

| Fund | Dates | Printed | Filled | Checked | by label | by member_string | by member_rule | Text sector | Company sector |
|---|---|---|---|---|---|---|---|---|---|
| Ares | 17 | 99.98 | 100.00 | 99.38 | 0.00 | 83.49 | 15.89 | 89.63 | 19.36 |
| BCRED | 16 | 96.41 | 96.48 | 90.03 | 0.00 | 86.45 | 3.58 | 95.53 | 83.39 |
| Blue Owl | 15 | 98.82 | 98.85 | 98.76 | 0.00 | 90.95 | 7.81 | 97.16 | 87.75 |
| Apollo | 15 | 98.27 | 98.27 | 59.39 | 59.39 | 0.00 | 0.00 | 96.75 | 49.82 |
| HPS | 14 | 98.08 | 98.08 | 98.00 | 22.07 | 31.33 | 44.60 | 88.31 | 58.71 |

Correction, 2026-12-08: the two tables above use the route order before the whole-branch review (label first), and the sentence
written here then, that Apollo's and HPS's latest checked shares rest on the label route alone, was wrong: most of those blocks'
tagged members also name the industry by string. The route order was changed on 2026-12-08 (`member_string`, then label, then
member_rule; section 10, correction); the grade did not change and the checked shares are unchanged; the share checked by an
independent name test rose for the funds whose blocks carry both a label and a naming member. Re-measured
(`q_fin_5_shares_by_route.sql`, build `logs/slice_i_final_fix_build.log`; pct of published absolute fair value):

| Fund | Latest date | Checked | by member_string | by label | by member_rule | Pooled: checked | by member_string | by label | by member_rule |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 2026-06-30 | 99.51 | 89.65 | 0.00 | 9.86 | 99.38 | 83.49 | 0.00 | 15.89 |
| BCRED | 2026-06-30 | 95.39 | 92.37 | 0.00 | 3.02 | 90.03 | 86.45 | 0.00 | 3.58 |
| Blue Owl | 2026-06-30 | 98.95 | 91.15 | 0.00 | 7.79 | 98.76 | 90.95 | 0.00 | 7.81 |
| Apollo | 2026-06-30 | 96.43 | 96.43 (was 0.00) | 0.00 (was 96.43) | 0.00 | 59.39 | 59.38 (was 0.00) | 0.00 (was 59.39) | 0.00 |
| HPS | 2026-06-30 | 97.95 | 91.56 (was 0.00) | 6.39 (was 97.95) | 0.00 | 98.00 | 51.97 (was 31.33) | 1.43 (was 22.07) | 44.60 |

Apollo's pooled label share is above zero (one position) but rounds to 0.00. The member_string share is a string test between the
member and the heading, two things the same filer wrote; a filer who mislabels both the same way passes. Section 13 gives why
company lookups miss (the cache's keys against the warehouse's issuer).

**Limit of the wh_ join** (final fix wave, 2026-12-08, `q_fin_3_fact_bridge_unmatched.sql`): `fact_observation` joins the `wh_*`
columns on production's own context id (`src_context_id`). `cmp_row_set` (and through it `cmp_industry`) bridges an adopted
rate-only pair from production's giver context id to the warehouse's taker. The fact does not: it may not read a `cmp_` model, and
no non-`cmp_` model carries that bridge (`int_rate_adjacent` holds the pairs but not the production-side condition, which lives in
`cmp_row_set`). So 2 production rows show `wh_position_matched` false although the warehouse holds the position at the taker: Ares
2025-03-31 c-1727 (warehouse c-1728) and 2025-06-30 c-1775 (warehouse c-1776). `cmp_industry` compares them. The limit is stated in
`_marts.yml` (`wh_position_matched`).

**Fund-dates outside the mart** (`q_i8_4`): 2026-09-30 of Ares (1,422 positions, 29,212.6), Blue Owl (807, 35,147.2) and Apollo (786,
26,105.7) have shares in the model and no row in `fact_fund_period`, whose grain is production's positions and the filed financials
(`fact_fund_period_grain_unchanged`). The first build of this task failed on them (`fact_fund_period_industry_shares_reconcile`, 3 rows);
they are now listed by `baseline_fact_fund_period_industry_shares_outside` (warn), under the existing ceiling
`fact_fund_period_blocks_outside_max` (same cause and fund-dates as the blocks; value unchanged). Since task I9 the test has its own
var, `fact_fund_period_industry_shares_outside_max`, with the same values.

**Tests.** `int_industry_fund_period_share_reconciles` (error, runs in CI too): the fund-dates and every denominator equal
`int_row_coverage`'s, every share equals a row-by-row recount, the three route shares sum to the checked share: 0 rows.
`fact_fund_period_industry_shares_reconcile` (error): on every mart row the shares equal the model's, and the checked share is not above
`coverage_share_in_tied_block`: 0 rows. Unit test `int_industry_fund_period_share_cases`: a zero denominator (all shares null), a null
fair value (counted nowhere), a negative value (counted as absolute), a position with two readings (counted once), a stray route on an
untested row and an industry row with no published position (false positives). `ci_fixture_expected_industry_shares` states the
fixture's three funds.

What the shares cannot show: a share of fair value checked is a share whose rows tie to the filer's industry subtotal; it is not a share
whose industry is right. Only the member_string share tests the block's name independently of the heading read; label and member_rule
agree with the heading by construction. A filled share counts industries copied from another filing of the same issuer. Text sector
shares count unreviewed draft mappings; company sector shares count production's labels. The fact's wh_ columns show only positions
production also holds.

## 17. Summary and limits

Task I9 (2026-12-07). Re-measured on `target/warehouse.duckdb` after the full build of task I9 (`logs/slice_i_I9_build.log`; line in
`docs/HANDOFF.md`, section "State after text slice I"). Published positions after corrections, all quarters. Queries
`scripts/text/q_i9_1_summary.sql` (positions) and `q_i9_2_cmp_summary.sql` (comparison). Every number equals the last figure in the
task reports (I2 fix round, I3, I5, I5b, I7 fix round); none differed.

| Fund | Published | Printed industry | Filled | Empty | Checked | by label | by member_rule | by member_string (independent) | Text sector | Company sector |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,201 | 21,191 | 21,201 | 0 | 21,022 | 0 | 3,222 | 17,800 | 18,663 | 3,974 |
| BCRED | 15,530 | 15,336 | 15,459 | 71 | 13,516 | 0 | 753 | 12,763 | 15,215 | 9,864 |
| Blue Owl | 10,527 | 8,229 | 10,479 | 48 | 8,223 | 0 | 749 | 7,474 | 10,311 | 8,354 |
| Apollo | 8,084 | 8,064 | 8,064 | 20 | 4,357 | 4,357 | 0 | 0 | 7,884 | 3,388 |
| HPS | 8,442 | 8,161 | 8,161 | 281 | 8,158 | 1,566 | 3,802 | 2,790 | 7,101 | 4,195 |

- Printed: the heading at the fund's industry level, through its rule. Filled: printed, or the same issuer's printed industry in the
  same filing (Blue Owl 2,237) or the nearest other filing (Ares 10, BCRED 123, Blue Owl 13); no fill from production (owner,
  2026-12-07). Empty: not-industry sections (cash, joint ventures, structured finance, commitments) and Apollo's 20 cash rows, where no
  issuer step finds an industry.
- Checked: in a tied industry block whose label or member names the same industry. Only `member_string` tests the name independently
  of the heading read (section 10). Correction, 2026-12-08: the by-route columns of the table above use the route order before the
  whole-branch review (label first), and the sentence here then, that Apollo's checked positions all rest on the label route, was
  wrong. The route order was changed on 2026-12-08 (`member_string`, then label, then member_rule); the grade did not change (the
  Checked column stands); the share checked by an independent name test rose for the funds whose blocks carry both a label and a
  naming member. Checked by label / member_rule / member_string now (`q_fin_1_route_by_fund.sql`): Ares 0 / 3,222 / 17,800, BCRED
  0 / 753 / 12,763, Blue Owl 0 / 749 / 7,474 (unchanged), Apollo 1 / 0 / 4,356 (was 4,357 / 0 / 0), HPS 76 / 3,802 / 4,280 (was
  1,566 / 3,802 / 2,790). Five tied blocks have a label and a member naming different things (`label_member_differ`, section 10):
  a question for the owner, not a finding.
- Text sector: an unreviewed draft rule maps the filled text. Company sector: production's company cache by exact issuer key.

Against production (`cmp_industry`, compared positions only; agreement is consistency, not correctness):

| Fund | industry_text compared | agree | sector compared | agree | not_yet_explained (all six fields) |
|---|---:|---:|---:|---:|---:|
| Ares | 19,779 | 19,761 | 19,779 | 17,307 | 0 |
| BCRED | 15,499 | 15,237 | 15,499 | 14,969 | 0 |
| Blue Owl | 9,719 | 7,739 | 9,719 | 8,546 | 1 (company_sector) |
| Apollo | 7,298 | 7,280 | 7,298 | 7,107 | 0 |
| HPS | 8,442 | 8,161 | 8,442 | 6,456 | 113 (sector 29, industry_group 29, company_sector 55) |

No industry_text differs where both sides hold one; every industry_text difference is one-sided (section 15). Sector agreement is
largely by construction: the rules were drafted from production's label cache (section 15, "Agreement and how it was made").

**Tests the slice added** (sweep of task I9; error on any row unless "warn" or a ceiling is named; the column tests in the yml
files, not_null, unique and accepted values on the new models and seeds, are not listed one by one):

| Test | Kind | What it protects |
|---|---|---|
| `industry_heading_rule_overlap`, `industry_member_rule_overlap`, `industry_gics_rule_overlap` | data | Two rules of one fund (and member, or text key) never in force at once |
| `industry_rule_key_matches_printed` | data | Each rule's key is the page key of its printed spelling (all three kinds) |
| `industry_member_rule_redundant` | data | No member rule for a member that already names the heading by string |
| `industry_member_rule_dead`, `industry_heading_not_industry_dead` | data | No member rule whose (member, industry) pair is never seen in its dates; no not-industry entry that matches no heading |
| `industry_text_macro_cases` | data | The cleaning and key macros, with false positives ("(Passenger Airlines)", "(REITs)", a leading "Continued") |
| `industry_heading_unmatched_fund_ceiling` | ceiling | Every published position matches exactly one `industry_heading` rule (0) |
| `int_industry_heading_match_one_row`, `int_industry_read_one_row`, `int_industry_gics_one_row`, `int_industry_corrected_one_row`, `int_industry_freshness_one_row` | data | One row per position (or per listed item) |
| `int_industry_read_text_from_page` | data | `industry_text` comes only from the page, rule and label models, never production (condition of the naming ruling) |
| `industry_text_missing_fund_ceiling`, `industry_filled_missing_fund_ceiling` | ceiling | Positions with no printed or no filled industry do not rise |
| `int_industry_held_finding_complete`, `int_industry_finding_ids_stable` | data | Every held row has a finding; finding ids are a function of fund, constraint and rule keys |
| `industry_freshness_moved_fund_ceiling` | ceiling, warn | issuer_moved rows per fund (a listing, so a warning, as `int_text_class_freshness`'s) |
| `industry_gics_unmapped_fund_ceiling` | ceiling | Positions with a filled industry and no GICS rule do not rise |
| `industry_gics_rule_names_valid`, `gics_hierarchy_one_parent` | data | GICS names exist in the seed and sit under each other; the seed has one parent per child |
| `company_gics_no_cache_entry_fund_ceiling` | ceiling | Positions whose issuer key the company cache does not hold do not rise |
| `company_name_key_cases` | data | The SQL copy of production's company-name normaliser, with false positives (runs in CI) |
| `int_correction_industry_not_deferred`, `int_industry_corrected_equals_read` | data | No industry correction stays deferred; none changes an industry (owner answer 5) |
| `baseline_int_correction_industry_outcomes` | ceiling, warn | Correction outcomes per store and fund (warns at its ceiling like the other correction counts) |
| `cmp_industry_key_and_cause`, `baseline_cmp_industry_above`, `baseline_cmp_industry_moved` (generic) | data; ceiling; warn | One row per position and field, one cause per difference; cause counts do not rise (error) or move (warn) |
| `int_industry_fund_period_share_reconciles`, `fact_fund_period_industry_shares_reconcile` | data | Shares recount to `int_row_coverage`; the mart carries the model's shares; checked share not above the tied-block share; (I9) coverage and printed shares present together |
| `fact_observation_wh_join_one_match` | data | The `wh_*` join keeps production's row count and matches at most one warehouse row |
| `baseline_fact_fund_period_industry_shares_outside` | ceiling, warn | Fund-dates with shares outside the mart's grain (a property of the grain, the same dates as the blocks test; own var since I9) |
| `ci_fixture_expected_company_gics`, `ci_fixture_expected_industry_shares`, `ci_fixture_expected_industry` (I9) | CI fixture | The fixture's company statuses, shares, and the six industry cases of the plan |
| `int_industry_heading_match_cases`, `int_industry_read_cases`, `int_industry_corrected_page_cases`, `int_industry_block_cases`, `int_industry_read_grade_cases`, `int_industry_held_block_cases`, `int_industry_finding_cases`, `int_industry_freshness_cases`, `int_industry_gics_cases`, `int_industry_company_gics_cases`, `int_industry_gics_differ_cases`, `int_correction_industry_decisions`, `int_industry_corrected_cases`, `int_industry_fund_period_share_cases`, `cmp_industry_causes` | unit (15) | The rules of each model on hand-made rows, each with false-positive cases |
| `pytests/test_industry_rules.py` (12), `test_industry_gics.py` (16), `test_cmp_industry.py` (6); 6 added to `test_text_models_no_production.py` | pytest | Loader shapes and refusals, generator `--check`, rule file against wrappers, the drafting gate, no text model reading production or the company models, no write path, cmp ceilings complete |

Severity: the four warn tests are counts or listings whose siblings also warn (`industry_freshness_moved`, the correction outcome
count, `baseline_cmp_industry_moved`) or a property of the mart's grain (shares outside); each file says why. Every other test of
the slice is an error.

**Ceilings against the final build** (`scripts/text/q_i9_3_ceilings.sql`; an error-above test does not fail when a count falls, so
each was compared by eye). Every var the slice added or moved equals its measured count; none drifted:
`industry_heading_unmatched_max` 0 everywhere; `industry_text_missing_max` 10, 194, 2,298, 20, 281 (Ares, BCRED, Blue Owl, Apollo,
HPS); `industry_filled_missing_max` 0, 71, 48, 20, 281; `industry_gics_unmapped_max` 2,538, 244, 168, 180, 1,060;
`company_gics_no_cache_entry_max` 14,193, 932, 660, 1,873, 1,392; `industry_freshness_moved_max` 21, 48, 15, 127, 289;
`industry_correction_outcome_max` Apollo reproduced 101, HPS held 227 (and `correction_outcome_max` `no_op|held_for_owner` 227);
`fact_fund_period_industry_shares_outside_max` Ares, Blue Owl, Apollo 1 each; `block_no_membership_max` HPS 11 and
`block_layout_findings_max` HPS 1 (the other funds unchanged by the slice); `cmp_industry_max` by `baseline_cmp_industry_moved`,
which warns on any change and did not warn. Each var's comment is dated and says why.

**Limits, stated once.**
- A checked industry is not a correct industry. A tie shows that the rows under a heading add up to the filer's own subtotal; the
  name test on the label and member_rule routes agrees with the heading by construction. Offsetting errors inside a block, a member
  worth 0, and a heading misnamed the same way as its member all pass.
- The heading level, the not-industry lists and the member synonyms are judgements from query output. The vehicle texts are kept as
  industries, and HPS "Structured Finance" is read as a section, both pending the owner (sheets I1, I3).
- Every GICS rule is a draft copied from production's label cache (58 rules, 17,062 positions on a case-folded match; 3,772 positions
  on a case-folded llm or fuzzy row). No row is accepted by the owner. The repository's GICS list is older than current GICS.
- The company sector is production's label, by an exact key; it misses companies the cache holds under another spelling (class 4 of
  section 13, 15,076 positions) and inherits production's classifier, which is an LLM or a search for most rows.
- A filled industry assumes one industry per company across its positions and filings; it is not tested.
- `cmp_industry`'s production path is inferred from a pattern, not reproduced.
- The CI fixture shows the rules run as stated on invented rows; it says nothing about the five funds' data.
- No page was read by a person.

**Final fix wave (2026-12-08, after the whole-branch review).** Build `logs/slice_i_final_fix_build.log`: `Done. PASS=2103 WARN=147
ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=2250` (the same counts as the I9 build); `warehouse/pytests` 682 passed (I9: 677).
- Route order: the route order was changed on 2026-12-08: `member_string`, then label, then member_rule (section 10, correction;
  section 16 for the shares). The grade did not change; the share checked by an independent name test rose for the funds whose
  blocks carry both a label and a naming member (Apollo, HPS). New column `int_industry_block.label_member_differ`: 5 blocks, listed
  for the owner.
- Structural guard on the printed-industry path (pytest `test_text_models_no_production.py`, 5 tests): the ten models
  `int_industry_read_ungraded`, `_read`, `_block`, `_gics`, `_gics_rule`, `_freshness`, `_heading_match`, `_corrected_page`, `_held`,
  `_finding` reach `stg_holdings` only through `int_row_corrected` (population), `int_field_corrected` (corrected fair values the
  block tie sums) and `int_name_corrected` (corrected issuer names), and have no `cmp_` model, `stg_company_gics`,
  `int_industry_company_gics` or `int_industry_gics_differ` above them; no held, finding or ledger model reads the company path. Each
  check is shown to bite on a planted toy graph through the same helper. An industry correction cannot change the fill's issuer key:
  `int_correction_industry` reads the printed read macro only, and `int_name_corrected` takes only step 'text' outcomes.
- `wh_position_matched` limit: 2 rows (section 16).
- HPS layout rule note reworded to what was tested; its rule id changed from `6d79d4238aa03c81` to `ac09cdbb818233e0`
  (`q_fin_4_hps_layout_rule_id.sql`). Nothing pins the old id: no test, ledger file or document under the worktree names it, and
  block finding ids do not use rule ids.
- Owner sheet `docs/i5_industry_gics.csv`: tag `text_is_a_gics_name_unmapped` on 10 unmapped texts whose key equals a GICS name in
  the seed (Ares 3 texts, 953 positions; BCRED 2, 199; Apollo 2, 144; HPS 3, 97). "Paper & Forest Products" (BCRED 37, Apollo 22) is
  not in the seed and is not tagged. No mapping rule was added. Regenerating the sheet also changed the `rule_ids` column on 278
  rows: the committed sheet (task I5b) carried rule ids that differ from the ones the current build loads; no rule, wrapper or loader
  file changed since that commit, so the sheet's ids were stale from then. Cause (found by the re-review of this fix wave, 2026-12-08): the rule id hashes every rule column, the evidence text included; task I5b changed that evidence text and regenerated the wrappers, but its sheet was exported from a database loaded before the new wrappers. Nothing reads the sheet's ids. Also noted by that re-review: the tag's key drops the letters "and", so HPS "Construction and Materials" (an ICB name) matches GICS "Construction Materials", which is narrower; the tag overstates that one row.
