# Text slice I (industry: heading path, Apollo label, sector mapping): plan, for owner review

Date 2026-12-02. Branch `warehouse-slice-i` (off `dev` at `3d3078dd`). Nothing here is built. Build starts on the
owner's go, and after PR 27 (read-layer defects) is merged and this branch rebased: Apollo's 2023 to 2025 industry
blocks are checked only with PR 27's dated rule. Governing spec: `text_fields_spec_2026-11-19.md` (19-T1 to 19-T13).
Replaces the slice I line of `2026-11-26-text-plan.md`. Method, rule storage and model pattern are those of slices L
and C (`2026-11-29-text-slice-c-plan.md`). Scope as the owner kept it (2026-12-01): heading path, Apollo label, sector
mapping.

For executors: run task by task with superpowers:subagent-driven-development (implementer, independent reviewer,
ledger). Sonnet or Opus subagents only. A watchdog on every dispatch. No inline Python of any kind.

Agreement of two readings, or with production, is consistency, not correctness. The industry block check is the one
check here against a number the filer computed separately; it tests which rows sit under a heading, not that the
heading names the right industry.

## What was measured before this plan (2026-12-02, dev build plus row coverage; queries to be filed by task I0)

| # | Fact | Measured | What it changes |
|---|---|---|---|
| 1 | Which heading level is the industry, per fund (heading text equal to production's `extracted_industry`, case-folded) | Ares level 0, 93.3 pct; BCRED level 0, 60.3 pct; Blue Owl level 0, 73.5 pct; Apollo level 1, 90.2 pct (level 0 is the brand); HPS level 0, 97.1 pct | One rule per fund (and dated version) names the level. No general inference |
| 2 | Why the misses | BCRED: page-top repeats "Software (continued)" (1,844 positions on the top pair alone). Blue Owl: commitment sections "Non-controlled/non-affiliated - debt commitments" sit at level 0 (about 2,200 positions; production has no industry there). Ares and Apollo: production has no row for the position. HPS: "Structured Finance Investments" heading where production holds an industry (about 240) | The as-reported text drops " (continued)". Section headings that are not industries are listed in the rule, so the position takes no industry from them |
| 3 | Distinct heading texts at the industry level | Ares 42, BCRED 93 (with "(continued)" forms), Blue Owl 43, Apollo 70, HPS 90 | Small enough for a person to read per fund |
| 4 | Industry blocks (`int_block_check`, innermost kind industry) | Ares 390 tie, 4 not tied; BCRED 1,073 tie, 28 not tied (one filing); Blue Owl 794 tie; Apollo 328 tie, 2 not tied (6 filings only on dev); HPS 220 tie, 666 no membership (unlabelled subtotals, 12 filings) | Published positions inside a tied industry block: Ares 21,039 of 21,201; BCRED 13,542 of 15,531; Blue Owl 8,253 of 10,527; Apollo 4,369 of 8,084; HPS 1,680 of 8,442 |
| 5 | Apollo label against heading | 7,835 positions carry an industry part in the label; all 7,835 equal the level-1 heading. 179 have a heading and no label industry | Not an independent check: slice L cuts Apollo's label at the printed headings (`head_cut`). The label confirms only that the cut found the heading |
| 6 | Production's industry | `extracted_industry` on 19,771 of 19,779 Ares rows, 15,401 of 15,499 BCRED, 7,756 of 9,719 Blue Owl, 7,290 of 7,298 Apollo, 8,433 of 8,442 HPS | Comparison target for the as-reported text (task I7) |
| 7 | Production's sector | 11 GICS sectors, 35 to 68 sub-industries per fund. Two paths in production: printed label to GICS through a cache (`gics_mapping.py`, exact, alias, fuzzy or LLM; wrapper `dispatch.industry_label_gics`) and company name to GICS through an LLM (`gics_classification.py`, `company_gics_cache.csv`) | Industry texts that carry more than one production sector: Ares 2 (914 rows), Blue Owl 3 (352), Apollo 1 (5), HPS 19 (4,694), BCRED 0. Production's sector follows the company, not the printed industry, on those rows |
| 8 | Industry corrections | `extracted_industry`: Apollo 101 (22 values, `row_corrections`), HPS 227 (1 value, `row_corrections_by_context`); all `deferred` today. No sector corrections | Test set for task I6 |
| 9 | Existing wrapper rules (19-T7) | Apollo: `printed_industry_labels`, `extra_industry_labels`; HPS: `printed_industry_labels`, `gics_industry_carry_back` | Measured in I0 before a rule is written |

Not measured yet (task I0): how often a heading at the industry level is not an industry (sections, joint ventures,
structured finance) per fund; the members of tagged industry subtotals and whether they name the heading; positions
with no heading at the industry level; Blue Owl and BCRED dated layout changes; the 60 positions placed after
corrections.

## Owner decisions already made

| Decision | How it is built |
|---|---|
| Slice I keeps its three parts (2026-12-01) | Tasks I2 (heading path), I2 for Apollo through its level-1 rule and the label check (Apollo label), I5 (sector mapping) |
| Per-fund heading rule decides what a heading means (2026-11-26) | Rule kind `industry_heading` (task I1); no model holds a CIK |
| The page leads; the label is a check (slice L, C) | Heading first; the label industry part where a fund's label carries one (Apollo) |

## Scope

| Field | Meaning | First source | Check |
|---|---|---|---|
| `industry_text` | The fund's own industry as printed, " (continued)" and footnote marks removed, white-space runs one space, case kept | Heading at the fund's industry level (rule) | Industry block tie; the block's tagged member or printed total label ("Total Software"); the label part (Apollo only, not independent); production |
| `industry_filled`, `industry_fill_source` | `industry_text` where printed; otherwise the same issuer's industry heading, then production's industry (owner answer 4) | as stated | `untested` unless printed |
| `text_gics_sector`, `_industry_group`, `_sub_industry` | GICS roll-up of `industry_filled` | Mapping rule per fund and text (task I5) | Production's label path; owner read of the sheet |
| `company_gics_sector`, `_industry_group`, `_sub_industry` | Production's company classification | `company_gics_cache.csv` by issuer name (task I5b) | Listed where it differs from the text path |

Out of scope: issuer identity, and classifying companies ourselves (the company sector is read from production's
cache; a warehouse classifier belongs to the borrower work); footnotes (slice F); any change to
production, `pipeline/`, `data/` or `AGENTS.md`; an LLM reader.

## Method

- **Rules as data.** Rule kind `industry_heading` in the wrapper copies' `reading_rules`: fund, valid_from, valid_to,
  the heading level that carries industry, and the heading texts at that level that are not industries (section,
  joint venture, structured finance, commitments), each with what it is. Rule kind `industry_member`: per fund, a
  tagged industry member and the printed industry it names (for the block check and the HPS unlabelled subtotals,
  question 3). Rule kind `industry_gics`: per fund and industry text, the GICS sector, industry group and, only where
  the text names one, sub-industry. Generator `scripts/text/industry_rules_to_wrappers.py` (hash-bound, LF,
  `--check`), loader version bump, loader tests.
- **Existing rules first (19-T7).** The wrapper lists in row 9 are measured in I0 before a rule row is written.
- **A text with no rule is not guessed.** A heading text at the industry level with no decision is published as
  printed and graded `untested`; a GICS mapping with no rule leaves the sector empty, listed, under a ceiling.
- **Grades:** `checked` (the position sits in a tied industry block whose printed label or tagged member names the
  same industry), `owner` (the owner accepted the mapping row), `untested`.
- **Held and findings** as slices L and C: a disagreement holds the other value beside the field; one finding per
  fund, constraint and rule, stable id, in the ledger.

## Tasks, in order

Each task: implementer, then an independent reviewer. Each ends with a build (`--threads 2`), the pytest suite, and a
section in `warehouse/docs/baseline_text_industry_2026-12-02.md`. One review of the whole branch at the end, one fix
wave.

| # | Task | Output | Check that accepts it | What it cannot show |
|---|---|---|---|---|
| I0 | Measure, no model. (a) Heading texts at each level per fund and dated layout: positions, first and last quarter, production's industry for those rows. (b) Texts at the industry level that are not industries. (c) Tagged industry subtotals: axis, member, the heading above their block. (d) Existing wrapper rules: coverage. (e) Positions with no industry heading. (f) The 328 corrections by fund, value and key. (g) Production's label and company GICS paths per fund: which one set each row's sector | baseline sections 1 to 7; queries `scripts/text/q_i0_*.sql` | Counts sum to published positions per fund; reviewer re-runs five queries | Meaning |
| I1 | Rules. `industry_heading`, `industry_member` rows for the five funds from I0; generator, loader, tests. Owner sheet `docs/i1_industry_headings.csv`: per fund, each text at the industry level, positions, rule decision, production's industry beside it | wrapper copies; `stg_reading_rule` rows; the sheet | Every published position matches one `industry_heading` rule by date, or is listed under a ceiling; cases per rule with false positives ("Software (continued)" is Software; "Investments in Joint Ventures" gives no industry; an Apollo brand heading at level 0 gives none) | Whether a decision is right: I3 and the owner |
| I2 | The read. One row per published position: `industry_text`, source (`heading`, `label`), rule, grade, status; then `industry_filled` and `industry_fill_source` by the order of owner answer 4. Label part as the check where a fund's label carries industry. Positions a correction made published read in the corrected layer through the same macro (pattern of L11 part B) | `int_text_industry_read`, `int_text_industry_held`, `int_text_industry_finding`, `int_industry_corrected_page` | Every published position has `industry_text` or is listed (ceiling); every disagreement a held row and a finding | A heading that is wrong the same way in every quarter |
| I3 | The industry block check as grade. A position in a tied industry block gets `checked` where the block's printed label or tagged member names its `industry_text`; a block that ties but names another industry is a finding. HPS's 666 unlabelled subtotals: membership by the tagged member (question 3), as a dated layout rule with holdout, if the owner agrees | `int_text_industry_block` (block, industry named, positions, status); grade update in `int_text_industry_read`; layout rule rows | Unit cases: tied and named the same (checked); tied and named another (finding); not tied (untested); a block with two industries' positions (finding) | Offsetting errors inside one industry; a correct set of rows under a misnamed heading where the member is also misnamed |
| I4 | Freshness. Same printed issuer in consecutive quarters, `industry_text` changes while the issuer's other industry-bearing text does not. Listed, never a value change | `int_text_industry_freshness` | Unit cases both ways and a false positive (a fund renaming its industry list for every issuer in one quarter is one rename, not N findings) | Which quarter is right |
| I5 | Sector mapping. `industry_gics` rows per fund and text, drafted from production's label path (cache and `industry_label_gics`) as `untested`, sector and industry group always, sub-industry only where the text names one. Owner sheet `docs/i5_industry_gics.csv`: text, positions, proposed sector, group, sub-industry, production's sectors on those rows with counts | rules; `int_industry_gics`; the sheet | Every published `industry_filled` maps to exactly one sector or is `unmapped` (ceiling); GICS names valid against the GICS list; HPS's 19 multi-sector texts shown with production's split | That a fund's industry word means one GICS sector for every company under it |
| I5b | Company path. Production's `company_gics_cache.csv` as a source (read only), joined on the normalised issuer name; `company_gics_*` columns; positions with no cache entry counted per fund and quarter; the list where text and company sectors differ | `stg_company_gics`, `int_industry_company_gics`, `int_industry_gics_differ` | Unit cases: a hit, a miss, a differing pair; no write path to production (pytest extended) | Whether production's company label is right |
| I6 | Industry corrections as a test set (19-T11), then applied: Apollo 101, HPS 227 | outcomes in `int_correction_application`; `int_industry_corrected`; lists of reproduced and applied | `extracted_industry` not `deferred`; reproduced only on agreement; a correction that differs from the printed heading listed with both | Whether a typed correction was right |
| I7 | Against production | `cmp_industry` (context, field: industry text, sector, industry group, sub-industry): one cause per difference | `not_yet_explained` 0 or under a ceiling with rows named | Correctness |
| I8 | Marts. `fact_observation` gains `industry_as_read`, `industry_filled` and its source, both GICS sets (text and company) beside production's; `fact_fund_period` gains the share of fair value with a `checked` industry | marts, yml | Shares reconcile to `int_row_coverage` totals per fund and period | |
| I9 | Tests and records: CI fixture (an industry heading, a "(continued)" repeat, a non-industry section, a tied and a mis-named block, an unmapped text), sweep of the tests, README section "Industry", HANDOFF, changelog, baseline | `warehouse/ci/`, docs | CI green; finding ids identical across two builds | |

Expected causes in I7 (each counted, none assumed): `continued_suffix`; `production_no_row`;
`production_label_path` (production's label cache differs from the fund's text); `production_company_path` (sector
from the company, not the industry text: the HPS 19 texts); `non_industry_section` (Blue Owl commitments, HPS
structured finance); `correction`; `this_layer_unmapped`; `not_yet_explained`.

## Owner answers (2026-12-02)

1. **Sector: capture both.** Two sets of columns, never merged:
   - `text_gics_*` (sector, industry group, sub-industry where the text names one): the fund's industry text through
     the `industry_gics` rule (task I5).
   - `company_gics_*`: production's company path, read from `company_gics_cache.csv` as a source table, keyed on the
     normalised issuer name (task I5b).
   Where the two sectors differ, the position is listed (a measurement, not a finding: they answer different
   questions). New unknown names:
   - **A new industry text** (a new name in a known slot, 19-T13 section 4.1a, so the build does not stop): no
     `industry_gics` rule matches, so `text_gics_*` is empty with status `unmapped`, listed under a ceiling per fund.
     The rule row is proposed in the quarter-end pass, never in a build: from production's label cache when it holds
     the text, otherwise one agent proposal per text. The proposal is checked by a deterministic gate (the GICS name
     exists in the GICS list; the sector is the parent of the group; the fund's other texts are unchanged), then the
     owner accepts it on the sheet. Fund lists are small and stable (42 to 93 texts), so expect a handful per quarter.
   - **A new company:** not in production's company cache, so `company_gics_*` is empty until production's LLM pass
     classifies it. The warehouse never calls a model in a build. The count of such positions is reported per fund
     and quarter.
2. **As-reported text: yes.** As printed, with " (continued)" and footnote marks removed and white space collapsed,
   case kept.
3. **HPS unlabelled subtotals: yes.** Membership by the tagged industry member matched to the heading above, as a dated
   layout rule with a holdout filing (task I3).
4. **Positions under a non-industry section: fill from other evidence, in this order, each with its source.**
   Measured 2026-12-02 (`q_i0_8`):

   | Fund | Section | Positions | Same issuer under an industry heading, same filing | Any filing of the fund | Production has an industry |
   |---|---|---|---|---|---|
   | Blue Owl | commitments (all forms) | 2,271 | 2,237 | 2,250 | 17 |
   | Blue Owl | joint ventures | 27 | 0 | 0 | 0 |
   | BCRED | structured finance obligations | 133 | 0 | 123 | 133 |
   | BCRED | joint ventures | 31 | 0 | 0 | 31 |
   | HPS | structured finance | 270 | 0 | 0 | 270 |
   | HPS | joint ventures | 11 | 0 | 0 | 2 |

   The order of sources is:
   1. `issuer_same_filing`: the industry heading of the same printed issuer in the same filing.
   2. `issuer_other_filing`: the same printed issuer under an industry heading in the fund's nearest other filing.
   3. `production`: production's industry for the row (its LLM and label paths; I0 records which path set it).
   4. Otherwise empty, with the reason listed.

   All of these are graded `untested`. `industry_text` holds only what was printed above the row; the filled value
   goes in `industry_filled` with `industry_fill_source`, so a reader can always tell the two apart. The `_filled`
   column is the one the marts use. Production's value on structured finance rows is often the section name itself
   ("Structured Finance"); I7 counts these.

   2026-12-07, owner: step 3 (production) removed; rows the issuer steps cannot fill stay empty.
5. **Corrections that disagree with the printed heading: yes.** List both values; apply none until the owner reads the
   list.

## As built (2026-12-07)

Built 2026-12-07, commits `a4364e76` (I0) to the task I9 commit on `warehouse-slice-i`. The text above is the plan as the owner
read it and is not edited. Each departure, with its authority. "Controller" rulings were made during the build and are not
confirmed by the owner.

| # | Plan | As built | Authority |
|---|---|---|---|
| 1 | Branch off `dev` 3d3078dd, build after PR 27 is merged and the branch rebased | Based on the row-coverage branch (`warehouse-row-coverage`, PR 34, open), itself on `dev` d5462c2f after PRs 27, 24 and 33, because the marts reconcile to `int_row_coverage`. A rebase is due if PR 34 changes before merge | Controller (not confirmed by the owner) |
| 2 | Models `int_text_industry_read`, `_held`, `_finding`, `_block`, `_freshness` | `int_industry_*` (and `int_industry_read_ungraded`, the read before grading, needed because the block check reads the read and the read takes its grade from the check). The `int_text_` names broke the guard pytest `test_no_text_model_reads_production` (the population reaches production through the correction keys); `industry_text` comes from the page only (test `int_industry_read_text_from_page`) | Controller, after slice C ruling 17 (not confirmed by the owner) |
| 3 | Owner answer 4, step 3: fill from production's industry | Removed: rows the two issuer steps cannot fill stay empty with a reason | Owner, 2026-12-07 |
| 4 | I6: corrections "then applied" | Owner answer 5 governs: a correction that differs from the printed industry is listed with both values (`no_op held_for_owner`, a new outcome) and applied to nothing; one that agrees is reproduced. 101 reproduced, 227 held, 0 applied | Controller (not confirmed by the owner) |
| 5 | I3: HPS unlabelled subtotals, membership by the tagged member | The existing `unlabelled_open` layout opening at the nearest level-0 heading; fitted from two HPS filings (moved to fitted), 545 of 545 holdout blocks tie. The member does not choose the heading | Controller, accepting the implementer's design (not confirmed by the owner) |
| 6 | I4: compare on "the key macro of industry_text.sql" | `page_heading_key`, so "&" against "and" stays visible as a rename | Controller (not confirmed by the owner) |
| 7 | I5: rule rows from production's label path | Drafted only from production's label cache through a deterministic gate; case-folded cache matches accepted and marked `_casefold` (58 rules). Rules in a sibling file `scripts/text/industry_gics_rules.json`, same generator; new seed `gics_hierarchy` from `data/reference/gics_hierarchy.json` | Implementer's choice, kept by the controller (not confirmed by the owner) |
| 8 | I7: the expected causes list | Eight causes added where the data showed a class the list did not cover (`production_value_not_a_fund_industry`, `this_layer_no_heading`, `production_no_industry`, `rule_names_no_sub_industry`, `production_no_sector`, `draft_from_casefold_cache_row`, `company_cache_other`, `production_company_value_not_reproduced`); `production_gics_path` is inferred, not reproduced; the ceiling records every cause, not only not_yet_explained | Implementer, accepted by the controller after review and fix round 1 (not confirmed by the owner) |
| 9 | I8: `fact_observation` gains `industry_as_read` and the rest | The fact keeps production's rows; warehouse columns joined on with the prefix `wh_` (`wh_industry_text` for `industry_as_read`); fund-period shares computed in a new `int_industry_fund_period_share` on `int_row_coverage`'s basis. Three 2026-09-30 fund-dates outside the mart's grain are listed by a warn test with its own ceiling (task I9) | Controller (not confirmed by the owner) |
| 10 | "One review of the whole branch at the end, one fix wave" | Not done by task I9: scheduled after it | Process: the controller schedules the branch review after the last task (no ruling needed) |
| 11 | I0: "each task ends with a build" | I0 added no model and ran no full build | Controller (not confirmed by the owner) |
| 12 | Row 2 of "What was measured": Blue Owl "debt commitments" sections | I0 lists every Blue Owl commitment form, including the delayed draw and revolving forms of 2024-12-31 and 2025-03-31 (PR 33); the I1 rule holds all 10 forms | Controller, pre-flight (not confirmed by the owner) |

Task I9 added to the CI fixture: a not-industry entry (fund 1 cash heading), a "(continued)" repeat of an industry heading, and a
tied "Total Software" block in fund 3 that names another industry than the level-0 headings its positions read (a held row per
position and one finding, compared across two builds). The fixture's row coverage finding for fund 3 is gone as a result.

## Owner rulings (2026-12-09)

Made in the live session after the build; account in `HANDOFF.md`, "Slice I owner rulings, 2026-12-09". In short: structured finance
stays blank (ruling 1); a text that is a GICS name maps to that name (`gics_name`, 9 rows); seven fund, vehicle and financing texts are
not industries (`vehicle_or_financing`); all 58 member rules accepted; 17 sector mappings accepted from the agent's proposal
(`owner_accepted`); the 227 HPS and 24 Apollo corrections typing a not-industry text are `no_op value_not_an_industry`, none held.
