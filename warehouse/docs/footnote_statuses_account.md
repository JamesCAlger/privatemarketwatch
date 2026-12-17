# Footnote statuses slice: account (2026-12-17)

Branch `warehouse-footnote-statuses`, built on `dev`. Spec: `2026-12-17-footnote-statuses-spec.md`. Plan: `2026-12-17-footnote-statuses-plan.md`.
Five v0.5 funds, 77 filings. The full build before the PR #40 fix: `PASS=2749 WARN=2 ERROR=0`, 1,785 seconds. The two warnings are the known
block layout counts (`baseline_int_block_no_membership`, `baseline_int_block_layout_not_described`). `warehouse/pytests`: 796 passed.
Agents read the filings, not a person. A passing build shows the models agree with each other, not that the data is right.

## 1. The field

`commitment_status`: one value per published position, in `int_observation_field`, `int_observation` and `wh_fact_observation`.
The production-sourced marts and the public site do not change. It is a category of the row, not a measure of how much is drawn.

| Value | What the filing shows (as corrected after the final review) |
|---|---|
| `undrawn` | Nothing is drawn on this row: the footnote says so (Ares), or the row sits under a commitments heading (Blue Owl). Fair value not above zero |
| `partly_drawn` | The row carries an unfunded marker and shows cost and fair value above zero. It does NOT say the row holds the undrawn part |
| `unclear` | The row carries an unfunded marker and the filing does not show how much |
| blank | No marker. This does NOT mean fully drawn |

The first wording said `partly_drawn` rows hold both parts. That is true only at HPS. At BCRED, Blue Owl and Apollo the row prints the
drawn part and the undrawn part is in the fund's commitments table. No value changed, only the wording. Rule 3 is an inference:
an undrawn line has no positive cost. A negative value is not read as undrawn.

## 2. Positions per value and fund (final build)

| Fund | Marked | undrawn | partly_drawn | unclear |
|---|---:|---:|---:|---:|
| Ares | 438 | 436 | 0 | 2 |
| BCRED | 3,801 | 0 | 3,801 | 0 |
| Blue Owl | 2,215 | 2,271 | 1,421 | 794 |
| Apollo | 2,694 | 0 | 1,312 | 1,382 |
| HPS | 2,338 | 0 | 857 | 1,481 |
| Total | 11,486 | 2,707 | 7,391 | 3,659 |

Blue Owl's 2,271 `undrawn` rows are extra: all under a commitments heading, none carries a marker (fair value sums to -129.1m).
With a value: 13,757 positions; blank: 50,027; `int_observation` has 63,784 rows.

## 3. The Ares check repair

434 undrawn Ares revolvers failed K1 (debt carries debt terms) and N6. Owner ruling: read the marker from the printed page. The new page-layer
model `int_undrawn_note_line` finds rows whose own printed marker leads to a note that says nothing was drawn. `int_commitment_line` takes
them as a second kind of evidence. The pass condition is unchanged: the row fails on its own rule, fair value is not above zero, the filing marks it.

| Check | Failing rows before | After |
|---|---:|---:|
| K1, Ares | 442 | 8 |
| N6, Ares | 448 | 14 |

No finding closed: the remaining rows keep every K1 and N6 finding open (410 ids before the repair, the same 410 after). A marked row with a
positive fair value, or an unmarked one, still fails (unit cases).

## 4. The check against the fund's commitments table

Every one of the 77 filings prints a table with the company in the first column. `int_commitment_company` reads the company names only
(15,802 rows; three header layouts; a company needs a letter in its key; total, less and bracketed rows are dropped).
`int_commitment_table_detail` compares marked positions with it.

| Group | Positions | Result |
|---|---:|---|
| `marked_not_in_table` | 76 (Ares 2, BCRED 24, Blue Owl 21, Apollo 27, HPS 2) | Enters the ledger: 26 findings (one per fund, report date and group: Ares 2, BCRED 13, Blue Owl 3, Apollo 7, HPS 1) |
| `undrawn_note_positive_value` | 2 (Ares) | Enters the ledger: 2 findings |
| `in_table_not_marked` | 481 positions, 280 company-filings | Stays a listing, outside the ledger |

The ledger went from 410 to 438 findings: 28 added, none removed, no id changed. Both kinds are `disposable_citation`. Of the 76 positions,
61 are `partly_drawn`, 14 `unclear`, 1 `undrawn`.

PR #40 review found that Apollo lists CI in accession 0001193125-26-449955, table 65, row 1940. Removing the minimum key
length recovered that row and cleared four positions in one September 2026 finding. Earlier CI matches remain unresolved.
The targeted rebuild passed all 55 steps. The status and basis hash across 63,784 positions was unchanged.

Why the third group stays a listing (owner ruling): 213 of its 280 company-filings are explained and are not a disagreement.

| Cause (company-filings) | Count |
|---|---:|
| The unfunded line is a schedule row with no published position (Apollo 164, Ares 1) | 165 |
| Positive unfunded amount in a loan table, no marker found on the company's rows | 67 |
| The table shows no unfunded amount (fully drawn) | 40 |
| Equity commitments table (Ares) | 8 |

Run the listing: `.venv\Scripts\python.exe scripts\slice5\run_sql_db.py target\warehouse.duckdb scripts\footnote_statuses\q_listing_in_table_not_marked.sql`
(expect 481 and 280). Blue Owl's 2,271 heading rows count as marks and all their companies are in the table, so that side agrees with them
by design; without them Blue Owl's third group would be 2,145 positions, not 13.

## 5. How names are compared, and the risk

A position counts as listed when its company key equals a table key, or the two are equal after a loose key: a leading "the" dropped, then
these words at the END of the name, repeatedly (inc, incorporated, llc, ltd, limited, corp, corporation, lp, l p, plc, s a r l, s r l, sarl,
sas), then spaces. The loose key is for this comparison only, never for identity. Risk: it can join two legal forms of one name (13 pairs
measured; one is L.P. against LLC at Ares). That can hide a disagreement and cannot create one. A name spelled another way (a former name in
"fka", a bracket that carries a word) reads as a disagreement. Before the PR #40 fix, an agent read 17 of the 29 company-filings with no trace of the company: about 20 of
them look like a marker with no table row, the rest equity or JV commitments, renames and Apollo's "CI" (unresolved). Approximate.

## 6. Owner rulings, 2026-12-17

1. Unfunded becomes one published field with three values, checked against the commitments table. PIK: nothing for the five funds
   (kept in `before_widening.md`). Restricted: skipped entirely, BCRED's schedule-wide note not applied. Issuer commitment (Ares): checks only.
2. Blue Owl's separate commitment lines count as `undrawn`.
3. Ares check repaired by reading the marker from the printed page.
4. Task 4 checkpoint: `marked_not_in_table` enters the ledger with the end-of-name variant; `in_table_not_marked` stays a listing;
   `undrawn_note_positive_value` enters.
5. H5 and H6 of `slice_f_owner_review.md` stay open for slice 7.

## 7. Controller rulings (agent, not the owner)

- `int_position_commitment_status` is registered in the two exact reader sets of `test_text_models_no_production.py` (with dated reasons), and
  checked by `_observation_problems`. FORBIDDEN is untouched.
- It reads `int_position_heading` with the heading pattern, not `int_commitment_line` (published data is not built from a check model).
- `int_commitment_table_detail` takes status, cik and date from `int_observation`.
- A company key needs a letter (32 Ares amount rows were read as companies).
- The listing left the model and seed for a kept query (tests require every detail row to be covered by a finding).
- `is_stated` stays out of the long table; the reason column implies it.
- Order and boundary cases of the status rules are in `tests/commitment_status_cases.sql` (c1 to c11), not in a second unit test.
- `marts_columns.md` documents production marts only and does not get the column.

## 8. Not run

Second full build; production's test suite; `scripts/diff_outputs.py --semantic` (nothing under `pipeline/` or `data/` changed); any paid model
call; any SEC download. No page was read by a person. 17 positions were read on filings by an agent in the final review.

## 9. Limits

- Blank does not mean fully drawn. A row the filer forgot to mark stays blank.
- `partly_drawn` is inferred from cost and fair value, not stated by the filer. A leftover marker on a loan now fully drawn reads as
  `partly_drawn`. 61 `partly_drawn` positions belong to a company missing from the table; whether a loan is still partly drawn cannot be
  measured per loan until the amounts are read.
- The check is by company, not by loan. A listed company shows a commitment exists, not that this row carries it.
- Blue Owl prints many facilities as two rows (drawn and undrawn).
- What principal means differs by fund. Median cost over principal on `partly_drawn` rows: BCRED 0.983, Blue Owl 0.987, Apollo 0.963,
  HPS 0.376. At HPS principal is the whole commitment; at BCRED and Blue Owl it is the drawn amount. At Apollo 217 of 1,312 rows are below
  0.8, cause not confirmed. So fair value over principal is not a price at HPS.
- Agents, not a person, read the filings; the 2,271 heading rows rest on the filer's own heading and agree with the table every time, so they add no independent evidence.

## 10. Later

The unfunded amount per loan, ties to the stated totals, and a per-fund label for what principal means: `2026-12-11-slices-6-7-spec.md`
section 1.1, item 4b. New funds: `before_widening.md` items 12 and 13. New quarter's wording: `HANDOFF.md`.
