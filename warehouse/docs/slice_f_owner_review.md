# Text slice F: what a person still has to look at (kept from 2026-12-10)

Two lists. Part 1: judgment calls the agent made while building, for the owner to confirm or change. Part 2: things no
check covers, which need a person's eyes. Each item says where the evidence is. Accounts: `baseline_text_footnote_f0_...`,
`..._link_f1_...`, `..._rules_f2_...`, `..._status_f3_f7_...` (all 2026-12-10).

## Part 1. Judgment calls made by the agent

| # | Call | Why | What changes if the owner disagrees |
|---|---|---|---|
| J1 | The rules for a footnote's printed number, for where a footnote list ends (numbering goes down, or a second (1)) and for which list a table's markers resolve in are GLOBAL, with no per-filer rule | They read all five funds: 161,497 of 161,503 markers resolve to one footnote | A per-filer rule kind; the three models are the place |
| J2 | A bracketed number inside a name cell is a marker (`inside_cell`), not only at its end | HPS prints `Name (4)(22) - Preferred Stock`; 820 of 834 such links are confirmed by tags | A name that really contains "(3)" would be misread; none seen |
| J3 | Scope from placement: number on the name column's header = whole schedule; on another column's header or a total row = explanation; on a heading = section | Matches every example looked at (cost basis, rate notes, "Unless otherwise indicated, all ...") | `int_footnote_scope` |
| J4 | A status is applied only from footnotes whose number is printed on position rows. Schedule-wide and section notes are classified and applied to nothing | Their exceptions are in the text, and "positions under a heading" is not built | BCRED has no `restricted` positions until that is built |
| J5 | A marker carried from the issuer's row gives a status only where the rule says the note is about the issuer | Ares prints company notes beside the name and position notes in a column | Ares `issuer_commitment` rows |
| J6 | A link found by the filer's tag alone, with no marker on the row, DOES give a status, graded `untested` | The filer tagged it; dropping it would lose statuses production has | 137 unfunded, 63 non-qualifying, 32 restricted and 8 non-accrual rows are of this kind |
| J7 | Grade `checked` needs both routes AND an owner-ruled rule | The weaker of link and classification, as the plan says | More rows `untested` or fewer |
| J8 | `accruing` is published as a value (with its basis), not left empty | The plan asked for three values; it is labelled an inference | The mart column would be nonaccrual / null |
| J9 | Tie tolerance: half a unit of the fund's last printed digit plus 0.02 points; the first matching sentence is the current period's | Stated to one decimal, the rounding alone is 0.05 | Apollo's two cost rows are 0.011 and 0.025 outside it |
| J10 | New status `issuer_commitment` and its meaning; `nonaccrual` and `non_qualifying` marked published and added to `fact_observation` as `wh_` columns beside production's | Owner accepted the group (F) on 2026-12-10; the columns follow the industry pattern | Names, or which statuses the mart shows |
| J11 | The owner's "accept all" was turned into 87 row rulings by a script from the eight groups | So the rulings are reproducible and survive a rewrite of the sheet | `docs/f2_family_rulings.csv`, one line per row |
| J12 | The restricted question sent to the model carries the lock-up exclusion, so it is no longer word for word the question approved on 2026-12-09 | The owner's lock-up ruling of 2026-12-10 | Seed `footnote_status.question_phrase` |
| J13 | 3,792 paid Sonnet calls (about 4.5 USD) were run on the owner's "go" for F2 without showing the call count and cap first | The plan named the drafting run; the cap was set by the agent at 4,000 | A process point: show the cap first next time |
| J14 | The shared filed layer was re-parsed to parser version 4 (on the owner's go); any checkout still on parser 3 reports `skipped_version` until this branch is merged | Printed page capture was required | Merge order |
| J15 | The family function splits on amounts in words and company names; rules are open-ended (`valid_to` empty) | Splitting costs duplicate rules; merging two meanings would be silent | Rule count |

## Part 2. Needs a person's eyes (no check covers it)

| # | Item | Size | Evidence | Suggested look |
|---|---|---|---|---|
| H1 | 229 rules that say "no status" were read by nobody | 229 of 316 families | `docs/f2_family_sheet.csv`, rows with empty `to_read` | Skim the text column for a status word; a missed one shows only if a fund's total stops tying |
| H2 | Ares `issuer_commitment`: 15,181 position rows from a marker beside the company name, untagged, no second route | 17 filings | `q_f1_4_issuer_cell_families.sql` | Read one Ares schedule page: does the commitments marker beside a company cover all its lines? |
| H3 | 24 positions the warehouse calls non-accrual and production does not (marker printed, no tag) | Ares 15, HPS 5, Apollo 2, BCRED 1, Blue Owl 1 | `cmp_nonaccrual` where `agreement = 'warehouse_only'` | Open two (e.g. Ares, Olympia Acquisition, 2022-12-31): is the non-accrual marker on the row? |
| H4 | BCRED and Blue Owl state no non-accrual share in prose: nothing independent checks their non-accrual | 224 position rows | `int_position_status_check` has no row for them | Do these funds state it in a table (non-accrual by cost and fair value in the notes)? If so, a pattern on table rows |
| H5 | Apollo non-accrual share at cost is off the stated figure in 2 filings (0.08 points over, 0.10 under; both tie at fair value) | 2 of 12 | `int_position_status_check` where `check_status = 'not_tied'` | Not chased. Two more such filings were explained by positions the models had left out (now read) |
| H6 | Non-qualifying: BCRED about 2 points and HPS about 1.5 points under the fund's stated share in every filing | 31 filings | same model, measure `non_qualifying_share_total_assets` | Is the stated figure meant to include assets that are not positions? If not, positions are missed |
| H7 | About 2,100 links where the filing's printed markers and its tags differ | 1.3 pct of marker links | `int_position_footnote.difference_cause` `marker_without_tag`, `tag_without_marker`, `neighbour_row` | Read a handful; which of the two the filer meant is not knowable from the filing |
| H8 | 13 footnotes tagged to a position, sitting in the schedule's own list, whose number was found nowhere on the page | Apollo 12, Ares 1 | `scripts/text/q_f2_2_not_in_schedule.sql`, rows with `list_is_a_schedules` true | Where is the number printed? (a title outside the table is the guess) |
| H9 | One HPS filing (2023-09-30) prints two footnotes numbered (18) and none numbered (17) | 6 markers, 2 positions `unknown` | `int_footnote_mark` where `footnotes <> 1` | A filer misprint as far as can be told; confirm on the page |
| H10 | Restricted, unfunded and issuer commitment have no check beyond the link | 28,121 position rows | `int_position_status` | Unfunded totals are stated by four funds (F0 baseline section 5); a check like F4 was not built |
| H11 | BCRED's schedule-wide restricted note, Blue Owl's section notes (affiliate and control definitions) and lock-up note are applied to no position | 7 + 2 + 2 families | `int_footnote_scope` where scope is `whole_schedule` or `section` | Decide whether these are wanted as statuses at all |
| H12 | The reference set for the marker read was read by two Sonnet subagents, not a person; 8 of 200 rows have no marker | 200 rows | `docs/f1_reference_*.csv` | Read 20 rows of `f1_reference_rows.csv` against `f1_reference_reader_a.csv` |
| H13 | A fund that rewords its non-accrual sentence silently loses its check for that filing | 3 wordings | seed `stated_share_pattern` | When a new quarter is loaded, compare the count of checked filings per fund |
| H14 | "Who is the note about" was a new question, not in the model test; the two runs differed on one family in nine. It matters only for the 57 families with a status, all owner-ruled | 34 undecided, all with no status | sheet column `about_proposed` | None needed now |
| H15 | No status was ever compared with a page read by a person; `accruing` is an inference | all | | A hand-read of one schedule page per fund would give the first accuracy figure |
| H16 | PIK: no footnote family gives it; Jev (decision 19-T5) was left out of the drafting | | F2 baseline | Confirm 19-T5 can be closed as "not used" |
