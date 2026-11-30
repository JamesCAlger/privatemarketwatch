# Text slice C (class, lien, instrument type): plan, for owner review

Date 2026-11-29. Branch `warehouse-text-slice-c` (off `dev` at `9f5156a0`). Nothing here is built. Build starts on the
owner's go. Governing spec: `text_fields_spec_2026-11-19.md` (19-T1 to 19-T13) and `text_fields.md`. Replaces the
slice C line of `2026-11-26-text-plan.md`. Method, rule storage and model pattern are those of slice L
(`2026-11-26-text-slice-l-plan.md`; state in `HANDOFF.md`, "State after text slice L").

For executors: run task by task with superpowers:subagent-driven-development (implementer, independent reviewer,
ledger). Sonnet or Opus subagents only. A watchdog on every dispatch.

Agreement of two readings, or with production, is consistency, not correctness. Heading, cell and label are typed by
the same filer. No page was read by a person. The fund-level totals check (task C6) is the first check in the text
work that compares against a number the filer computed separately; it tests totals, not rows.

## What was measured before this plan (2026-11-29, queries in `scratch/2026-11-29_slice_c/`)

| # | Fact | Measured | What it changes |
|---|---|---|---|
| 1 | Do filers tag class, lien or type on a position? | No. Every position context carries only the identifier (0 pct, all five funds, all quarters) | The printed page is the source. No tag can lead |
| 2 | Do filers tag class and lien anywhere? | Yes, on subtotal tables, all five funds: `InvestmentTypeAxis`, `FinancialInstrumentAxis`, `FairValueByAssetClassAxis` (e.g. `DebtSecuritiesFirstLienMember`, `DebtSecuritiesSecondLienMember`, `UnsecuredDebtMember`, `EquitySecuritiesMember`, `OtherSecuredDebtMember`, `StructuredFinanceMember`; Ares has a unitranche member). Confirmed as subtotals for BCRED only | A fund-level check exists (task C6). C0 confirms it for the other four |
| 3 | How large is the vocabulary? | Distinct printed instrument texts (case-folded): Ares 180, BCRED 83, Blue Owl 65, Apollo 21, HPS 30: 379 in all. Distinct heading texts per level: Ares 42; BCRED 69 / 25 / 13; Blue Owl 43 / 5 / 5; Apollo 677 (brand) / 70 (industry); HPS 90 / 18 / 8 | **A vocabulary, not word rules.** Each distinct text is mapped once, as a rule row. About 450 texts carry class (instrument texts plus the class-bearing heading levels). A person can read that list |
| 4 | Where is the class printed, per fund? | Ares, Blue Owl, Apollo: in the instrument cell on (nearly) every row (21,182 of 21,191; 10,527 of 10,527; 8,014 of 8,034). BCRED, HPS: in a heading ("First Lien Debt", "Other Secured Debt", "Equity and other"); the cell has an instrument on 1,823 of 15,531 and 307 of 8,442 rows | Two sources per position only where a fund prints both. The heading is the only source on about 21,800 BCRED and HPS rows |
| 5 | What does production hold? | Category on every row; lien on most loans; instrument type empty on 48,170 of about 60,700 rows (BCRED 8 filled, HPS 1) | For BCRED and HPS type there is nothing to compare with |
| 6 | Deferred corrections on these fields | `asset_category` 53, `instrument_type` 64, `lien_position` 4, `issuer_category` 31; roll-ups `index_classification` 40, `asset_class` 22, `exposure_type` 18 | Test set for task C10 |
| 7 | Rows where production's class looks wrong (examples, latest quarter) | HPS "Holdings 2, L.P.", cell "L.P. Interest", heading "Equity Investments": production says loan, principal 187.5M. BCRED "Signal Peak CLO 14", cell "Subordinated Notes", heading "Structured Finance Obligations - Equity Instruments": production says loan, principal 26.0M (38 such rows) | Class changes amounts. Task C9 lists before it applies |
| 8 | "unitranche", "last out" in any instrument text or heading | 0, latest quarter only | The value exists in the list; no row uses it today |

Not measured yet (task C0): printed subtotal rows under headings; whether Blue Owl's, Apollo's, Ares's and HPS's tagged
subtotals are fair-value totals that sum to the schedule; how many texts map to more than one production class; the
vocabulary rules the wrappers already hold (19-T7).

Counts in rows 3 and 4 are on the 63,725 positions with a printed row before task L11; the 60 positions placed after
corrections are read in the corrected layer (see "Boundaries").

## Owner decisions already made (2026-11-29, in session)

| Decision | How it is built |
|---|---|
| Read what the filing prints (category, lien, type); map to production's schema afterwards | Tasks C2 to C4 read three fields into controlled value lists. Asset class, exposure type and index class are a mapping on top (task C2), never read from text |
| Unitranche and last-out keep the printed value; rolled up to first lien only in a mapping | `lien` values `unitranche`, `first_lien_last_out` exist; the mapping seed rolls them up |
| The page leads; add a freshness check | Label is the check (as slice L). Task C5: page class changed while the label did not, and the reverse |
| Principal stays empty on equity; cost holds the amount invested | Task C9: "no principal on an equity or fund class" (D17), listed before it is applied |
| An LLM second reader over the distinct texts, as a check only, tested first | Task C7. It never sets a value |
| N1 to N3 may block | Task C1 |

## Scope

| Field | Meaning | First source | Second source (check) |
|---|---|---|---|
| `category` | loan, common equity, preferred equity, warrant, fund interest, structured debt, structured equity, cash, other | Ares, Blue Owl, Apollo: instrument cell. BCRED, HPS: class heading (see owner question 1 where both print) | the other of cell and heading where printed; the label's instrument part |
| `lien` | first lien, second lien, other secured, unsecured, subordinated, unitranche, first lien last out; empty on equity | same | same |
| `instrument_type` | term loan, revolver, delayed draw, bond or note, certificate, common, preferred, units, LP or LLC interest, warrant, CLO tranche | instrument cell (all funds, where printed) | label's instrument part |
| `asset_class`, `exposure_type`, `index_classification` | production's roll-ups | mapping from the three fields above and `issuer_category` | production (comparison only) |

Out of scope: industry and what an industry heading means (slice I); footnote markers (slice F); issuer identity;
the deferred corrections on `reference_rate_source`, `reference_rate_type` (399 each), `coupon_type` (246) and
`principal_fx_status` (202), which are rate and amount fields, not class; any change to production, `pipeline/`,
`data/` or `AGENTS.md`.

## Method

- **Vocabulary rules as data.** New rule kind `class_text` in the wrapper copies' `reading_rules`: fund, source
  (`instrument_text` or `heading`), the text (normalised as `name_norm`, case-folded), `category`, `lien`,
  `instrument_type` (each may be empty: "this text does not say"), valid_from, valid_to. New rule kind
  `class_heading`: per fund and table signature, which heading level carries class (and which carry industry or
  affiliation, named but not read here). Written by a generator `scripts/text/class_rules_to_wrappers.py` (hash-bound,
  LF, `--check`), loaded by `readings_loader/` (version 14). No model holds a CIK, a fund name or a class word.
- **Existing rules first (19-T7).** The vocabulary rules the wrappers already hold are measured in C0 before a new
  row is written.
- **A text with no rule is not guessed.** It is `unmapped`, listed, under a ceiling per fund. A new text in a new
  quarter is the "changed" trigger.
- **The draft mapping is checked four ways**, none of them production: heading against cell (per position); label
  against page (per position); our totals against the filer's tagged subtotals (per fund and quarter); the owner's
  read of the vocabulary sheet (per text). The LLM reader is a fifth, if its test passes.
- **Grades** on every value: `checked` (two page sources agree, or the totals check passes for that fund, quarter and
  class), `owner` (the owner accepted the vocabulary row), `untested` (one source, kept rather than left empty).
- **Held and findings** as slice L: a disagreement holds the other value beside the field; one finding per fund,
  constraint and rule, with a stable id.
- No agent proposes vocabulary rows in this slice. The residue agent accepted nothing in slice L; unmapped texts go
  to the owner sheet.

## Boundaries (as slice L)

- The class read (`int_text_class_*`) has no path to production or to the corrections step
  (`pytests/test_text_models_no_production.py`, extended).
- Positions a correction made published are read after corrections, through the same macro, in the corrected layer
  (the pattern of task L11 part B). One definition of the class read, called from both places.
- Class-dependent changes to amounts and rates (task C9) are made downstream of the class read and of corrections,
  never inside the numeric reads of slices 3, 4 and R.

## Tasks, in order

Each task: implementer, then an independent reviewer. Each ends with a build (`--threads 2`), the pytest suite, and a
section in `warehouse/docs/baseline_text_class_2026-11-29.md`. One review of the whole branch at the end, one fix wave.

| # | Task | Output | Check that accepts it | What it cannot show |
|---|---|---|---|---|
| C0 | Measure, no model. (a) Vocabulary inventory per fund and source: text, positions, first and last quarter, production's values for those rows (how many texts map to more than one production class). (b) Heading role per level, per fund and table signature. (c) Existing wrapper vocabulary rules: coverage. (d) Tagged subtotals per fund: axis, member, concept, value; are they fair value, do the members sum to total investments, which filings. (e) Printed subtotal rows under headings: present or not, per fund. (f) Re-identify the 166 unit-count principals (D17), the 406 PIK-only rates, the 893 Ares preferred-dividend rows, the BCRED CLO "Units" rows. (g) The class corrections by field, store and key | `baseline_text_class_2026-11-29.md` sections 1 to 7; queries `scripts/text/q_c0_*.sql` | Counts sum to published positions per fund; reviewer re-runs five queries | Meaning |
| C1 | N1, N2, N3 block: severity error, ceiling 0, in the full build and the CI fixture. Fix the fixture where N2 fails | `tests/int_text_name_constraint_n1.sql`, `int_name_corrected_n2.sql`, `int_text_name_constraint_n3.sql`; fixture | A deliberately broken case fails the build (unit case each) | N1 is largely true by construction |
| C2 | Value lists and the mapping. Seeds `class_category`, `class_lien`, `class_type` (value, definition, one printed example). Seed `class_rollup`: (category, lien, type, issuer kind) to production's `asset_category`, `lien_position`, `instrument_type`, `asset_class`, `exposure_type`, `index_classification`; structured credit by explicit rows, not by keyword | four seeds; `int_class_rollup` | Every combination that occurs maps to exactly one roll-up row (test, ceiling 0); owner reads the three value lists (question 2) | Whether production's roll-up definitions are right |
| C3 | Vocabulary rules. `class_text` and `class_heading` rows for the five funds from the C0 inventory; generator, loader version 14, loader tests. The owner sheet `docs/c3_class_vocabulary.csv`: one line per text, positions, proposed values, production's values beside them, sorted by positions | wrapper copies; `stg_reading_rule` rows; the sheet | Every published instrument text and class heading matches exactly one rule by date, or is `unmapped` under a ceiling per fund; cases per rule kind, with false positives (an industry heading "Capital Markets" gives no class; "Preferred Apartment Communities" as an issuer gives none) | Whether a mapping row is right: that is checks C4 to C7 and the owner |
| C4 | The read. Class from each page source apart, then one value per field with source, rule and grade. Label's instrument part through the same vocabulary as the check | `int_text_class_source` (accession, context_id, source, category, lien, instrument_type, rule_id); `int_text_class_read` (accession, context_id, field, value, source, grade, rule_id, status, other_value); `int_text_class_held`; `int_text_class_finding`; `int_text_class_agreement` (fund, quarter, field) | Every published position has a `category` or is listed (ceiling); agreement per fund, quarter and field reported, with `not_compared` shown; every disagreement a held row and a finding | Two sources wrong the same way; a fund that prints one source |
| C5 | Freshness. Keyed on text, no position matching: (a) same label text in consecutive quarters, page class differs between them; (b) same printed issuer and instrument text in consecutive quarters, label class differs. Listed, never a value change | `int_text_class_freshness` (fund, quarter, kind, key text, value before, value after) | Unit cases both ways and a false positive (a real reclassification where both change together is not flagged) | Whether the page or the label is the stale one |
| C6 | Fund-level totals. (a) Tagged subtotals read with a member-to-class mapping as rule data (`class_member` rows); our fair value summed by the same classes. (b) Printed subtotal rows, if C0 finds them. Difference per fund, quarter and class, listed; a pass grades the class `checked` for that fund and quarter | `int_class_subtotal_tag`; `int_text_class_total_check` (fund, quarter, class, filed total, our total, difference, status) | The tagged members sum to the fund's total investments at fair value where the filer tags a total (test); differences above the rounding unit listed with the positions that could explain them | Which row is wrong; offsetting errors inside one class |
| C7 | The LLM reader, tested before it is used. Bundle: one distinct text, its fund's value lists, the heading path where the text is a cell; no production value, no value of ours. Sonnet, one request per text, twice with the options reversed, run by the controller. Measures: repeat-run agreement; agreement with the owner-accepted sheet rows; confident-and-wrong count. Only if the owner then says so does it become a flag (`C-LLM`: reader differs from the rule), never a value | `text_runs/2026-11-29_class_run1/` (bundles, proposals, usage, evaluation); seeds; `int_text_class_reader` | The evaluation is written before the owner sees any use of it; run folder grep for the API key is clean | That agreement with a model is correctness |
| C8 | Constraints (K9), each first as a count. Class against rate fields (equity with a spread or reference rate; loan with no rate, spread or principal); class against amounts (equity with a principal; loan with a share count and no principal); lien against class (a lien on equity). They replace the word lists of N6 and N7 with the class read; N6 and N7 stay until the counts are compared | `int_text_class_constraint` (accession, context_id, constraint, result, reason); findings | Counts per fund beside N6 and N7's; unit cases with false positives (PIK preferred with a dividend rate is not a failing "equity with a rate" until question 4 is answered) | Meaning |
| C9 | Class-dependent values, listed before applied. (a) D17: no principal on an equity or fund class: the 166, plus what the class read adds or removes. (b) The loan test for the 406 PIK-only rates. (c) The 893 Ares preferred-dividend rows. (d) CLO equity "Units" and "Subordinated Notes" amounts. One list per rule with counts and fair value; the owner signs each list (question 5); then applied in a model after corrections | `docs/c9_*.csv`; `int_field_classed` (accession, context_id, field, value, value_before, rule, reason) | Nothing applied without the owner's line in the HANDOFF; `cmp_amount` and `cmp_rate` causes move by exactly the listed rows | Whether the class that triggers a change is right: only as good as C4 to C7 |
| C10 | Class corrections as a test set (19-T11), then applied: `asset_category` 53, `instrument_type` 64, `lien_position` 4, `issuer_category` 31; the roll-up fields through `class_rollup` | outcomes in `int_correction_application`; `int_correction_class`; `int_class_corrected`; lists of reproduced and applied | None of these fields left `deferred`; reproduced only on agreement; a correction that differs from a printed value is listed with both | Whether a typed correction was right |
| C11 | Against production | `cmp_class` (context, field): one cause per difference; roll-ups compared through the mapping | `not_yet_explained` 0 or under a ceiling with rows named | Correctness |
| C12 | Tests and records: CI fixture (a class heading, a cell that disagrees with it, an unmapped text, a subtotal that does not add up), sweep of the tests, README section "Class", HANDOFF, changelog, baseline | `warehouse/ci/`, docs | CI green; finding ids identical across two builds | |

Expected causes in C11 (each counted, none assumed): `convention` (production's value is the roll-up of ours);
`production_type_empty` (BCRED, HPS); `production_follows_label`; `production_class_from_keyword_in_name` (a class word
in an issuer name); `structured_credit_mapping`; `old_wrong` (HPS "L.P. Interest" as a loan); `this_layer_unmapped`;
`not_yet_explained`.

## The LLM run (task C7)

- About 450 texts, two requests each: under 1,000 requests, small prompts. Expected cost a few dollars; ceiling 5 USD,
  stop if reached. The run is paid: it needs the owner's go (question 6).
- The reader returns one value per field from the lists, or "cannot tell". Never a row's answer, never a new value.
- Stated before the run: the reader is not adopted on agreement alone. It is adopted as a flag only if repeat-run
  agreement and agreement with owner-accepted rows are both high AND its disagreements, read one by one, include real
  mapping errors. If it only agrees, it adds nothing and is dropped.

## Owner questions

### Needed before the build

1. **Heading against cell, where a fund prints both and they differ** (BCRED and HPS rows with a cell instrument;
   Blue Owl prints "Debt Investments" and "Equity Investments" headings). Example: "Subordinated Notes" under
   "Structured Finance Obligations - Equity Instruments". Recommendation: the class heading leads for `category` and
   `lien` (the fund's own subtotals are built on its headings, so the totals check tests the same thing); the cell
   leads for `instrument_type`; every difference is held and listed.
2. **The three value lists** (task C2). Recommendation: review them once C2 drafts them; they are short.
3. **The vocabulary sheet** (task C3, about 450 lines, sorted by positions; the first 100 lines cover most
   positions). Will the owner read it? Recommendation: yes, at least the first 100 and every line where our value
   and production's differ. It is the only step in the text work where a person reads the filer's words.

### Can run on the recommendation

4. **Ares preferred dividends (893 rows): is a PIK dividend on preferred equity an all-in rate?** Recommendation:
   decide on the C0 list. Until then the rows are listed and unchanged, and the "equity with a rate" constraint does
   not count them as failures.
5. **Class-dependent changes** (task C9). Recommendation: each list signed before it is applied, as agreed.
6. **The paid LLM run** (ceiling 5 USD). Recommendation: go.
7. **A debt-like instrument issued by a fund vehicle** (Ares "Subordinated certificates" of the Senior Direct Lending
   Program, 1.15B, under "Investment Funds and Vehicles"). Recommendation: `category` and `lien` from the cell (loan,
   subordinated); the fund nature goes to `issuer_category` and from there to exposure type in the roll-up.
8. **CLO equity.** Recommendation: its own `category` value `structured_equity`; whether its printed amount is a par
   is decided on the C9 list.

## What this slice will not show

- That a class is right. A vocabulary row can be wrong for every position that uses it; the totals check catches
  that only when the error moves fair value between the filer's own classes.
- Type for BCRED and HPS rows with no cell instrument: the heading gives class and lien, not type. Those stay empty.
- Anything about the 56 funds outside v0.5. The vocabulary is per fund; widening means new rows, not new code.

## Owner answers (2026-11-29, in session)

- Question 1: yes. The class heading leads for `category` and `lien`; the cell leads for `instrument_type`; every
  difference is held and listed.
- Question 2: yes. The owner reviews the three value lists when task C2 drafts them. The lists and the roll-up are
  global seeds (`seeds/class_category.csv`, `class_lien.csv`, `class_type.csv`, `class_rollup.csv`); a wrapper rule may
  use only a value in the lists (test).
- Question 3: yes. The owner reads the vocabulary sheet: at least the first 100 lines and every line where this
  layer's value and production's differ.
- Questions 4 to 8 run on the recommendation until the owner says otherwise. The paid run of task C7 is confirmed
  with the owner before it starts.

## Change of 2026-11-29 (owner, in session): task C6 leaves this slice

- Task C6 (fund-level totals) is removed from slice C. The totals and subtotals work becomes its own slice, to be
  planned with the owner. State of that discussion, the measurements behind it and the open questions:
  `2026-11-29-totals-slice-discussion.md`.
- Slice C finishes without it. Limit recorded: for the two funds whose class comes from the instrument cell alone,
  nothing independent tests the class until the totals slice exists.
- The grade rule in "Method" that a class is `checked` where "the totals check passes" does not apply in this slice:
  a value is `checked` only where two page sources state the same value (ledger ruling 15).
- Tasks C7 to C12 do not depend on C6. Task C7 (the paid LLM run) still waits for the owner's go.
- Other changes made during the build, each a controller ruling in the ledger and in the baseline
  `baseline_text_class_2026-11-29.md`: there is no `class_heading` rule kind (class is read from a heading's text at
  any level); the vocabulary gained the field `issuer_kind`; the three "unspecified" categories are parents that a
  more specific cell refines; a superseded section heading gives no field; the label fills a field only where the
  page states nothing and the label does not contradict the page's category; the position model is `int_class_position`.
