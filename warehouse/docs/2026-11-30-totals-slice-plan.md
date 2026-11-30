# Totals slice: plan (draft for owner review, 2026-11-30)

Branch `warehouse-totals` (off `dev`, after text slice C is merged). Nothing here is built. Five v0.5 funds.

A block that ties shows the printed rows add up. It does not show that any row is right, that a row sits under the
right heading, or that a heading means what it says. No page was read by a person.

Read first: `warehouse/docs/2026-11-29-totals-slice-discussion.md` (how the idea developed) and the measurements of
2026-11-30 (task T0 moves them into `warehouse/docs/baseline_totals_2026-11-30.md`).

## Owner decisions already made

| Date | Decision | How this plan builds it |
|---|---|---|
| 2026-11-29 | Totals are their own slice | This plan |
| 2026-11-29 | Extend the row role; do not add ever more columns | T1 edits the role rules; detail in one narrow table (T2) |
| 2026-11-29 | Split aggregates into totals and subtotals, so positions can be compared with each | T2 (level), T6 (comparison) |
| 2026-11-29 | Membership from the page and iXBRL, not from a mapping of our class values | T3, T5, T6 |
| 2026-11-30 | Edit the existing role logic, not a second classifier on top | T1. One role value `aggregate`; total or subtotal is in the detail table |
| 2026-11-30 | Total rows close sections in the heading model, as its own task, effect measured | T4 |
| 2026-11-30 | Per-filer layout rules in the wrapper, accepted only if blocks tie on filings the rule was not written from | T5 |
| 2026-11-30 | Zero tolerance; every block that does not tie is a finding; all of them go to the ledger for agent remediation, unexplained ones included | T6, T8, T9 |
| 2026-11-30 | A warehouse ledger; it will replace production's ledger when the warehouse replaces production | T8 |
| 2026-11-30 | Note-table class totals (old part C) are left out | Not in this plan |
| 2026-11-30 | The warehouse stays separate from production: no write path | Boundaries below |

## What was measured (2026-11-30, latest two filings per fund)

- Most printed subtotals have NO label (first cell is the cost figure): Ares 412 per filing, Apollo 243, BCRED 162,
  Blue Owl 61, HPS 6. Every one carries a tagged fair value on a context with no investment identifier.
- Blocks that tie exactly: Ares 833 of 833 (rule fixed before any sum). With a second rule written AFTER seeing the
  misses (fitted): Apollo 600 of 600, BCRED 377 of 405, HPS 221 of 235, Blue Owl 121 of 153. Every tie is exact in
  printing units. Every miss equals one identified row (a cash bucket, a commitments line listed in another schedule,
  a joint venture's cash row). The rest could not be given a membership.
- No single membership rule fits all five funds.
- No printed total row is published as a position. 72 old Apollo total rows are `unresolved` (not published).
- The page model marks a new page-top section heading as a continuation (HPS).
- This warehouse ties to the filed total for all five funds at 2026-03-31. The two defects recorded for production
  (one fund about 6 pct over its filed total, one fund dropping 11 positions) are not in the warehouse's data.

## Tasks

| # | Task | Output | Check that accepts it | What it cannot show |
|---|---|---|---|---|
| T0 | Freeze the measurements. Move the report and its queries into the repository. Name the HOLDOUT: for each fund, every filing other than the two the layout rules were fitted on. Nothing reads the holdout until T5's acceptance run | `docs/baseline_totals_2026-11-30.md`, `scripts/totals/q_t_*.sql`, a list of holdout filings | Reviewer re-runs five queries | - |
| T1 | Role edit (rule 1 split). A context with no investment identifier becomes `aggregate` when: the fact is the investment fair-value concept, at the filing's period end, and every dimension on the context is on a short list of axes (class or type, industry, affiliation, issuer; none = the fund total). The axis list is seed data, not names in SQL. Everything else stays `not_schedule` | `int_role_structure`, `int_source_row` (new rule number), seed `aggregate_axis` | The set of published rows is IDENTICAL before and after (row snapshot); `cmp_row_set` unchanged; the path that lets a correction add a row still works (unit case); false positives must stay `not_schedule`: a fair-value-hierarchy table (level 1/2/3 axis), a borrowings fair value, a roll-forward | Whether a tagged total is right |
| T2 | Aggregate detail: one narrow table with rows only for aggregates | `int_aggregate` (accession, context_id, level total / subtotal / cross_subtotal, dimensions, members, how recognised: label, sum, tag, cash bucket, twin_of) | One row per aggregate; twins (same value, same filing, two member names) marked, never summed twice | Which twin is the right name |
| T3 | Printed total rows: rows of a schedule table that carry a fair value and are no position's row, labelled or not, joined to their aggregate | `int_page_total_row` (accession, table, row, context_id, label or empty, printed value) | Every such row has exactly one aggregate; a printed total row whose context is `position` or `unresolved` is a finding (today: 72, one fund, 2023 to 2025) | - |
| T4 | Heading model: a total row closes its section and what is nested in it; a row with numbers may open a block; a new section heading at a page top is not a continuation | `int_page_heading`, `int_position_heading` | Old against new for EVERY published position: heading path, issuer, instrument, category, lien, type. Each moved value listed with its reason. Expected to move: 135 positions of one filing (heading with numbers), 396 positions under an old section heading, the page-top cases. Anything else that moves is explained or the change is not accepted | Whether the new heading is the right one |
| T5 | Layout rules, per filer, dated, in the wrapper copies (new rule kind; loader version 15): how an issuer group opens (a heading, or a position row); whether totals carry a label; label words that differ from the heading's; affiliation nested inside class; members listed in another schedule; a cash bucket row that belongs to a block | wrapper rules; generator with `--check` | Written from the two fitted filings only. Then ONE acceptance run on the holdout: tie rate reported for fitted and holdout filings apart. A rule is not edited after seeing the holdout; a failing layout is listed and the next rule version is dated and loses that filing as holdout | That a rule which ties is the true layout |
| T6 | Block reconciliation, after corrections, tolerance 0 printing units | `int_block_check` (accession, aggregate, level, filed value, our sum, members, difference, status ties / not_tied / no_membership / empty, hint) | Counts per fund and level; the fund-level check of today stays and must agree with the grand-total block. Hints, computed not judged: difference equals one row in the block; equals a row next to the block; a neighbour block is off by the opposite amount; a multiple of 1,000; none | Offsetting errors; a wrong row inside a block that ties |
| T7 | Proof of power by seeded errors (the warehouse does not hold the known production defects, so they cannot prove the check) | CI fixture cases and unit cases | Drop a row, duplicate a row, change an amount, move a row to the next block: each gives exactly the expected finding and hint. An untouched fixture gives none | Errors of a kind nobody seeded |
| T8 | The warehouse ledger. (a) Every finding model gets a stable id that survives a rebuild AND a re-filed quarter (fund, period, what the block is; not the accession). (b) An append-only decisions store, loaded like the rule data, with production's states and disposition classes (`as_filed`, `not_applicable`, `informational`; a misfiring check is not a disposition). (c) One view of all findings with their state: open, proposed, disposed, fixed (no longer produced), reopened. (d) Carry-forward: a decision stores what it saw (filed value, our sum, difference); when the finding's numbers change, the decision no longer applies and the finding reopens | `warehouse/ledger/` (its own folder, no fund logic), `stg_ledger_decision`, `ledger_finding`, a named script to record a decision | Unit cases: a decision carries to the next build; it reopens when the numbers change; a decision for an unknown finding is listed; nothing in the store can be edited in place without the drift check failing | Whether a recorded decision was right |
| T9 | Agent remediation, tested before it is used. Bundle: the printed rows of the block and its neighbours, the filed total, the difference, the hint. The agent returns a probable cause, the rows it relies on and a proposed kind of fix. It changes no data. First run on the SEEDED errors of T7, where the answer is known: recall, false causes, repeat-run agreement. Only then on real findings, recorded in the ledger as `proposed` with the run id | run folder; ledger rows | The evaluation on seeded errors is written before the owner sees any real result. Paid: needs the owner's go and a ceiling | That an agent's cause is the true cause |
| T10 | Publish the reconciliation numbers per fund and quarter: filed total, row sum, the basis (with or without cash), blocks, tied, not tied, no membership | `fact_fund_period` | Agrees with T6 | - |
| T11 | Production's rows on the printed blocks (comparison side only): the same block sums on production's fair values, through the existing row bridge | `cmp_block` | Lists the blocks where production does not tie and this layer does. Expected to localise the two recorded production defects, if they are still there | Which side is right where both miss |
| T12 | Tests sweep, CI fixture, README, HANDOFF, changelog, baseline final counts | docs | CI green; finding ids identical across two builds | - |

Order: T0, T1, T2, T3, then T4 (measured on its own), T5, T6, T7, T8, T9 (waits for the go), T10, T11, T12.

## Boundaries

- No change under `pipeline/`, `data/`, `frontend/`, `AGENTS.md`. No write path to production. Production's findings
  ledger stays the one that drives sign-off.
- No fund-specific logic in SQL. What differs per fund is dated rule data in the wrapper copy.
- A rule may decide which rows belong to a block. It may never change an amount.
- Nothing is corrected from a total. A block that does not tie is a finding; the difference is never plugged.
- The filer's own arithmetic error is a disposition (`as_filed`, with the page cited), not a fix.
- One dbt at a time; full build before each commit; ceilings at measured values.

## Questions for the owner

1. **A block with no membership** (26 to 42 blocks in three funds until a layout rule covers them). Recommendation: one
   finding per fund and layout ("layout not described"), not one per block, so the ledger is not flooded.
2. **Finding identity when a quarter is re-filed.** Recommendation: the same finding if fund, period and block are the
   same; the decision reopens only if the numbers changed.
3. **T9, the paid agent run.** Model and ceiling. Recommendation: Sonnet, ceiling 10 USD, seeded errors first.
4. **T11, production on the blocks.** It is extra to the slice's goal and it is the one task that says something about
   the published site today. Recommendation: keep it, last.
5. **T4 may move published names or classes.** Recommendation: accept only moves that are listed and explained; if
   more than about 600 positions move, stop and bring the list to the owner.

## What this slice does not do

- Class for the two funds that print no class subtotal on the schedule stays untested by any total.
- The computed all-in rate (base rate plus spread) is a later piece of work.
- Withholding a published metric on low coverage, and a refusal state on the public site, are publishing decisions.

## Owner answers (2026-11-30)

The owner approved the recommendation on all five questions and asked what T4 and T11 touch. Recorded answers:

1. A block with no membership: one finding per fund and layout ("layout not described"), not one per block.
2. A re-filed quarter: the same finding if fund, period and block match; its decision reopens only if the numbers
   changed.
3. T9: Sonnet, ceiling 10 USD, run on the seeded errors of T7 first. The paid run still waits for the owner's go.
4. T11: kept, last. Read-only: production's holdings are read through the existing comparison bridge; nothing is
   written to production. It localises where production's numbers fail to tie.
5. T4: accept only moves that are listed and explained; if more than about 600 positions move, stop and bring the list
   to the owner. "Published" here means the warehouse's own published rows, not the website.

Clarified with the owner: nothing in this slice writes to production or changes the website.
