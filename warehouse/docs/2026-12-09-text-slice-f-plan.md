# Text slice F (footnotes: position status from footnote markers): plan, for owner review

Drafted 2026-12-09 with the owner in the live session. Not approved as a whole; the owner's answers so far are in
"Owner decisions already made". Nothing is built. Branch `warehouse-slice-f` off `dev` (owner, 2026-12-09).

## What the slice is for

A filer states several facts about a position only in a footnote: that the loan is on non-accrual, that the asset is
non-qualifying, that the security is restricted, that interest is paid in kind, that a commitment is unfunded. Production
carries one of them (non-accrual), from the footnote text linked to the position's tagged values, and its status is only
ever `nonaccrual` or `unknown`. This slice reads the footnotes of every published position and gives each position its
statuses, with the source and a grade, in a form that takes a new status without new code.

## What was measured before this plan (2026-12-09, build of `warehouse-slice-i` 75760969; query `scripts/text/q_f0_0_footnote_keywords.sql`)

Distinct footnote texts over all quarters, and how many mention each status by a KEYWORD (a rough count: a footnote
reworded each quarter counts once per wording; a keyword is not a reading).

| Fund | Filings | Footnotes per filing | Distinct texts | Non-accrual | Restricted | Qualifying | PIK | Unfunded | None of the five |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ares | 16 | 23 | 122 | 17 | 0 | 19 | 0 | 3 | 83 |
| BCRED | 16 | 36 | 226 | 15 | 8 | 20 | 0 | 5 | 178 |
| Blue Owl | 14 | 78 | 340 | 16 | 18 | 16 | 8 | 8 | 274 |
| Apollo | 14 | 112 | 562 | 11 | 10 | 29 | 0 | 58 | 454 |
| HPS | 14 | 46 | 315 | 15 | 7 | 17 | 5 | 1 | 270 |

- 70 to 80 pct of footnote texts match none of the five keywords. What they are is not known (task F0).
- Tagged values linked to a footnote: Ares 39,386, BCRED 34,412, Blue Owl 13,094, Apollo 94,596, HPS 12,409
  (`stg_filed_fact_footnote`).
- Production (`fact_observation`, published rows): 812 rows `nonaccrual` (Ares 314, BCRED 148, Blue Owl 69, Apollo 110,
  HPS 171), all by footnote, none by dimension; every other row `unknown`.

## Owner decisions already made (2026-12-09)

1. More than five statuses are expected. The design must take a new status without new code.
2. The classifier is tested first: Jev against Sonnet and Haiku, all five statuses, a 50-item pilot before the full test.
   Jev calls are paid: the call count is shown to the owner and nothing is sent before the go.
3. A reference set for the position-to-footnote link is made by a Sonnet subagent, as part of task F1, on the five
   conditions below.
4. New branch `warehouse-slice-f`.

## How the five statuses differ (general knowledge of BDC filings; NOT yet checked on these five funds; task F0 checks it)

| Status | Scope | Value | Changes over time | Possible independent check | Overlaps with |
|---|---|---|---|---|---|
| Non-accrual | one position | yes/no | often; the change is the signal | the fund's stated non-accrual total | production's flag, credit stress |
| Non-qualifying | one position | yes/no | rarely | the footnote usually states the pct of total assets | nothing |
| Restricted | often the whole schedule by default, exceptions marked | yes/no | rarely | some funds state a total | nothing |
| PIK | one position | yes/no, sometimes a rate | slowly | the rate legs already read | `pik_current_status`, `pik_terms_flag` |
| Unfunded | one position | an amount | every quarter | the fund's stated unfunded commitments total | commitment tables, totals |

So a status carries a scope, a value type and a check of its own. These are attributes of the status list, not code.

## Design: three layers

1. **Position-to-footnote link** (called the bridge in the session). One row per position and footnote, from two routes
   the filer writes separately: the marker printed on the position's row, and the link from the position's tagged values
   (`stg_filed_fact_footnote`). Columns: found by marker, found by tag link. It holds no status and no meaning, so a new
   status never changes it. Grade: `checked` where both routes name the footnote, `untested` where one does.
2. **Classification.** A status list held as data (a seed): code, scope (position, schedule default), value type (flag,
   amount, rate), the check that applies, whether the marts publish it. A new rule kind maps a footnote text of a fund to
   zero or more statuses, dated, the pattern of `industry_heading`. A footnote may be ruled `no_status` (a valuation or
   rate note), so every footnote is accounted for: classified, `no_status`, or listed as unclassified under a ceiling.
3. **Position status.** One row per position and status: value, source footnote, route, grade. The marts pivot the
   published statuses into columns.

Adding a status: one row in the status list and rules for it. Layers 1 and 3 do not change. Task F6 proves this.

## Tasks, in order

| # | Task | Output |
|---|---|---|
| F0 | Measurements, no model. Every distinct footnote text per fund grouped by wording; what the "none of the five" group holds; per fund, how many positions have both routes; whether each fund states a non-accrual total, a non-qualifying pct and an unfunded total, and where | Inventory sheet for the owner; the status list proposed from what is printed; queries filed |
| FM | Model test (below): 50-item pilot, then the full test on the owner's go | Recommendation on Jev, Sonnet, Haiku for writing and for checking the classification rules |
| F1 | The link, both routes; the reference set (below) | Counts per fund and quarter: both, marker only, tag only; precision, recall and F1 against the reference set |
| F2 | The status list and the rule kind; rules for non-accrual, written by the model FM recommends | Owner sheet: each footnote text and its proposed status |
| F3 | Non-accrual per position, three-way: `nonaccrual`, `accruing` (every footnote of the position read and none says non-accrual: an inference, labelled as one), `unknown` | Counts per fund and quarter |
| F4 | Check against the fund's stated non-accrual total, where F0 found one | Tie rate per fund; the grade comes from it |
| F5 | Against production's 812 rows and the existing non-accrual corrections as a test set | One cause per group of differences; not_yet_explained under a ceiling |
| F6 | Non-qualifying, with its pct-of-total-assets check, added through the status list and rules only | The extensibility test: no change to a layer 1 or 3 model |
| F7 | Marts, CI fixture cases, tests, records | Full build, baseline entry, hand-off |

Restricted, PIK and unfunded follow F7 as separate additions. PIK and unfunded need an owner decision on their overlaps
first (PIK: listed, kept out of the two existing PIK measures; unfunded: against the commitment tables).

## Checks on the link (task F1), strongest first

1. The two routes against each other, where a position has both. Limit: nothing to compare in a fund that tags no links
   (F0 measures the overlap per fund; a fund with almost none rests on checks 2 and 4, and the owner is told first).
2. Every marker resolves to a footnote of its schedule; every footnote is reached by a row or listed as unused.
3. A number stated in a footnote (a pct of total assets, a total) against the sum of the positions linked to it.
4. The reference set.

Not testable by any check: a marker the filer neither printed nor tagged; the same mistake in both routes.

## The reference set for the link (task F1; owner, 2026-12-09)

A Sonnet subagent reads rendered page rows and lists the footnote markers on each. Conditions:

1. Blind: it sees the page rows, never the link's output.
2. Sample: random rows per fund and quarter, about 40 per fund, 200 in all, rows with no marker included (else precision
   is untested). A second stratum of about 50 rows from positions production or a keyword suggests are non-accrual,
   scored separately (non-accrual is 1 to 2 pct of positions; a random 200 holds two or three).
3. Run twice. A row whose two runs differ is not in the set: it goes to adjudication.
4. The owner reads every disagreement between the subagent and the link, and a random 20 to 30 of the rows where they
   agree (errors the two share never surface otherwise).
5. It is a reference set, not gold, until the owner has read that slice.

Unit: one (position, marker) pair. Reported: precision, recall, F1 per fund and stratum. On 200 rows a score of 95 pct
means roughly 91 to 97 pct: enough to tell "works" from "broken", not to rank two good parsers.

## The model test (task FM; owner decision 19-T5 is still open)

Earlier results: Jev with rich context 126 of 144 (2026-11-19); Sonnet 139 and 140, Haiku 138 and 140 of 144, Haiku no
cheaper (2026-11-26). Jev was never tested as a yes/no check, the role where its numeric score matters most.

- Items: distinct footnote texts spread over the five funds and the keyword groups, the "none of the five" group included.
  Pilot 50, full test about 200.
- Question: one yes/no per status and item ("does this footnote say the position is on non-accrual?"), five statuses.
- Runs: Sonnet and Haiku each twice, options reversed (`scripts/text/agent_stability/run_api.py`); Jev twice (runner of
  `scratch/2026-11-19_jev_text/`); Jev as a check on Sonnet's answer.
- Measures: accuracy; false yes on non-accrual separately (the costly error); answers that change between runs; for Jev,
  the accepted share and the false accepts at each score threshold; cost and time per item.
- Answer key: all runs blind; every disagreement goes to the owner; the owner also reads a random 30 of the unanimous
  items. NOT a subagent's labels: a key made by Sonnet or Opus would lean toward Sonnet and Haiku and against Jev.
  A subagent may draft a reason per disagreement; its draft is not the verdict.
- Calls: pilot 50 items x 5 statuses x 2 = 500 per model, plus the check run. Shown to the owner before anything is sent.

## Success

- Every footnote is classified, ruled `no_status`, or listed under a ceiling. No marker is dropped silently.
- Non-accrual ties to the fund's own total, for the funds that state one.
- F6 adds a status with no change to a layer 1 or 3 model.
- A footnote wording not seen before shows as unclassified, not misread.

## Limits

- Where a fund states no total, only a hand-read sample tests its statuses.
- `accruing` is an inference from the absence of a non-accrual footnote.
- All clear is not all correct: a filer who marks the wrong position is read faithfully.

## After the pilot (2026-12-09)

Account: `baseline_text_footnote_model_pilot_2026-12-09.md`. Owner in the session: the seven disagreements ruled
(`fm_pilot_rulings.csv`); 61 unanimous answers read, none changed; non-qualifying is "somewhat useless for analysis" but stays as
a status (a large share of footnotes; it is the extensibility test of F6, low priority otherwise).

Changes to this plan that follow, for the owner to confirm:
- The classification asks two things of a footnote: the status (Q1, per status) and what the footnote applies to (Q2: marked
  investments, whole schedule with exceptions, a table, an explanation, the fund itself). The status list's "scope" attribute
  becomes a property of the FOOTNOTE, read by Q2, not of the status.
- Layer 3 applies a status by scope: to the marked positions; to every position of the schedule or class except the named ones;
  from the table's rows. The second and third need their own tasks after F3 (not planned in detail yet).
- Candidate sixth status: non-income-producing.
- Full test: about 200 items, Q1 and Q2, the drafts in the baseline. Calls and caps are shown to the owner first.

## After the full test (2026-12-10); write-up to follow in a baseline

Owner rulings in the session:
- The six status questions the runs did not agree on: `fm_full_rulings.csv`.
- A contractual lock-up ("subject to contractual restrictions on sales") is NOT a restricted security, across the board. One
  unanimous yes is therefore a shared error of both models (`G12554-edbb063b`); a lock-up is a candidate status of its own.
- Partial non-accrual is ignored: a position any part of which is on non-accrual is on non-accrual (the company is likely in
  trouble as a whole). No amount is carried.
- Question 2 (what a footnote applies to) is not asked of a model: the four runs agreed on 112 of 186. Scope comes from where
  the marker is printed (position row, schedule title, column header, section heading, total row, not in the schedule), by a
  global default with dated per-filer rules where the default fails; the first per-filer rule is the marker location. Named
  exceptions and a footnote's own table stay with the text.

Measured 2026-12-10: of 4,479 footnotes in the five funds' filings, 1,672 (37 pct) are linked by tag to a published position
(Ares 173 of 392, BCRED 293 of 582, Blue Owl 393 of 1,175, Apollo 474 of 1,690, HPS 339 of 640). The model test sampled from all
footnotes. The slice classifies only footnotes that reach a position by either route; the rest are listed as not in the
schedule and no model is called on them.

Design points settled before any build, so that a rule made in one quarter is checked in the next without new logic:
- A rule is keyed on something that survives a quarter: the wording family of the footnote text, never the footnote's number
  (numbers are reassigned every filing) and never a row.
- The family key is a frozen, tested function. It must err toward splitting: two families with one answer cost a duplicate
  rule; two meanings merged into one family would be a silent error.
- Every rule is dated (valid_from, valid_to) and records the filings it was written from and its holdout.
- Every rule kind has a check that runs on every build, of two sorts: it stopped applying (visible: a marker that resolves to
  no footnote, a wording family with no rule, a rule that matched nothing) and it applies but is wrong (needs second
  evidence: page route against tag route, reach on the page against reach by tag, a total the filer states, a change in the
  count of flagged positions against the prior quarter).
- A status's grade is the weaker of its link's grade and its classification's grade.

## After F0 (2026-12-10)

Write-ups: `baseline_text_footnote_model_full_2026-12-10.md` (full model test, scored against the rulings) and
`baseline_text_footnote_f0_2026-12-10.md` (marker locations, wording families). What changes in the plan:

- Blue Owl and HPS print markers at the end of the company cell; Ares, BCRED and Apollo in a column of their own. Ares also
  marks the issuer in the company cell. Column headers carry markers in every fund.
- New task before F1: the printed number of a footnote is not stored anywhere. Recommended: capture it in the filed parser
  (a parser change and a filed-layer reload), not infer it from the tags. Owner to decide.
- 536 wording families, 298 linked to a position, zero to five new linked families per fund per quarter. Classification is per
  family; the owner can read every yes.
- F2: strip a leading printed marker before freezing the family function.

## Owner decisions, 2026-12-10 (after F0)

- Classifier: Sonnet for status, run twice with the options reversed; Jev as an optional second opinion.
- Printed page capture is required. New task F0b, before F1: the filed parser captures the printed footnote list (printed
  number, text, the schedule it belongs to) so that a marker on a row resolves to a footnote without the tags. The plan
  assumed this existed (design layer 1, link check 2) and had no task for it. Not yet sized.

## After F0b (2026-12-10)

Built: parser version 4 (`text_block`, five columns on `footnote`); results in `baseline_text_footnote_f0_2026-12-10.md`
sections 4 and 5. The printed number is found for 4,454 of 4,479 tagged footnotes; where a marker is printed on a row the tag
route agrees in all but 46 of 12,640 pairs (latest filings). Stated totals: non-accrual for Ares, Apollo, HPS; non-qualifying
for all but Apollo.

Done 2026-12-10 on the owner's go: the shared filed layer is version 4. F1 reads the footnote number and the schedule in
dbt, with a per-filer rule for where the number sits.

## After F1 (2026-12-10)

Built: `int_footnote_printed`, `int_footnote_mark`, `int_position_footnote`; account in
`baseline_text_footnote_link_f1_2026-12-10.md`. All but 6 of 161,503 markers resolve to one footnote; where a marker points
at a tagged footnote the tags agree in 98.3 pct of pairs; the reference set (200 rows, two Sonnet readers) found no
difference in 517 pairs. No per-filer rule was needed: the rules for the number, the list and the marker place are global.

Carried into F2: a model of where each footnote's number is printed other than on rows (column header, title), for scope;
the about 2,100 unexplained one-route pairs; Ares issuer-level markers, which no second route tests.

## F1 closed; F2 as it now stands (2026-12-10)

F1's three open items are done (baseline, "Closing work"): every one-route link has a cause under a ceiling;
`int_footnote_placement` says where each footnote's number is printed; Ares prints issuer notes and position notes in
separate places.

F2 tasks, each with its output:

| # | Task | Output |
|---|---|---|
| F2a | Freeze the wording-family function (strip a leading printed number; amounts in words and percentages still split) with tests that it errs toward splitting | Function, tests, family count per fund before and after |
| F2b | The status list as a seed | Seed and its tests |
| F2c | Per wording family, drafted by Sonnet twice (options reversed): the status (non-accrual first), and whether the note is about the issuer or about one position | Owner sheet: family, example, proposed status, proposed issuer/position, the two answers where they differ |
| F2d | Scope per footnote from `int_footnote_placement`: position rows, section under a heading, whole schedule (name-column header), explanation (other column header). Named exceptions in a schedule-wide note stay with the text | Model, and the list of schedule-wide and section notes for the owner |
| F2e | The rule kind in the wrappers (family to status, dated), loader and generator, as `industry_heading` is done | Rules loaded; unclassified families under a ceiling |
| F2f | The 53 footnotes tagged to a position and printed nowhere in the schedule | One cause per group |

An issuer-row marker is carried to the positions under the issuer only where F2c rules the family "about the issuer".

## After F2 (2026-12-10)

Built: F2a to F2f; account in `baseline_text_footnote_rules_f2_2026-12-10.md`. 311 draft rules (none read by a person), five
families open for the owner, sheet `docs/f2_family_sheet.csv`. Before F3 the owner reads the sheet rows marked `to_read`
(87 of 316: every family with a yes, a disagreement or an undecided "about"), at least the eight non-accrual families.
F3 conditions carried from F2: use `about` before an issuer-row marker gives a status; leave out links whose cause is
`footnote_of_another_list`; whole-schedule and section statuses are separate tasks.

## Slice F finished (2026-12-10)

F3 to F7 built; account `baseline_text_footnote_status_f3_f7_2026-12-10.md`; open items for a person in
`slice_f_owner_review.md`; state and the new-quarter procedure in `HANDOFF.md`. Against the plan's "Success":

- Every footnote that needs a rule is classified or ruled no status; none unclassified. No marker is dropped silently
  (6 unresolved, one filing, under a ceiling). MET.
- Non-accrual ties to the fund's own total for the funds that state one in prose: Ares 34 of 34 comparisons, HPS 13 of 15
  with the other two within 0.03 points, Apollo 22 of 24. MET for three funds; BCRED and Blue Owl state none in prose.
- F6 added a status with no change to a link or status model. MET (and again with `issuer_commitment`).
- A wording not seen before shows as unclassified, not misread. MET by test (`int_footnote_unclassified_fund_ceiling`).

Not done from the plan: restricted, PIK and unfunded "follow F7 as separate additions". Restricted and unfunded are computed
by the same model without a check of their own; PIK has no footnote. Schedule-wide and section scope are not applied.
