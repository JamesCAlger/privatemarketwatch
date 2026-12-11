# Text slice F tasks F3 to F7: position statuses, their checks, the mart columns (2026-12-10)

Built on `warehouse-slice-f` on the owner's instruction to finish the slice. Five v0.5 funds, every filing with positions
(2022-09-30 to 2026-09-30). The list of everything a person still has to look at is `docs/slice_f_owner_review.md`.

## What was built

| Task | What | Where |
|---|---|---|
| F3 | Every status a position gets from its footnotes; non-accrual three ways | `int_position_status`, `int_position_nonaccrual` |
| F4 | The share each fund states in prose, and the statuses against it | seed `stated_share_pattern`, `int_fund_stated_share`, `int_position_status_check` |
| F5 | The non-accrual read against production's | `cmp_nonaccrual` |
| F6 | Non-qualifying, with no new model: a seed row and rules were enough | rows of `int_position_status`; its check in `int_position_status_check` |
| F7 | Columns on the observation mart, fixture cases, tests | `fact_observation.wh_nonaccrual_*`, `wh_non_qualifying*`; `tests/ci_fixture_expected_footnotes.sql` |

How a status reaches a position (`int_position_status`): the position is linked to a footnote, the footnote's wording family
has a rule naming the status, and
- the footnote's number is printed on position rows (a schedule-wide or section note is not applied);
- the link is not the tag of another period's note;
- a marker carried from the issuer's row counts only where the rule says the note is about the issuer.

Grade: `checked` where a link was found by both routes and the rule is owner-ruled; else `untested`.

## F3: counts

(position, status) rows, all filings:

| Fund | Non-accrual | Non-qualifying | Restricted | Unfunded | Issuer commitment |
|---|---:|---:|---:|---:|---:|
| Ares | 364 | 3,188 | 0 | 451 | 15,181 |
| BCRED | 149 | 5,132 | 0 (schedule-wide note, not applied) | 3,875 | 0 |
| Blue Owl | 75 | 1,066 | 927 | 2,217 | 0 |
| Apollo | 130 | 1,976 | 172 | 2,733 | 0 |
| HPS | 176 | 1,880 | 218 | 2,347 | 0 |

- Graded `checked`: 860 of 894 non-accrual rows, 13,091 of 13,242 non-qualifying, 1,274 of 1,317 restricted, 11,387 of 11,623
  unfunded, 0 of 15,181 issuer commitment (Ares does not tag those notes; the marker is the only route).
- Non-accrual three ways, positions: nonaccrual 894; accruing 62,888 (61,517 where the schedule's list holds a non-accrual
  note the position does not carry, 1,371 where the list holds none); unknown 2 (one HPS filing with a misprinted number).
  `accruing` is an inference from the absence of a footnote, labelled as one.
- Positions: the 63,784 of `int_footnote_position`, which are the positions published as read and the 60 a correction makes
  published (Ares 10, Apollo 50; no fair-value fact, the page prints a dash). The second kind was added on the last day:
  the comparison with production showed 13 Apollo positions production flags non-accrual that the footnote models did not
  hold. The F1 and F2 accounts were written before this and count 63,724 positions; their link counts are slightly lower
  than today's for Ares and Apollo.

## F4: non-accrual against the fund's own stated share

Unit: one filing. The fund's sentence is found by a wording pattern; "tied" = within half a unit of the last printed digit
plus 0.02 points.

| Fund | Stated on | Filings with a sentence | Fair value: tied | Cost: tied |
|---|---|---:|---|---|
| Ares | total investments | 17 | 17 of 17 | 17 of 17 |
| Apollo | total investments | 12 | 12 of 12 | 10 of 12 (one 0.08 points over, one 0.10 under) |
| HPS | debt and income-producing investments, excluding joint ventures | 8 (fair value), 7 (cost) | 8 of 8 | 5 of 7, the other 2 within 0.031 points |
| BCRED | none found | 0 | | |
| Blue Owl | none found | 0 | | |

- This is the first check in the slice that does not come from reading the same footnotes twice: 69 of 73 (filing, measure)
  comparisons tie to the fund's own printed figure, and the four that do not are within 0.1 points.
- Apollo's two at cost are under a ceiling (`status_check_not_tied_max`), cause not established. They tie at fair value.
  The check found a real gap on the way: with the 50 Apollo positions a correction makes published left out, four filings
  did not tie; with them in, two.
- HPS's denominator is not the schedule total; its rows are labelled `other_denominator` where outside the tolerance.
- A tie says the flagged positions add up to the fund's figure. Two errors that offset would still tie.

## F5: against production

Production flags 812 positions non-accrual (to 2026-06-30). The warehouse flags every one of them: no position is
non-accrual in production and not in the warehouse. (Before the positions a correction makes published were read, 13 of
Apollo's were missing; that is how the gap was found.)

| Fund | Both | Warehouse only | Production only | Non-accrual in a quarter production has not built |
|---|---:|---:|---:|---:|
| Ares | 314 | 15 | 0 | 35 |
| BCRED | 148 | 1 | 0 | 0 |
| Blue Owl | 69 | 1 | 0 | 5 |
| Apollo | 110 | 2 | 0 | 18 |
| HPS | 171 | 5 | 0 | 0 |

- The 24 warehouse-only positions all have the cause `marker_without_tag`: the row prints the non-accrual footnote's number
  and the filer did not tag it; production reads tags only. In Ares's 17 filings the stated share ties with these 15
  included. Under a ceiling (`cmp_nonaccrual_max`).
- Agreement with production is consistency: both read the same footnotes. No non-accrual correction exists in production's
  correction stores for these funds, so there was no correction test set to run.

## F6: non-qualifying

Added with no model change: the status was already a seed row and 18 owner-ruled rules, and `int_position_status` carries it.

| Fund | Filings with a stated share | Within tolerance | Mean absolute difference, points | Note |
|---|---:|---:|---:|---|
| Ares | 16 | 8 | 0.5 | stated as a whole per cent |
| BCRED | 16 | 0 | 2.6 | computed is about 2 points under the stated figure in every filing |
| Blue Owl | 14 | 7 | 0.1 | |
| HPS | 15 | 0 | 2.2 | about 1.5 points under; one early filing with no published positions |
| Apollo | 0 | | | states no figure |

The fund's figure is "of total assets as calculated in accordance with regulatory requirements" and can include assets that
are not positions; the computed figure is fair value of flagged positions over total assets. So this is support, not a tie:
the right order of size in every filing, a steady shortfall for BCRED and HPS that is not explained.

## F7: mart, fixture, tests

- `fact_observation` gains `wh_nonaccrual_status`, `wh_nonaccrual_grade`, `wh_nonaccrual_accruing_basis`, `wh_non_qualifying`,
  `wh_non_qualifying_grade`: the warehouse's reading beside production's `nonaccrual_status`, never in its place. Restricted,
  unfunded and issuer commitment are in `int_position_status` only (seed `is_published` false).
- CI fixture: fund 1's second schedule now prints markers and a footnote list (one footnote found by both routes, by tag
  only, by a carried issuer marker; one found by its marker only; one printed without a tag), with two rules;
  `tests/ci_fixture_expected_footnotes.sql` states every expected row.
- Ceilings added, each set to the measured count: `status_check_not_tied_max`, `cmp_nonaccrual_max`.

## Checks run

Full dbt build PASS 2,209, WARN 147, ERROR 0; 725 pytests; CI fixture build passes.

## Limits

1. No status has been compared with a page read by a person. The strongest evidence is the tie to the fund's own non-accrual
   share, which exists for three funds.
2. BCRED and Blue Owl have no stated non-accrual share: their non-accrual rests on the two routes agreeing and on agreement
   with production, which reads the same tags.
3. Restricted, unfunded and issuer commitment have no check at all beyond the link's own.
4. Schedule-wide and section notes are classified and applied to nothing.
5. A fund that rewords its sentence stops matching the pattern and silently loses its check for that filing; nothing fails.
6. All clear is not all correct.

## Later the same day: the agent's reading of the open items

At the owner's request the agent read the evidence for each item of `slice_f_owner_review.md` (its Part 3). Two things
changed in the build:

- The number of a footnote is now also read from the start of its text block (`label_source` `block_start`), for a tag that
  starts more than 400 characters into its paragraph; and a number counts as resolved when the footnotes that carry it are one
  wording (a footnote tagged twice). Markers that resolve to one footnote: 161,670 of 161,671 (was 161,665). The "misprint"
  in HPS's 2023-09-30 filing was this defect in the read.
- The footnote found that way, HPS (17) of that filing, has no rule and is listed as unclassified under a ceiling of 1,
  waiting for the owner. Non-accrual three ways: nonaccrual 894, accruing 62,888, unknown 2.

And one finding that is a decision, not a fix: the statuses found by the filer's tag alone look wrong in the rows read
(Part 3, H7). They are still given, graded `untested`, until the owner rules.

## 2026-12-11: owner rulings applied

- A status needs the footnote's number printed on the position's row; the filer's tag alone gives none
  (`int_position_status_tag_only` lists the 240 position rows left out). Position rows now: non-accrual 886 (860 checked),
  non-qualifying 13,179, restricted 1,285, unfunded 11,486, issuer commitment 15,181. Non-accrual three ways: nonaccrual 886,
  accruing 62,896 (8 of them flagged `tag_only_nonaccrual`), unknown 2.
- Stated-share checks: unchanged, 69 of 73 tie.
- Against production: both 804, warehouse only 24 (marker without tag), production only 8 (tag without marker).
- HPS footnote (17) of 2023-09-30 ruled no status: 317 rules, 88 owner-ruled, nothing unclassified.
- This supersedes the figures above where they differ; the F5 sentence "the warehouse flags every one of them" no longer
  holds, by ruling: 8 are deliberately not flagged.
