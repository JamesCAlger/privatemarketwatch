# Baseline: inputs for text slice L, the label (2026-11-26)

Branch `warehouse-text-spec`. Measurement only: no model, seed, wrapper or production file changed. Queries:
`warehouse/scripts/text/q_l0_*.sql` (the long ones are assembled from `q_l0_page_split_base.sql` and the
`q_l0_*.sql.txt` parts named in their headers). Database: `warehouse/target/warehouse.duckdb` of the last slice R build.

**Agreement is not correctness.** Label and page are typed by the same filer; where they agree both can be wrong.
Agreement with production says nothing more. **No page was read by a person**: "the page" below means the printed
rows and cells of the filed layer (`int_page_*`), matched by code.

## Headline

1. **The page prints the issuer in its own cell for all five funds, and the instrument in its own column for three.**
   The filed label is, almost everywhere, the printed cells run together.

   | Fund | Issuer printed | Instrument printed | Label = printed parts in order |
   |---|---|---|---:|
   | Ares | Column "Company", once per issuer; later rows of the same issuer leave it empty (carried) | Column "Investment", every row | 97.4% |
   | BCRED | Column "Investments", every row | Not a cell. Section heading ("First Lien Debt ..."); "Issuer - Class A Units" in the issuer cell on 1,823 positions | 99.4% |
   | Blue Owl | Column "Company", every row | Column "Investment", every row | 97.3% |
   | Apollo | Industry = heading level 1; brand = heading level 0; company = column "Industry/Company", once per company (carried) | Column "Investment Type", every row | 93.0% |
   | HPS | Column "Company", every row | Not a cell. Section heading; "Issuer - Preferred Shares" in the issuer cell on 307 positions | 99.7% |

2. Where label and page differ on the issuer (646 positions), production's corrections side with the page: 494 of
   the 513 corrected positions production holds agree with the page. The relabels (202, Blue Owl): the corrected
   label starts with the printed issuer on 199; the filed label on 1.
3. Apollo's hard part (industry, brand and issuer run together in the label) is printed apart on the page: the label
   head equals heading 1 + heading 0 (+ company cell) on 7,418 of 8,034 positions.
4. The existing wrapper patterns, applied as production applies them, agree with the page on 93.6% (Apollo) to 99.7%
   (HPS). Production's final values agree on 97.7% to 99.8% of its rows. The gap is corrections and relabels.
5. No tagged field names the issuer or the instrument. The only tagged axis on any published position is the
   identifier axis (plus 10 Apollo cash rows). The checks for a split are the page and the debt fields (principal,
   rate, spread; maturity for Apollo only).

## 1. The label as filed

Where: `int_context_feature.identifier_label` (the typed member of `us-gaap:InvestmentIdentifierAxis` or
`us-gaap-supplement:InvestmentIdentifierAxis`). Positions here = published positions of `int_page_position` (all
placed in one printed row). This includes quarters production does not hold (2026-06-30, 2026-09-30 for some funds),
so counts exceed the 60,737 "both" rows of `text_fields.md`.

| Fund | Quarters | Positions | Distinct labels | Labels per position in a quarter | No label |
|---|---|---:|---:|---|---:|
| Ares | 2022-09-30 to 2026-09-30 (17) | 21,191 | 5,412 | 1.00 | 0 |
| BCRED | 2022-09-30 to 2026-06-30 (16) | 15,531 | 4,382 | about 1.00 | 0 |
| Blue Owl | 2023-03-31 to 2026-09-30 (15) | 10,527 | 3,193 | 1.00 | 0 |
| Apollo | 2023-03-31 to 2026-09-30 (15) | 8,034 | 4,545 | 1.00 | 10 (cash) |
| HPS | 2023-03-31 to 2026-06-30 (14) | 8,442 | 2,248 | about 1.00 | 0 |

Totals: `q_l0_label_totals.sql`. Within a quarter a label names one
position (labels = positions per quarter, `q_l0_label_by_quarter.sql`).

Formats (`q_l0_label_formats.sql`, `q_l0_label_by_quarter.sql`; "aff" = trailing pipe segment naming an
affiliation, "num" = trailing 1-2 digit row number):

| Fund | Format | From | To | Positions | Example |
|---|---|---|---|---:|---|
| Ares | `Issuer, Instrument [n]` | 2022-09-30 | 2026-03-31 | 18,326 | `Taymax Group, L.P., ... and TCP Fit Parent, L.P., First lien senior secured loan 2` |
| Ares | `Issuer \| Instrument [n]` | 2026-06-30 (1 label 2026-03-31) | 2026-09-30 | 2,726 | `Vista Higher Learning, LLC \| First lien senior secured loan 3` |
| Ares | `... \| Affiliated Issuer` added | 2026-09-30 | | 91 | `ADG, LLC, ... \| Common stock \| Affiliated Issuer` |
| BCRED | `Issuer [n]`, or `Issuer - Instrument` | 2022-09-30 | 2025-09-30 | 11,725 | `JSS Holdings, Inc. 1`; `Jayhawk Holdings, LP - A-2 Common Units` |
| BCRED | same `\| Non-Affiliated Issuer` | 2025-12-31 | 2026-06-30 | 3,793 | `CFS Brands, LLC 2 \| Non-Affiliated Issuer` |
| Blue Owl | `Issuer, Instrument [n]` | 2023-03-31 | 2025-09-30 | 7,136 | `AlphaSense, Inc., First lien senior secured delayed draw term loan 1` |
| Blue Owl | `Issuer \| Instrument [n] [\| affiliation]` | 2025-12-31 | 2026-09-30 | 3,376 | `Acrisure, LLC \| First lien senior secured loan \| Non-Affiliated Issuer` |
| Apollo | `Industry Brand Company Investment Type Instrument Interest Rate ... Maturity Date ...` | 2023-03-31 | 2026-09-30 | 7,737 | `Software Avetta Artifact Bidco, Inc. Investment Type First Lien Secured Debt - Delayed Draw Interest ...` |
| Apollo | same without the marker "Investment Type" | 2023-03-31 | 2026-09-30 | 287 | `Insurance Galway Galway Borrower LLC First Lien Secured Debt - Term Loan Interest Rate S+450, ...` |
| HPS | `Issuer [n]`, or `Issuer - Instrument` | 2023-03-31 | 2025-09-30 | 6,013 | `Cobham Holdings Inc. 2`; `CG Parent Intermediate Holdings, Inc. - Preferred Shares` |
| HPS | same `\| Non-Affiliated Issuer` | 2025-12-31 | 2026-06-30 | 2,429 | `IXM Holdings, Inc. 1 \| Non-Affiliated Issuer` |

Format changes, dated: Ares comma to pipe at 2026-06-30 and an affiliation segment at 2026-09-30; BCRED and HPS add
the affiliation segment at 2025-12-31; Blue Owl comma to pipe at 2025-12-31, and its affiliation segment spreads
from 540 of 882 positions (2025-12-31) to all (2026-06-30) and changes wording ("Non-controlled/non-affiliated",
2026-06-30). Apollo: no format change, but " - " inside the instrument ("First Lien Secured Debt - Term Loan") grows
from 39 of 191 positions (2023-03-31) to 780 of 786 (2026-09-30), a step at 2024-06-30 (84 to 329). Apollo labels
carry rate and maturity text on 96 to 99% of positions.

## 2. The printed page as an independent source (the owner's question)

Method (`q_l0_page_split_base.sql`): for each published position, its printed row (`int_page_position`). Issuer
column = the schedule table's first column (`int_page_column.column_index` 0). Instrument column = the first later
column whose header starts with "investment" or "commitment type". Cell text from `int_page_cell_column`, footnote
cells dropped, bracketed digit marks removed. Where the issuer cell is empty, the nearest row above in the same
schedule (`int_page_schedule`) with an issuer cell is taken ("carried"); it is marked by whether that row carries
facts (a position row) or not (a heading). Headings from `int_position_heading` (levels 0 to 3).

Column headers of the schedule tables (`q_l0_page_headers.sql`):

| Fund | First columns |
|---|---|
| Ares | Company / Business Description / Investment (all 17 filings) |
| BCRED | Investments / Footnotes / Reference Rate and Spread (2023-03-31 on); Investments / Reference Rate and Spread (2022) |
| Blue Owl | Company / Investment / Interest; unfunded table (2024-12-31 on): Portfolio Company / Commitment Type |
| Apollo | Industry/Company / Investment Type / Interest Rate |
| HPS | Company / Reference Rate and Spread / Interest Rate |

### 2a. Shares per fund (all quarters; per quarter in `q_l0_page_split_summary.sql`, stable across quarters)

| Fund | Positions | (a) Issuer cell on own row | (a) carried from a position row above | (a) carried from a heading | (b) Instrument in own cell | (c) Issuer and instrument in one cell | Instrument only as a heading above |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,191 | 8,725 (41%) | 12,463 (59%) | 2 | 21,182 (99.96%) | 0 | 0 |
| BCRED | 15,531 | 15,531 (100%) | 0 | 0 | 0 | 1,823 (12%) | 15,527 |
| Blue Owl | 10,527 | 10,527 (100%) | 0 | 0 | 10,527 (100%) | 0 | 0 |
| Apollo | 8,034 | 4,705 (59%) | 3,327 (41%) | 2 | 8,014 (99.8%) | 0 | 0 |
| HPS | 8,442 | 8,442 (100%) | 0 | 0 | 0 | 307 (4%) | 8,433 |

"(c)" counts an issuer cell holding " - " followed by an instrument word ("Azalea Parent Corp - Series A-1 Preferred
Shares"); approximate. The issuer is never a heading row with instruments beneath, except Apollo, whose brand is a
heading (level 0) and whose legal name is a cell; and the 4 positions carried from a heading row.

Answer per fund:

- **Ares: separate.** Issuer and instrument in separate columns; the issuer cell is printed once and carried down.
- **BCRED: one cell.** The issuer is its own cell; the instrument is not printed beside it. Where the label has an
  instrument (" - " forms) the cell holds both. The instrument's kind is a section heading.
- **Blue Owl: separate**, both on every row.
- **Apollo: separate, in four places**: industry heading, brand heading, company cell (carried), instrument column.
- **HPS: one cell**, as BCRED.

### 2b. Is the label the printed cells run together? (`q_l0_page_label_relation.sql`, compared as letters and digits)

| Fund | Relation | Positions |
|---|---|---:|
| Ares | label = issuer cell + instrument cell | 20,635 |
| Ares | label holds the issuer, then other text (counts like "up to 2,350,636 shares" that the page cell lacks) | 324 |
| Ares | issuer cell not inside the label | 209 |
| BCRED | label = issuer cell (cell holds the " - instrument" where there is one) | 15,438 (incl. 99 "Name, Inc.1" with no space before the row number) |
| BCRED | issuer cell not inside the label | 93 |
| Blue Owl | label = issuer cell + instrument cell | 10,246 |
| Blue Owl | issuer cell not inside the label | 220 |
| Blue Owl | label has no instrument; page prints one | 47 |
| Apollo | label = heading 1 + heading 0 + company cell + "Investment Type" + instrument cell + rate text | 7,101 |
| Apollo | same, variants (no marker; brand omitted when it equals the company) | 371 |
| Apollo | label head differs from the headings, or extra text ("(fka ...)", a second name) | 450 |
| Apollo | issuer cell not inside the label | 102 |
| HPS | label = issuer cell | 8,420 |
| HPS | issuer cell not inside the label | 22 |

Order is always outer to inner: industry, brand, company, instrument, then (Apollo) rate and maturity text.
Separators are not printed; they are the filer's.

Five examples per fund (`q_l0_page_examples.sql`; label / issuer cell / instrument cell / headings):

| Fund | Label | Issuer cell | Instrument cell | Headings |
|---|---|---|---|---|
| Ares | CHG PPC Parent LLC & PPC CHG Blocker LLC, Second lien senior secured loan | CHG PPC Parent LLC & PPC CHG Blocker LLC | Second lien senior secured loan | Food & Beverage |
| Ares | Centric Brands LLC and Centric Brands GP LLC, First lien senior secured loan | (carried) Centric Brands LLC and Centric Brands GP LLC | First lien senior secured loan | Consumer Durables and Apparel |
| Ares | eResearch Technology, Inc. and Astorg VII Co-Invest ERT, Limited partnership interest | (carried) same issuer | Limited partnership interest | Software and Services |
| Ares | Rawlings Sporting Goods Company, Inc. and SEP Diamond Fund, L.P., First lien senior secured revolving loan | same issuer | First lien senior secured revolving loan | Consumer Durables and Apparel |
| Ares | Nordic Ferry Infrastructure AS, Senior subordinated loan 2 | (carried) Nordic Ferry Infrastructure AS | Senior subordinated loan | Transportation |
| BCRED | Octagon Investment Partners 41, Ltd. | same | | Structured Finance Obligations / Second Lien Debt (continued) |
| BCRED | Kaseya, Inc. | same | | Software (continued) / First Lien Debt (continued) |
| BCRED | Cornerstone Building Brands, Inc. 2 | Cornerstone Building Brands, Inc. | | Building Products / First Lien Debt - non-controlled... |
| BCRED | Gannett Fleming Inc | same | | Construction & Engineering / First Lien Debt - non-controlled... |
| BCRED | Magneto Components BuyCo, LLC | same | | Aerospace & Defense / First Lien Debt - non-controlled... |
| Blue Owl | Hercules Borrower, LLC (dba The Vincit Group), First lien senior secured loan 1 | Hercules Borrower, LLC (dba The Vincit Group) | First lien senior secured loan | Business services / Debt Investments |
| Blue Owl | Lignetics Investment Corp., First lien senior secured revolving loan | Lignetics Investment Corp. | First lien senior secured revolving loan | Consumer products / Debt Investments |
| Blue Owl | BCPE Osprey Buyer, Inc. (dba PartsSource), First lien senior secured delayed draw term loan 1 | BCPE Osprey Buyer, Inc. (dba PartsSource) | First lien senior secured delayed draw term loan | Healthcare technology / Debt Investments |
| Blue Owl | PPV Intermediate Holdings, LLC, First lien senior secured revolving loan | PPV Intermediate Holdings, LLC | First lien senior secured revolving loan | (unfunded table) |
| Blue Owl | Lightbeam Bidco, Inc. (dba Lazer Spot) \| First lien senior secured loan \| Non-Affiliated Issuer | Lightbeam Bidco, Inc. (dba Lazer Spot) | First lien senior secured loan | Transportation / Debt Investments |
| Apollo | Health Care Providers & Services CoreTrust Coretrust Purchasing Group LLC Investment Type First ... | (carried) Coretrust Purchasing Group LLC | First Lien Secured Debt - Revolver | 0: CoreTrust; 1: Health Care Providers & Services |
| Apollo | Diversified Consumer Services SERVPRO One Silver Serve, LLC Investment Type - First Lien ... | (carried) One Silver Serve, LLC | First Lien Secured Debt - Delayed Draw | 0: SERVPRO; 1: Diversified Consumer Services |
| Apollo | Health Care Providers & Services Omega Healthcare OMH-Healthedge Holdings, Inc. Investment Type ... | (carried) OMH-Healthedge Holdings, Inc. | First Lien Secured Debt - Revolver | 0: Omega Healthcare |
| Apollo | Financial Services Wealth Enhancement Group Wealth Enhancement Group, LLC Investment Type First ... | Wealth Enhancement Group, LLC | First Lien Secured Debt - Delayed Draw | 0: Wealth Enhancement Group |
| Apollo | Personal Care Products Advantice Health Jazz AH Holdco, LLC Investment Type First Lien Secured ... | (carried) Jazz AH Holdco, LLC | First Lien Secured Debt - Revolver | 0: Advantice Health |
| HPS | PTSH Intermediate Holdings, LLC 2 | PTSH Intermediate Holdings, LLC | | Health Care Providers / First Lien Debt |
| HPS | LHS Borrower, LLC | same | | Household Goods and Home Construction / First Lien Debt |
| HPS | International Entertainment Investments Ltd 1 | International Entertainment Investments Ltd | | Media / First Lien Debt |
| HPS | Tricentis Operations Holdings Inc 2 | Tricentis Operations Holdings Inc | | Software and Computer Services / First Lien Debt |
| HPS | Spark Bidco Ltd 1 \| Non-Affiliated Issuer | Spark Bidco Ltd | | Software / First Lien Debt |

Where the issuer cell is not inside the label (examples): BCRED label "Reverb Buyer, Inc.", page "Radnet, Inc.";
Blue Owl 2026-03-31 label "DCCM, LLC", page "dentalcorp Health Services Ltd. (fka ...)" (a relabelled context);
Ares label "Cradle Lux Bidco S.A.R.L.", page "Cradle Lux Bidco S.A.R.L. and Hamilton Thorne Inc."; Apollo label
"... Mavis Tire Express Services Corp.", page "Mavis Tire Express Services TopCo, L.P."; HPS label "Aspen Dental
Management Inc.", page "Aspen Dental Management Inc. (ADMI Corp)". Kinds seen: a member reused from another position
(relabels), a stale or shortened name, a renamed company. Which text is the legal name was not checked.

The carry rule: of Ares' 12,463 carried issuers, the label starts with the carried text on 12,312 (98.8%). A carry
that crossed into the wrong issuer would show as a label mismatch; 151 do, not examined one by one.

## 3. The existing wrapper split patterns (`q_l0_wrapper_patterns.sql`, `q_l0_fund_summary.sql`)

None of them is loaded today. `stg_reading_rule` holds no rule with an issuer or instrument target
(`q_l0_reading_rules.sql`); only Ares' `identifier_format` is loaded, as a source rule. The patterns sit in the
wrapper copies' `staging` and `dispatch` keys:

| Fund | Patterns in the wrapper copy |
|---|---|
| Ares | `staging.hierarchy_extract` (issuer and instrument regex, condition regex of instrument words); `dispatch.issuer_name_strip_re` (+ to_instrument); `instrument_description_strip_re` |
| BCRED | none of its own: production's generic parser; `issuer_name_strip_re` (trailing row number, JV labels); `instrument_description_strip_re` |
| Blue Owl | generic parser; `issuer_name_strip_re` (a long instrument-word list after a comma, + to_instrument); 202 `relabelled_contexts` |
| Apollo | `staging.hierarchy_extract` (industry list placeholder, marker or lien phrase); `issuer_name_strip_re` = 733 "brand before legal name" pairs; `industry_from_identifier_re` |
| HPS | generic parser; `issuer_name_strip_re` (trailing row number) |

Applied in SQL from the JSON as production applies them (departures in the query header: DuckDB has no lookaround,
so BCRED's strip, Ares' doubled-instrument strip and Apollo's 733 pairs are re-stated; Apollo's industry constant is
taken from its own `industry_from_identifier_re`; global split, bridges and casing vote not applied). Compared with
the page: issuer = issuer cell and instrument = instrument cell (Apollo: starts with it, since its instrument part
keeps the rate text); for BCRED and HPS, issuer and instrument together = the one cell.

| Fund | Positions | Branch: positions | Two parts | Agrees with page | Unparsed / not agreeing |
|---|---:|---|---:|---:|---:|
| Ares | 21,191 | hierarchy 21,156; generic 35 | 21,178 | 20,601 (97.2%) | 590 |
| BCRED | 15,531 | whole 13,736; dash 1,795 | 1,795 | 15,441 (99.4%) | 90 |
| Blue Owl | 10,527 | whole + strip 7,151; pipe 3,376 | 10,435 | 10,195 (96.8%) | 332 |
| Apollo | 8,034 | hierarchy 8,014; none 20 | 8,014 | 7,518 (93.6%) | 516 |
| HPS | 8,442 | whole 8,093; dash 344; pipe 5 | 344 | 8,415 (99.7%) | 27 |

What the patterns leave (`q_l0_disagree_examples.sql`): the label differs from the page (relabels, stale names: most
of the remainder); a comma inside a count ("up to 7,428,078 Class A units") cut as a separator (Ares); "(fka ...)"
with a comma (Ares, Apollo); an Apollo brand not in the 733 pairs ("SAVATREE CI"); Blue Owl 2026-06-30 labels with
the affiliation in the middle ("Vessco Midco Holdings, LLC | Non-Affiliated Issuer First lien ..."); BCRED and HPS
" - " forms whose cut cannot be checked against one cell. Production's agent grammar files for Apollo (slice A) read
rate text, not names; they are not split patterns.

## 4. The 202 relabel corrections (`q_l0_relabels.sql`)

- Where: Blue Owl wrapper copy `source_encodings.relabelled_contexts`, loaded as `stg_correction` kind `relabel`,
  store `wrapper:relabelled_contexts`, field `identifier`.
- Fund and filing: all Blue Owl, all one filing (0001812554-26-000027, 2026-03-31). All 202 on published positions.
- State: all `deferred` / `field_not_held` in `int_correction_application`.
- Against the page: the corrected label starts with the printed issuer cell on 199 of 202; the filed label on 1.

Name corrections, same query (context-keyed store `row_corrections_by_context`; the `row_corrections` store is keyed
by label text and does not join to a context here):

| Fund | Issuer: corrections / equal to the printed issuer cell | Instrument: corrections / equal to the printed instrument cell |
|---|---|---|
| Ares | 134 / 134 | 52 (50 on published positions) / 48 |
| BCRED | 49 / 23 | 28 / no instrument cell |
| Blue Owl | 1 / 1 | 34 / 34 |
| Apollo | 52 / 52 | 51 (50 on published positions) / 50 |
| HPS | 8 / 2 | 7 / no instrument cell |
| Not context-keyed (`row_corrections`, `agent_investigate_rules`) | 165 issuer (Apollo 135) | 48 |

Totals 409 issuer and 220 instrument, as in `text_fields.md` section 4. All deferred.

## 5. Production's issuer and instrument

Columns: `stg_holdings.issuer_name`, `stg_holdings.instrument_description` (joined through `cmp_row_set`, basis
published, side both). Against the page (`q_l0_fund_summary.sql`):

| Fund | Rows production holds | Issuer filled | Instrument filled | Agrees with page | Corrected | Corrected and agrees with page | Agrees with page where the pattern does not |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ares | 19,769 | 19,769 | 19,769 | 19,317 (97.7%) | 146 | 136 | 136 |
| BCRED | 15,499 | 15,499 | 1,805 | 15,428 (99.5%) | 56 | 51 | 25 |
| Blue Owl | 9,719 | 9,719 | 9,719 | 9,702 (99.8%) | 61 | 60 | 308 |
| Apollo | 7,248 | 7,248 | 7,230 | 7,106 (98.0%) | 234 | 234 | 292 |
| HPS | 8,442 | 8,442 | 353 | 8,425 (99.8%) | 16 | 13 | 10 |

Production's Apollo instrument keeps the rate and maturity text ("First Lien Secured Debt Interest Rate ...").
Production errors seen in examples: Blue Owl instrument "Non-Affiliated Issuer First lien ..." (2026-06-30); HPS
"Cadence - Southwick, Inc." cut into issuer "Cadence"; the pattern makes the same cut, the page shows one name.

## 6. Tagged evidence for a split (`q_l0_tag_axes.sql`, `q_l0_tag_fields.sql`, `q_l0_tag_text_facts.sql`)

- No investment-type, lien, industry or issuer axis on any published position of the five. Apollo's 10 cash rows
  carry an affiliation and a cash axis. The identifier member is the only tagged text that names anything.
- Text facts: Apollo only, `InvestmentMaturityDate` (7,779 positions) and
  `InvestmentVariableInterestRateTypeExtensibleEnumeration` (4,731).
- Debt and equity facts per fund:

| Fund | Positions | Principal | Shares | Rate | Spread | PIK | Maturity tagged | No term fact, no principal, no shares |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 21,191 | 14,983 | 5,904 | 13,733 | 13,672 | 2,758 | 0 | 44 |
| BCRED | 15,531 | 14,417 | 1,039 | 14,346 | 14,214 | 921 | 8 | 48 |
| Blue Owl | 10,527 | 7,443 | 813 | 0 | 7,053 | 781 | 1 | 1 |
| Apollo | 8,034 | 6,693 | 226 | 325 | 7,379 | 301 | 7,779 | 7 |
| HPS | 8,442 | 7,508 | 923 | 6,477 | 6,311 | 851 | 0 | 11 |

So the checks for an instrument text are the kind of fact on the row (principal and spread for debt, shares for
equity), not a tagged name. Apollo's maturity tag can check the maturity text of its label (slice A: 98.6% agree; the
rest are stale labels).

## 7. Constraints from "Shared-model constraints and findings" that apply to label parts (`q_l0_constraints.sql`)

Run as counts; none blocks. Instrument kind text = the printed instrument cell, else the headings above plus the
label's text after " - ".

| Constraint | Kind | Ares | BCRED | Blue Owl | Apollo | HPS |
|---|---|---:|---:|---:|---:|---:|
| Label parts, put back in order, rebuild the label | hard (definition) | not yet built | | | | |
| Issuer printed and the label agree | flag | 209 differ | 93 | 220 (199 relabels) | 102 | 22 |
| Instrument names debt but the row has no principal, rate or spread | flag | 53 | 15 | 2,244 | 0 | 160 |
| Instrument names only equity but the row has a spread or principal | flag | 81 | 61 | 121 | 8 | 29 |
| No kind word at all, row has a spread | flag | 18 | 292 | 0 | 2 | 172 |
| One printed issuer cell, same issuer text on every row beneath (label starts with the carried issuer) | flag | 12,312 of 12,463 | n/a | n/a | measured via 2b | n/a |

Blue Owl's 2,244 are its unfunded-commitment-table positions (the 2,271 kept published by the owner, 2026-11-26):
the row is a commitment, so no principal or spread is tagged. BCRED 292 and HPS 172 sit under headings this crude
word list does not cover ("Structured Finance Obligations"); a heading rule in slice C decides them. Constraints K1
to K3 (rates) do not apply to names. K5 (currency) and K11 (cross-fund) do not apply here.

## What was not measured

- No person read a page. Which of label or page holds the legal name, where they differ, was not checked.
- The 151 Ares carried issuers where the label does not start with the carried text, one by one.
- The `row_corrections` name corrections keyed by label text (165 issuer, 48 instrument): not joined to contexts.
- Whether the page's instrument cell ever differs in meaning from the label's instrument (e.g. a count dropped).
- Footnote marks inside issuer cells were removed by a digit pattern; letter marks ("(a)") were not seen and not
  handled.
- Process note: one inline `python -c` call was used early to list wrapper keys (read-only, it returned at once),
  against the rule; everything else ran as named SQL files.
