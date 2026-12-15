# Slice 6: the account

Closed 2026-12-15 on branch `warehouse-slice-6` (off `dev`). Local commits only. **Not pushed, no PR: the owner's
go-ahead is needed before anything goes to `dev`** (owner, 2026-12-15).

Goal of the slice: for the five v0.5 funds, every published value in one table, every doubt about a value a ledger
finding, and the ledger readable as a queue. Owner's scope reset, 2026-12-15: the ledger on the rules the warehouse
already has; rules it does not have go to a later rule-coverage slice.

Plan: `2026-12-11-slice-6-plan.md` (the "Owner rulings" sections govern). Spec: `2026-12-11-slices-6-7-spec.md`
(section 1.1 is the order of what comes next).

## The final build

One full build, 2026-12-15: `PASS=2711 WARN=2 ERROR=0 SKIP=0 TOTAL=2713`.

- `warehouse/pytests`: 786 passed.
- CI fixture build: passed on the last change before the full build (`PASS=2039 WARN=1 ERROR=0`; unit tests 210; finding
  ids identical across two builds). Not re-run after the full build; nothing changed in between.
- The two warnings are left on purpose (section 6).
- Not run: production's test suite, `scripts/diff_outputs.py --semantic` (nothing under `pipeline/` or `data/output`
  changed), any SEC download, any paid model call.

## 1. What exists now

| Thing | What it is | Where to read |
|---|---|---|
| `int_observation_field` | one row per published position and field: value, status, reason, rule id, correction id | `s2_s3_observation_built.md` |
| `int_observation` | one row per published position (63,784), plus the list of its unresolved fields | same |
| `wh_fact_observation` | the warehouse's own mart; nothing from production | same |
| Reading rules | maturity from the printed column; the spread chosen by the printed total; spread absent on a fixed PIK coupon; the page over the tag; rate absent where only the terms are printed | `s1_maturity_design.md`, `s4a_spread_rule_built.md`, `s6_checks_built.md`, `s4_s5_findings_built.md` |
| Owner-signed rules | R2a and R2b, in a seed bound to a hash and written only by a script that quotes the owner's instruction | `s9_s10_built.md` |
| Reasons | every unresolved value has exactly one reason from an ordered seed | `s4_s5_findings_built.md` |
| The ledger | 488 findings from 27 sources, each with a size | `s5_s6_ledger_entry_built.md`, `s7_s8_built.md` |
| The status file | `ledger_status.md`, generated, with a `--check` | `s9_s10_built.md` |
| Side observations | an append-only store; an observation is a finding only once confirmed | same |
| Open owner items | 139 items read from the earlier slices' documents | `s10a_owner_items.md` |

## 2. Numbers at the close

| | Start of slice (2026-12-11 build) | Close |
|---|---|---|
| Published positions | 63,784 | 63,784 |
| Positions with an unresolved field | 2,433 | 1,492 |
| Unresolved all-in rate | 1,896 | 1,105 |
| Unresolved spread | 2,428 | 389 |
| Published positions with a maturity | 7,800 | 53,387 |
| Ledger findings | 313 | 488 |
| Findings with a size | 0 | 488 |
| Data tests that warn | 149 | 2 |
| Values with no rule or correction named | not measured | 0 |
| Rows in `unexplained` | not applicable | 0 |
| Decisions recorded in the ledger | 0 | 0 |

Fair value per fund in the mart equals the model it is built from, difference 0 in all five funds
(`scripts/slice6/q_s2_fv_reconcile.sql`). That shows the table loses nothing. It does not show a value is right.

The 313 findings the ledger held at the start are all still there with the same ids. Seven findings created during the
slice closed again inside it, because a rule the owner approved resolved their rows.

## 3. The ledger at the close (`ledger_status.md`)

- 488 findings, all open. Next step the owner's: 29 (20 rules to sign, 9 observations to confirm). Next step an
  agent's: 459.
- By kind: fix-only 80, disposable 35, disposable with a page citation 31, owner 20, to confirm 9, and 313 from the ten
  older sources, which carry no kind yet.
- Out of the ledger on purpose until slice 8: about 12,050 loans that print a reference rate and a spread and no
  all-in rate.

## 4. What the owner decided in this slice

Signed: R2a (487 all-in rates), R2b (303 spreads). Deferred to slice 8: R3a. Not signed, in the ledger: R3b,
R2a_unsure_basis, R1a to R1d, R4.

Rules of the work, all recorded in the plan:
- No ledger rule reads production's values, ids or files. Comparing with production stays, as a comparison.
- A count is taken on the final value before a test becomes a finding.
- The page takes precedence over the tag where it is read from a schedule column by an accepted rule.
- A past-dated maturity is kept as printed.
- A heading that is not an industry stays one; commitment rows keep the industry borrowed from the issuer and say so;
  structured-finance and vehicle rows are not filled.
- Placeholder words are not values.
- Slice 6 is the ledger on the rules already built.
- Nothing goes to `dev` without the owner's go.

## 5. What was moved out, and to where (spec 1.1)

| To | What |
|---|---|
| A footnote slice, before slice 7 | unfunded, restricted and issuer-commitment statuses (read, unchecked); PIK from footnotes; items H5 and H6 |
| Slice 7 | the workflow; page samples for each "the filing gives no value" group; the agent side of the observations store; the test for which rules need a signature; rule amendments proposed by the orchestrator |
| Rule coverage, after slice 7's first pass | the cost subtotal check with principal as a rider; production rules matched by name only; a rule for floating-rate preferred |
| Slice 8 | the derived all-in rate; R3a; PIK terms and current status |
| Slice 9 | position identity and the warehouse's own issuer id; the lost-value guard; duplicates; the five `one_*` tests; the industry fill by issuer id |
| The final comparison | the 62 pinned comparison tests; the row-level cross-check of the two ledgers |
| Fund financials | seven rules that need fund-level figures |
| Before widening | the 40 heaviest nodes; incremental builds by filing |

## 6. Open at the close

For the owner:
1. **The go to push the branch and open the PR into `dev`.**
2. (Ruled 2026-12-15: keep the fair value order.) The order of the status file's queue. Sorted by fair value, the top is "concept set changed" findings sized at a
   whole fund. Proposed: sort by kind first, then fair value. Not done.
3. The guard on unsigned rules fails if a pending rule is closed by a "not signed" disposition while it still has
   candidates. Proposed: the guard accepts a recorded "not signed". Not done.
4. The ten older finding sources have no kind (fix-only or disposable): 313 findings.
5. Ten rows of one fund with no heading take an industry from another filing and are a finding; whether they should
   read as a fill. Proposed: leave as they are.
6. The bucket label "Vehicles and financing".
7. The 65 open or unclear items from earlier slices, in the status file under "waiting on the owner".

Known and left:
- Two block layout tests warn: their counts were above the recorded number before the slice started. Observation 9.
- 341 spreads wait for the reader to handle more print layouts. 37 floating-rate preferred positions need a new rule.
- 60 positions made by corrections have no page row.
- Eight of the new finding sources have no rows in the CI fixture, so CI's id-stability check proves nothing for them.
- The `cmp_*` comparison models read the value before the reading rules and signed rules, so they do not see them.
- `wh_fact_observation` has no column that says an industry is borrowed.

## 7. Limits

- A finding closed, or no finding at all, is not a value proven right. No check here sees a wrong value on the right
  row, a change in what a field means, or errors that offset each other.
- The facts the reasons test are what our own reader saw. If the reader misses a rate heading, "nothing printed" holds
  wrongly. No page was read by a person in this slice.
- The reason list was written against today's rows. `unexplained` at 0 is partly by construction; the test is a quarter
  the list has not seen.
- Most of the build was done by subagents under a written brief. I checked the counts that matter after each build and
  re-ran the pytests; I did not re-read every model or every one of the 152 test treatments.
- Counts are from one build of one day, five funds, 2022-09-30 to 2026-09-30.

## 8. After the close, same day (owner rulings)

- Point 2: the queue keeps its fair value order (a concept change is checked before fixes).
- Point 3: no change to the guard. Nothing is recorded "not signed"; the case is noted for the slice 7 spec.
- Point 4: done. Every finding has a kind (seed `finding_kind_older`, 35 groups); fix-only 107, citation 317, none blank.
  Three groups carry an open doubt for the first slice 7 run.
- Point 5: the rows stay an open finding. Cause found for nine of them: an issuer subtotal tagged with the industry closes the
  industry section early. Entered as a side observation; the fix is in the totals reader and is not built.
- Point 6: the label stays.
- For the slice 7 spec: a "fix location" attribute beside the kind (per-fund rule or shared code).
- Ledger: 489 findings (the observation). Still open: the go to push, the CI fixture rows for the eight sources with none,
  the 65 earlier items.

## 9. Five signature questions, same day (owner rulings)

- R1a: SIGNED (recorded by `ledger/record_signature.py`, the owner's words quoted). 34 principals emptied in two funds; cost
  unchanged. The two R1a pending findings closed: ledger 489 -> 487.
- R4: not signed; the owner asked for a page read. Read by the orchestrator from the parsed page cells, 12 rows of the latest
  filing (`scripts/slice6/q_r4_page_rows.sql`, `q_r4_numbers.sql`); no person read the filing. Two kinds of row sit under the
  heading: "Subordinated Notes" print a par (6,000 against cost 4,083, with a maturity and an estimated yield), and "Units" print
  an amount equal to cost (779 and 779). Over the 259: cost is under 95 pct of the principal on 208. R4 as written would empty real
  pars. Proposed, not built: narrow the rule to the "Units" rows.
- R3b: not signed now; decided with R3a in slice 8. The finding stays open.
- The umbrella question on unit counts stored as dollars: no separate ruling; answered through R1a to R1d.
- The seven unsure-basis keys with no rows: left unsigned, no finding.

## 10. Second full build, before the merge

One full build after the three changes made past the close (kinds, CI fixture rows, the R1a signature), 2026-12-15:
`PASS=2717 WARN=2 ERROR=0 SKIP=0 TOTAL=2719`. The two warnings are the same two block layout tests as at the close. Pytests 786;
CI fixture build passed on the fixture commit. Ledger 487 findings. The owner stopped further rulings on the backlog in this
session: the remaining items go to the review of global and per-filer rules (spec 1.1) and to slice 7.

## 11. Review fixes on PR 38 (a Codex agent, checked by the orchestrator)

- A disposition cannot close a fix-only or to-confirm finding: the writer refuses it, the state model reopens it, a test fails
  on it. So the kind is no longer display only, and a wrong kind matters more: the open doubts of section 8 stand.
- Only a proposal on the current numbers, made after the last deciding decision, sends a finding to the owner.
- The cross-filing industry finding's `seen` now holds the donor filing and the borrowed industry, so a disposition reopens when
  either changes.
- A side observation is confirmed only by a query that returns identified rows, not a count.
- Checks: pytests 796; selective build of the changed models and everything downstream PASS=46; CI fixture build passed. No
  third full build: the selection covers every model the change reaches.
