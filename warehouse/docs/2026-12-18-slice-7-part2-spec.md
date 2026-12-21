# Slice 7, Part 2: gates, signature test, event log and the known-answer cases

Written 2026-12-18 from the owner's decisions in the design session of that day. It extends
`2026-12-17-slice-7-spec.md` (the main spec), which stays the authority for anything not restated here. Where the two
differ, this document is the later decision and section 11 lists the corrections to make in the main spec.

Status: sections 1 to 3 and 5 to 9 are agreed. **Section 4 has one open gap that must be discussed with the owner before
any hill-climbing starts** (section 4.8). Built (2026-12-20, branch `warehouse-slice-7-part2`): sections 1 to 3 (plan
`2026-12-18-slice-7-part2-plan.md`, account `slice7_part2_account.md`). Sections 4 and 5 are not built.

Marks: OWNER = decided by the owner on 2026-12-18. PROPOSED = the agent's proposal, not yet confirmed.

## 0. What Part 2 is

Part 2 builds, as plain code, everything the loop needs except the models. It makes no paid call, calls no model, clears
no finding and records no decision. Part 3 adds the investigating agent, the two judges, the routing, the batch runner and
the paid tests.

| # | Piece | Section |
|---|---|---|
| 1 | Carry-overs from Part 1 | 1 |
| 2 | Case folder, fix package, trial runner, gates | 2 |
| 3 | Signature test, event log, harness checks | 3 |
| 4 | Hill-climbing procedure (runner, change log, noise, keep-or-revert) | 4 |
| 5 | Review document and the 90 known-answer cases | 5 |

Order of building: 1, then 2 and 3, then 4 and 5. The owner's time is needed only in section 5 (confirming 30 cases).

## 1. Carry-overs from Part 1

From `slice7_part1_notes.md`, to be done first:

1. **Tie-break repair.** `check_draft_finding`, `int_concept_set_changed_detail` and an order in
   `int_text_proposal_verdict` choose by ties that differ between a one-fund and a full build. Make the choice
   deterministic so a one-fund build matches the same fund in the full build as far as the cross-fund models allow. If a
   finding id or a pinned count would change, stop and ask the owner.
2. **Judge rules keyed by check and outcome**, as main spec 7.3 says (Part 1 built them per check). A judges
   `fix_recorded` is limited by finding kind as the other dispositions are. Settle both before any seed line exists.
3. **A `removed` change in `build_test_change`.** Record the set of test ids per build so a failing test that is deleted
   no longer reads `stopped`.
4. Items 6 to 9 of the notes (pair-rule edge, conflict label on a non-position, industry display, the unnamed ceiling for
   `b2_rate_replacement_incomplete`).
5. **Stale corrections keep failing the build (OWNER).** `correction_outcome_max "rejected|expected_value_differs"` stays
   0. A new correction whose stated old value no longer matches fails the full build; it does not become a finding. The
   main spec's sentence to the contrary is corrected (section 11).

## 2. Case folder, fix package, trial runner and gates

### 2.1 The investigating agent's sandbox (OWNER: Claude Agent SDK with a case folder)

- The agent runs on the Claude Agent SDK, through production's runner (`scripts/sdk_loop/agents.py`), adapted.
- Plain code builds **one case folder per finding** holding copies of exactly what the agent needs: the finding (check,
  field, report date, summary), its rows from the fund's baseline build, the printed page text for those rows, their tags,
  and the form to fill in.
- The agent starts in that folder. Read and Grep are limited to it by a path hook. No Bash, Edit or Write outside the one
  output file. It never edits the repository.
- It can ask for more through one request tool, served by plain code from an allow-list: the fund's own filings, and the
  fund's rows in the baseline build.
- Consequence: the agent cannot read past run records, the test answers, the gates or the tests.
- Limit: this is a guard, not an operating-system sandbox. Safety rests on the hook and on Bash being off. A test must
  show that a read outside the folder is refused.

### 2.2 One agent, one context (OWNER)

Investigating and writing the fix are one agent in one session. Production split them and the fixing agent had to find
again what the assessor had found. Nothing is handed to a second agent.

### 2.3 The fix package

One file on a fixed form. Plain code rejects an invalid form before any build.

| Part | Content |
|---|---|
| Outcome | `fix`, `close`, `check_misfires` or `cannot_tell` |
| For a fix | One line per change: the row (accession and context), the field, the old value as `int_correction_application.value_before` shows it, the new value, the quote with its filing and page |
| For a closure | The class, the quote with its filing and page, the rows read |
| Notes | What the agent read and where (filing, page, rows). For the stronger model; never shown to a judge |

Plain code turns the "for a fix" lines into corrections (`store = warehouse`) or wrapper entries. So gates F1 and F2 hold
by construction and are still checked.

A rule fix (a change to a reading rule) may be proposed, but it changes code, so the signature test always sends it to the
owner. In Part 2 only corrections and wrapper entries can pass without the owner.

### 2.4 The trial runner

Plain code, using Part 1's one-fund build:

1. **Baseline:** the fund alone, nothing changed, once per batch and fund.
2. **Trial:** the fund with one fix applied, in its own folder, never `target/warehouse.duckdb`.
3. **Fund rebuild (OWNER):** when a fund's fixes are all accepted, the fund is built once with all of them together. A fix
   that fails here is taken out; its finding stays open.

A one-fund build is compared only with a one-fund build of the same fund. One build at a time on this machine.

### 2.5 The gates

The fifteen gates of main spec 3.1 and 3.2 (F1 to F9, C1 to C6), unchanged in meaning. How they are built:

- Each gate is its own function with one answer (`pass`, `fail`, `not_applicable`) and its evidence.
- Each gate writes its own row to the event log (section 3.2).
- **All gates run even after one fails,** so the agent gets every failure at once.
- Each gate has at least one case that must pass and one that must fail, run in CI on the fixture. A gate with no failing
  case is not switched on.
- A new finding in the trial build is not a failure; it is listed for the judges. **Amended in the build (Task 9 ruling,
  a tightening):** one exception. Gate F4 fails when the trial has a new finding of the same check that shares a row with
  the target finding (the finding re-appears under a new id). Every other new finding is listed, not failed.
- **Gate F5, amended by the owner's ruling of 2026-12-21 (account item 1, option 1; a loosening the owner approved for
  this one shape).** F5 fails when a field changed that the package did not declare, with one exception. Some published
  fields are copies taken from another field's row: the currency of a principal or a cost, and the FX rate of the dollar
  principal. When a fix corrects one side, the other side's status moves with it (for example to "corrected") while its
  value stays the same. Such a move is allowed only when all of these hold: the pair is on a fixed, tested list (principal
  and its currency, cost and its currency, dollar principal and its FX rate, each both ways round); it is on the same row
  as the declared field; only the status moved (value, number and date unchanged); and its new status is the same as the
  declared field's new status. Anything else still fails. F5's evidence lists each allowed move. Still failing, as before:
  the three rate fields (all-in rate, PIK rate, rate kind), because a corrected rate makes other rate legs move in value
  (not ruled); and a maturity fix where the page gave a month, because the precision moves from month to day, a move in
  value. The fund rebuild's F5 is unchanged (it judges only each package's own fields).

### 2.6 Retries and escalation

- A gate failure goes back to **the same agent session** with the gate output, at most 2 retries. The session id is kept
  in the run state so a retry resumes.
- Then a stronger model, then the owner. The stronger model is a new agent and receives the whole record of the finding
  (section 6).

## 3. Signature test, event log and harness checks

### 3.1 The signature test

- Plain code compares the fund's baseline build with the trial build and answers the eight questions of main spec section
  5. The agent never sees the result; it is written only after the agent's session has ended.
- Each question is its own function, with a case that must say yes and one that must say no.
- First test cases from past rulings: all-in rate set from the PIK rate (R2a, R3a) and principal emptied (R1, R4) must say
  "needs the owner"; reading a spread a column prints for one fund must not.
- The 5 pct of fair value threshold is a setting, not a constant in code.
- **Question 5, amended by the owner's ruling of 2026-12-21 (account item 5).** Some pages print both rates in one cell,
  for example "11.00% (12.50% PIK)". Question 5 now reads only the number at the field's own place in that cell: the number
  the field's filed value reads as (a filed 0.11 reads as the printed 11.00). So an all-in rate set to 12.5 from the PIK
  rate in such a cell answers yes and goes to the owner; an all-in rate set to 11.0, the all-in number, still answers no.
  Where the field's own place cannot be found (no filed value, or no number it reads as), nothing in the cell counts as
  showing the value, so the question answers yes. A question still never answers no on input it could not measure.

### 3.2 The event log (OWNER)

Purpose: see what each segment does, for how long and at what cost, so that results can be improved on evidence.

- **One row per segment per attempt.** Segments: pick, baseline build, investigate, trial build, each gate, signature
  test, each judge, route, fund rebuild, full build.
- **Fields:**
  - identity: batch, fund, finding, attempt number;
  - time: start, end, and waiting time kept apart from working time (a judge paused on a usage limit is not a slow judge);
  - cost: tokens (input, output, cache read, cache write) and dollars from the API's own usage figures, never estimated;
    the OpenAI judge has no dollar cost and records tokens and time;
  - result: the outcome, and separately an error class for infrastructure failures (timeout, usage limit, unreadable
    answer, served model differs from the one asked for);
  - versions: a hash of the prompt, the commit of the gate code, the model that actually served the call.
- **Written by one function** that every segment calls. A test checks that every segment of a run has a row.
- **Stored** as one file per batch inside the run record (section 6), and loaded into the warehouse as a view.
- **Two summaries as queries:** per segment (count, time, cost, failure rate) and per finding (total time and cost,
  attempts, where it ended).
- In Part 2 the rows cover the plain-code segments. Agent and judge rows arrive in Part 3 through the same function.
- No tracing product is added. Field names follow OpenTelemetry's GenAI conventions where one exists, so the log can be
  exported later; those conventions are still marked as in development.

### 3.3 Harness checks (OWNER)

They prove the scoring code before any paid run. All are plain code and run in CI.

| Check | Must show |
|---|---|
| A fake judge that always agrees | Scored as accepting every wrong case |
| A fake judge that always disagrees | Scored as refusing every right case |
| The answer key as a judge | A perfect score |
| A fake judge that times out or returns an unreadable answer | Lands in the error file, never in the scores |
| The reported number recomputed from the raw rows | Equal to the reported number |

An infrastructure failure is never scored as `disagree` or `cannot_tell` (OWNER). It goes to an error file with its class.

**To be tried in Part 3 (OWNER: "to be tried out"):** a judge shown each case without the page. If it still catches the
wrong cases, the planted errors carry tells. Part 2 builds the case variant without the page so the trial is ready.
Planted errors and real past mistakes are scored separately.

## 4. Hill-climbing procedure

OWNER: accepted, with approval mode 2 (section 4.7). **Open gap in 4.8.**

### 4.1 What may be changed
Judge prompts and the agent prompt; what goes into the case folders; the gates (tightening is free, **loosening needs the
owner** with the wrong cases it would let through); the routing rules and signature thresholds; the model and effort level
for each role.

### 4.2 What may never be changed during a climb
The cases and their answers; the scoring code and the harness checks.

### 4.3 What is measured
- Main target: wrong cases both judges accept (lower is better).
- Guardrails: right cases refused, `cannot_tell` rate, cost per case, time per case.
- A change that improves the target but worsens a guardrail beyond the noise is not kept.

### 4.4 Repeat runs (OWNER: 5 runs)
Five runs per case for the judge test, for each agentic element tested alone, and for the whole run. Before the first
round: run the baseline five times, compute the noise (how much the target moves between identical runs), and set the
smallest improvement that counts above it.

"Both judges agree on two runs" as a condition for automatic acceptance is measured from these runs before it is adopted
(OWNER: test it out).

### 4.5 One round (OWNER: very important)
1. A fresh reader looks at the **train transcripts only** and proposes **one change**. It describes the kind of failure and
   never copies wording from a case.
2. Plain code applies the change and stamps a new version.
3. Train and test are both scored. Nobody opens the test transcripts.
4. Keep if train improves beyond the noise and test does not get worse. Revert if train improves and test stays flat or
   drops (the change fitted the train cases), or if train does not improve.
5. One line in a change log in the repository: the change, the version, the scores, kept or reverted.

A test case used to make a change moves to train and is replaced (main spec 7.1).

### 4.6 When to stop
Three rounds in a row with no improvement beyond the noise, or the budget is reached. On a stall, sort the remaining
failures first: a judge problem, a gate problem, a wrong case, or a harness bug.

### 4.7 Approval (OWNER: option 2)
The agent runs until it stops and posts each round's line. It stops and asks only for a loosening, a budget overrun or a
stall.

### 4.8 OPEN, to be discussed with the owner before any hill-climbing starts
The whole-loop test (the owner's 30 blind rulings, main spec 7.2) has no train set. If the loop does badly there, the
parts are tuned on the 90 cases and the loop must be measured again on **fresh** real findings, because the first 30 have
been seen. That needs a second set of blind rulings from the owner. About 440 findings are open, so supply is not the
limit; the owner's time is. Not decided: whether to plan a second set from the start, how large, and who draws it.

Order of climbing (PROPOSED): the judges on the 90 cases; then the investigating agent alone on the owner's 30 confirmed
cases; the whole loop is measured, not tuned.

### 4.9 What Part 2 builds
The round runner, the change log, the noise calculation and the keep-or-revert rule, as plain code. The climbing itself is
Part 3, because it needs paid runs.

## 5. The review document and the 90 known-answer cases ("Set B")

Two sets of 30 exist; do not confuse them.

| | Set A | Set B |
|---|---|---|
| What | 30 real open findings the owner rules on blind | The 30 right cases inside the 90 known-answer cases |
| Tests | The whole loop | The judges (and the agent alone) |
| Part | 3 | 2 (built), 3 (run) |
| Overlap | None of Set A appears in train or test | |

### 5.1 Purpose of Set B
To find out whether the judges can be trusted before anything is accepted without the owner. 60 wrong and 30 right cases;
the judges do not know which is which. Main number: wrong cases both judges accept.

### 5.2 Who vouches for the answers (OWNER)
**The owner reviews all 30 right cases.** They are the gold set for the rest of slice 7. Past corrections were never
checked against the filings, so none counts as confirmed without that review.

### 5.3 Where the cases come from (OWNER: "let's do that")
Built from existing material, inventoried 2026-12-18 (agent count, not re-checked):

| Source | About | Use |
|---|---:|---|
| Copied corrections with an exact row | 2,500 | Candidate fixes |
| Verdict retirements | 73 | Candidate closures; cite the page, point to a finding not a row |
| Accepted closures (`as_filed`, `not_applicable`) | 65 | Candidate closures; mostly per fund, quarter and rule |
| Owner rulings on these funds | 10 | Two or three name exact rows (BCRED Petco, BCRED Pigments) |
| Fixes a gate rejected | 10 | Real past mistakes |
| Other known mistakes | 3 | Real past mistakes |

- The owner confirms or rejects each candidate. Rejected candidates become real past mistakes for the wrong set. Drawing
  continues until 30 are confirmed right.
- Wrong cases: a right case with one planted error (main spec 7.1 lists the kinds), plus the real past mistakes.
- **The 13 real past mistakes are kept whole and go mostly into the test half.** More real failures may be added as an
  alternative to planted ones (OWNER).
- Known thin spot: HPS has no verdicts and few closures. Each past closure must be matched to a warehouse finding (fund,
  field, reason) before use; some will not match.
- Mix of fixes and closures: PROPOSED 20 fixes and 10 closures, about six cases per fund. Not confirmed.

### 5.4 Train and test (OWNER)
- 50 train (33 wrong, 17 right), 40 test (27 wrong, 13 right), as in main spec 7.1.
- **The comparable part is split at random, by fund and check.** New unknowns and real past mistakes are reported as their
  own lines, because they are in test by design and make a direct train-to-test comparison misleading.
- Cases with the same cause in the same fund stay in one set. A wrong case stays in the set of the right case it was built
  from.
- Each case carries a tag saying where its answer came from: owner-confirmed, planted, or real past mistake.

### 5.5 Where the test answers live (OWNER: option 1)
In a folder **outside the repository** that no agent session is started in. The repository holds only a hash of the file. A
second copy is kept in another folder and both are checked against the hash. The scoring code reads the answers only after
the judges have finished, and runs as plain code. Train answers may sit in the repository.

### 5.6 The review document
Plain code writes, per case, the rows, the printed page text and the tags. It holds no agent answer and no recommendation.
The owner uses it to confirm Set B's right cases in chat; it is reused for Set A in Part 3.

## 6. What the agents may share, and where it is stored

### 6.1 Sharing rule (OWNER: "that works")
Facts flow freely. Reasoning flows only forward to whoever continues the same work, never to a judge.

| Information | Retry (same agent) | Stronger model | Each judge |
|---|---|---|---|
| Finding, rows, page text, tags | Yes | Yes | Yes |
| The fix or closure: values, quote, page | Its own | Every attempt | The current one only |
| The agent's notes on what it read | Yes | Yes | No |
| The agent's reasoning | Yes | Yes | No |
| Gate output from failed attempts | Yes | Yes | No |
| Gate facts on the current attempt (what changed, new findings) | Yes | Yes | Yes |
| The judges' answers and cited text | n/a | Yes | No |
| The other judge's answer | n/a | n/a | No |
| That earlier attempts failed | Yes | Yes | No |
| Whether the change needs a signature | No | No | No |
| The test answers | No | No | No |

A footnote the agent found is given to the judges as a fact in their material, without saying who found it.

### 6.2 Storage

| # | What | Where | Kept |
|---|---|---|---|
| 1 | The decision: one line per finding | `warehouse/ledger/decisions/` (append-only, hash-checked) | Permanently |
| 2 | The run record: every attempt's package, notes, gate outputs, signature result, judge answers, route, event log, and the agent traces (6.3) | One folder per batch and finding, text files. The decision line points to it and carries its hash | Permanently, committed to git with the batch (OWNER) |
| 3 | The agent's and each judge's case folder | A temporary folder outside the repository, built by plain code from an allow-list of fields | Deleted after use |
| 4 | Trial builds | `warehouse/target/scratch/` | Not kept; rebuilt from the package, the commit and the pinned inputs |

The sharing rule is enforced by storage: what is not on a case folder's allow-list is never copied into it. A test checks
that a judge's case folder holds only allowed fields.

### 6.3 Agent traces (OWNER: as much as is available must be reviewable)

The run record keeps, per attempt, the full trace of every model that took part:

- the investigating agent and the stronger model: every message, every tool call with its input and result, every
  request for more material and what was served, token use per call, and the reasoning summaries the API returns;
- each judge: the material it was given (the case folder's content, in the order shown), its full answer, and its trace
  (for the OpenAI judge, the Codex rollout harvested as production does, with reasoning summaries on).

A plain-code viewer renders one finding's record as one page: the timeline from the event log, each attempt, the trace,
the gate results, the judges' answers and the route. The owner reviews from that page, not from raw files.

Limits: the raw chain of thought is not returned by either provider, only summaries. Trace size is not yet measured; the
cost measurement run (section 7) also measures it, and if traces prove too large for git the owner decides where they go.

## 7. The eval, as it now stands (replaces the list in main spec section 7)

| # | Part | Runs | Paid |
|---|---|---|---|
| 7.1 | Harness check with fake judges (section 3.3) | Once | No |
| 7.2 | Judges on the 90 known-answer cases | 5 per case | Yes |
| 7.3 | The investigating agent alone, on the owner's 30 confirmed cases | 5 per case | Yes |
| 7.4 | The whole loop on 30 real findings, the owner ruling blind first | 5 per finding (was: 10 of 30 run twice) | Yes |
| 7.5 | Switching on automatic acceptance, per check and outcome, on the owner's say | | No |
| 7.6 | Audit of a random 10 pct of automatic acceptances per batch | | Owner's time |

**Cost (OWNER: measure first).** Five runs everywhere does not fit the 25 dollar cap. Rough estimate 150 to 240 dollars,
resting on one measurement (0.46 dollars per finding in the trial); the judge-only figures are a guess. Before any of 7.2
to 7.4: a measurement run of about 5 cases of each part once (about 15 calls), then the owner sets the cap. **The owner
gave the go for this measurement run on 2026-12-18.** It can run only once the agent and judges of Part 3 exist. It also
measures trace size (6.3).

## 8. The workflow for one finding

Diagram: `scratch/2026-12-18_slice7_part2/workflow.html` (local, not committed).

1. Pick (plain code).
2. Baseline build of the fund (plain code).
3. Investigate and hand in the fix package (one agent, one session, in its case folder). `check_misfires` and
   `cannot_tell` go to the owner.
4. Trial build with this fix alone (plain code).
5. Gates (plain code). Failure: back to the same session, at most 2 retries, then a stronger model, then the owner.
6. Signature test (plain code).
7. Two judges, different providers, fresh contexts.
8. Route (plain code): accepted automatically only if the gates passed, both judges agree, no signature is needed and the
   type is switched on. Otherwise the owner.
9. Fund rebuild with all of the fund's accepted fixes.
10. Full build of all five funds, one per batch. A finding counts as fixed only here. A stale correction fails the build;
    plain code removes that fix and rebuilds; its finding was never closed and is picked again as a new attempt. A finding
    that keeps bouncing between batches goes to the owner.

A closure skips the trial build and runs the six closure gates.

Ledger grain, measured 2026-12-18: 439 open findings; 435 belong to one fund (BCRED 111, Ares 99, Apollo 91, Blue Owl 70,
HPS 64), 3 span two funds, 1 has none. The four that are not one fund's can be confirmed only in the full build.

## 9. Limits

- A cleared finding is not a correct value. No check sees a wrong rate on the right row, a field whose meaning changed, or
  errors that offset.
- The gates show a change did what it declared, not that the declaration was right.
- Two judges can be wrong together. Published work reports judges that approve correct work well and reject wrong work
  poorly (one paper: over 96 pct against under 25 pct), which is why the main number is wrong cases accepted.
- The known-answer set is small: zero accepted out of 27 wrong test cases still allows a true rate up to about 10 pct.
- The case folder is a guard, not a sandbox.

## 10. Decisions still needed

Answered 2026-12-18: PR 42 (Part 1) is merged into `dev`; Part 2 is built on a new branch from `dev`
(`warehouse-slice-7-part2`); the run record is committed to git with reviewable agent traces (6.2, 6.3); the cost
measurement run has the owner's go. Nothing further is needed before sections 1 to 3 are built.

Before section 4 is used: the gap in 4.8.

Before section 5 is built: the mix of fixes and closures (proposed 20 and 10); the folder for the test answers.

Before any paid run beyond the measurement run (Part 3): the cap, set by the owner from the measured costs.

## 11. Corrections to make in the main spec

- Section 4: a stale new correction fails the full build; it does not become a ledger finding.
- Section 2, step 2: investigating and fixing are one agent in one session; retries resume that session.
- Section 6: add the fund rebuild with all accepted fixes before the full build.
- Section 7: the eval has six parts (section 7 here); 7.2's "10 of the 30 run twice" becomes five runs for all 30.
- Section 12, answer 6: the 25 dollar cap is replaced by "measure first, then the owner sets the cap".
- Section 13: Part 2 is this document.

## 12. Sources read for sections 3 and 4

- Anthropic's eval health checklist and hill-climbing guide (the `claude-api` skill's `shared/evals/` files).
- https://anthropic.com/engineering/demystifying-evals-for-ai-agents (read through summaries only).
- https://arxiv.org/html/2510.11822v2 and https://arxiv.org/html/2511.21140v1 (judge bias and reporting).
- OpenTelemetry GenAI conventions, through vendor pages; marked as in development.
