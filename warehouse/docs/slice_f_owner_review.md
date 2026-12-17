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
| H10 | CLOSED 2026-12-17, see Part 5. Restricted, unfunded and issuer commitment have no check beyond the link | 28,121 position rows | `int_position_status` | Unfunded totals are stated by four funds (F0 baseline section 5); a check like F4 was not built |
| H11 | CLOSED 2026-12-17 for restricted and lock-up notes, see Part 5. BCRED's schedule-wide restricted note, Blue Owl's section notes (affiliate and control definitions) and lock-up note are applied to no position | 7 + 2 + 2 families | `int_footnote_scope` where scope is `whole_schedule` or `section` | Decide whether these are wanted as statuses at all |
| H12 | The reference set for the marker read was read by two Sonnet subagents, not a person; 8 of 200 rows have no marker | 200 rows | `docs/f1_reference_*.csv` | Read 20 rows of `f1_reference_rows.csv` against `f1_reference_reader_a.csv` |
| H13 | A fund that rewords its non-accrual sentence silently loses its check for that filing | 3 wordings | seed `stated_share_pattern` | When a new quarter is loaded, compare the count of checked filings per fund |
| H14 | "Who is the note about" was a new question, not in the model test; the two runs differed on one family in nine. It matters only for the 57 families with a status, all owner-ruled | 34 undecided, all with no status | sheet column `about_proposed` | None needed now |
| H15 | No status was ever compared with a page read by a person; `accruing` is an inference | all | | A hand-read of one schedule page per fund would give the first accuracy figure |
| H16 | PIK part CLOSED 2026-12-17, 19-T5 part OPEN, see Part 5. PIK: no footnote family gives it; Jev (decision 19-T5) was left out of the drafting | | F2 baseline | Confirm 19-T5 can be closed as "not used" |

## Part 3. The agent's own reading of H1 to H16 (2026-12-10, at the owner's request)

A reading by a Claude model of the same evidence a person would open. It narrows what is left; it is not a person's read.

| # | What was read | What it shows | Left for a person |
|---|---|---|---|
| H1 | All 229 unread "no status" wordings: every one holding a status word (26), and the opening words of the other 203 | No missed status. The 26 are Apollo's currency note ("par amount represents funded commitments"), Ares's participating-interest note ("did not qualify as a true sale") and the BCRED and HPS general note whose lock-up sentence the owner ruled is not restricted. The other 203 are rate, Level 3, collateral, affiliate and control definitions, tax and "last out" notes | Nothing, unless affiliate, control or non-income-producing become statuses |
| H2 | Ares 2026-06-30: the companies whose row carries the commitments marker against the companies listed in the footnote's own table | 393 of 393 marked companies are in the table (36 companies are in the table with no marked position). So the marker means "this company is in the commitments table". It sits on every line of the company, including share classes and subordinated loans, so it is NOT a statement that each line is unfunded | Confirms `issuer_commitment` as a company-level status kept apart from `unfunded`. Nothing more |
| H3 | The printed row of each of the 24 positions only the warehouse calls non-accrual | The non-accrual footnote's number is printed on every row that could be read in full (for example BCRED WHCG Purchaser III `(4)(5)(10)(17)`, HPS Thrasio `(4)(11)(16)`, Apollo ACI Group `(4)(16)(33)`). The warehouse is right by the page; production misses them because the filer did not tag them | Nothing |
| H4 | BCRED and Blue Owl filings searched for any stated non-accrual figure, prose and table rows | Neither states a share. Both state COUNTS in recent filings, and they agree with the warehouse: BCRED 2026-06-30 "fifteen issuers (across twenty-five loans)", warehouse 25 loans (16 issuer names); Blue Owl "three / two / two of our portfolio companies" at 2026-03-31, 06-30, 09-30, warehouse 3, 2, 2. One exception, see H7: BCRED says sixteen loans at 2025-12-31, the warehouse has 17 | A count check could be built from these sentences (words, not digits) |
| H5 | Not read further | Two of the four Apollo filings were explained by positions the models had left out; two remain (one 0.08 over, one 0.10 under) | Open, small |
| H6 | The filer's own tags for the non-qualifying footnote, summed, against the stated share (2026-06-30) | The shortfall is NOT positions the warehouse missed: the fair value the filer itself tags to the footnote gives the same figure as the warehouse (BCRED 23.8 against 25.8 stated, HPS 20.5 against 22.1, Ares 24.1 against 24, Blue Owl 14.4 against 14.3). So BCRED's and HPS's stated figure includes something that is not a tagged position, or uses another total | Whether the gap matters to the owner; nothing to fix in the read |
| H7 | Twenty sample rows where marker and tag differ, and all eight non-accrual rows found by tag alone | Where the marker is printed and not tagged, the page supports the marker (negative fair values on rows marked unfunded, and so on). Where the tag exists and no marker is printed, the tag looks WRONG in the cases read: BCRED tags Unified Women's Healthcare (872 m, fair value equal to cost, markers `(4)(7)(9)`) and Navigator Acquiror (458 m) as non-accrual with no non-accrual marker on the row; HPS tags two funded loans as unfunded. BCRED's own count of sixteen non-accrual loans at 2025-12-31 is one less than the warehouse's 17, and Navigator is the tag-only one | DECISION (changes J6): a status found by tag alone, on a footnote that is marked on other rows, should probably NOT be given. Today it is given, graded `untested`: 8 non-accrual rows (among them BCRED positions of 872 m and 458 m), 137 unfunded, 63 non-qualifying, 32 restricted. Production has the same rows, because it reads tags |
| H8 | Where the number of each unplaced footnote is printed | Explained. They are general notes ("Unless otherwise indicated, all investments are non-controlled, non-affiliated") whose number sits in the marker cell of a total row ("Total Investments before Cash Equivalents ... (2)(6)(25)") or only in the other period's schedule. None gives a status | Nothing |
| H9 | The footnote list of HPS 2023-09-30 | NOT a filer misprint: a defect in the read, now fixed. Footnote (17) is tagged more than 400 characters into its paragraph, so its stored prefix had lost the number; the number is now also read from the start of the block. Footnote (18) is tagged twice with texts that differ by a full stop (one marker still counts as unresolved). Unresolved markers: 1, down from 6. The found footnote (17) ("the Company's non-controlled/affiliated investments were as follows:") has no rule yet | DECISION: rule that footnote (proposed: no status, as the other affiliate notes) |
| H10 | Not built | Unchanged | A check of unfunded against the stated commitments, if wanted |
| H11 | The texts | Unchanged: a decision, not a reading | Whether schedule-wide and section notes are wanted as statuses |
| H12 | 24 reference rows read against reader A, including all 8 rows with no marker | All 24 agree, and negative amounts such as `(115)` and `(189)` are correctly not markers | Nothing |
| H13 | Nothing to read | A process point for the next quarter | |
| H14 | Nothing to read | | |
| H15 | H2, H3, H7 and H12 above are the nearest thing to a page read so far, by a model | The marker route held up in every row read; the tag-only route did not | A person reading one page per fund would still be the first independent read |
| H16 | Nothing to read | | Close 19-T5 as "not used", if agreed |

## Part 4. Owner rulings of 2026-12-11 on Part 3

1. **J6 reversed (finding H7).** A status is no longer given from the filer's tag alone. A position gets a status only where
   its row prints the footnote's number. What that leaves out is listed in `int_position_status_tag_only`: 8 non-accrual, 63
   non-qualifying, 32 restricted and 137 unfunded position rows. The link itself stays in `int_position_footnote` with its
   cause. The funds' stated non-accrual shares tie exactly as before (69 of 73). Against production: 804 of its 812
   non-accrual positions are reproduced; the other 8 are these tag-only rows (`cmp_nonaccrual` cause `tag_without_marker`),
   which production still carries.
2. **HPS footnote (17) of 2023-09-30** ("the Company's non-controlled/affiliated investments were as follows:"): no status.
   Rule 317; nothing is unclassified.
3. **PR 36** to be merged into `dev` once CI is green.

Still open after this: H5 (two Apollo filings at cost), H6 (what BCRED's and HPS's stated non-qualifying share includes),
H10 (no check for unfunded, restricted, issuer commitment), H11 (schedule-wide and section notes), H13 (process), H15 (no
page read by a person), H16 (close 19-T5). The 8 tag-only non-accrual rows are a production data question as well: production
flags two large BCRED loans non-accrual that the page does not mark.

## Part 5. Closed by the footnote statuses slice (2026-12-17)

Account: `footnote_statuses_account.md`. Each item was read against what the slice did.

| # | Result | What the slice did |
|---|---|---|
| H10 | Closed | Unfunded: one published field `commitment_status`, checked against the fund's commitments table by company (29 findings enter the ledger; 481 positions stay a listing). Restricted: skipped by the owner, no check. Issuer commitment: used in checks and the listing only, never published. The check is by company, not by loan |
| H11 | Closed for restricted and lock-up notes | The owner skipped restricted entirely, so BCRED's schedule-wide note and the lock-up notes are applied to no position, by decision. Not decided: Blue Owl's affiliate and control definitions as statuses; nothing builds them and no ruling was asked |
| H16 | PIK part closed, 19-T5 open | PIK: nothing for the five funds, kept in `before_widening.md`. Whether Jev is used (19-T5) was not ruled in this slice, so it is not closed here |
| H5, H6 | Stay open | For slice 7, as the owner ruled 2026-12-17 (neither changes a status) |
