# S0 item 5: rule coverage map, production ledger against warehouse checks

Written 2026-12-14 for plan `2026-12-11-slice-6-plan.md` S0 item 5 (spec 2.12 step 1). Read-only on both systems.
The map shows gaps, not agreement: it compares the conditions two checks test, not the rows they flag. The row-level
cross-check is after slice 9 (spec 2.12 step 2).

## Input

- Ledger: `data/output/batches/b1116a/findings_ledger.csv` in the main checkout, batch **b1116a** (built
  2026-11-16T16:30:08, git 9bfea224, file modified 2026-11-16 18:28:15). `data/output/batches/latest.json` points to
  b1116a. 31,556 findings in the file.
- Scope: the five v0.5 funds, every quarter, every state. 24 of the findings are dated before 2022-01-01;
  `scripts/status.py` leaves those out, this map keeps them.
- Status: the ledger's own `status` column as written by the batch, plus its detailed `state`. `scripts/status.py`
  recomputes status with today's decisions, so its counts can differ (it shows Apollo 15 outstanding; the ledger
  column gives 16 non-closed Apollo findings; the difference was not traced).
- Fair value: the ledger's `fv_at_risk_m` (millions USD). It is filled only for the source_recon and
  provenance_reverify engines; blank for every other rule, so `fair_value_total` is blank there. Nothing was computed.
- Warehouse: models, tests and macros on branch `warehouse-slice-6`; one read-only query on
  `warehouse/target/warehouse.duckdb` (last written 2026-12-11 17:43), `scripts/slice6/q_s0_1a_status_reason.sql`.

Files: `warehouse/docs/s0_rule_coverage_map.csv` (one row per rule), written by
`warehouse/scripts/slice6/s0_rule_coverage.py.txt` (re-run: see its header). The mapping columns are written by hand in
that script; the counts come from the ledger on each run.

## Counts (batch b1116a, five funds)

56 rules, 488 findings. By the ledger's status: closed 444, needs_agent_review 26, needs_data_fix 9,
needs_check_repair 7, needs_owner_ruling 2. The 44 not closed are F28 (26), issuer_name_printed (9),
agentA_maturity_vs_xbrl (8), agentA_reference_uncorroborated (1).

| Grade | Rules | Findings |
|---|---|---|
| same_test | 5 | 38 |
| planned_slice6 | 12 | 110 |
| by_name | 18 | 216 |
| none | 21 | 124 |

`same_test`: FX01, fv_conservation, maturity_not_past, A04, E01. Each still differs in threshold or scope (in the CSV).
None of the five is a ledger finding in the warehouse today: they are ceiling tests that spec 2.5 turns into findings.

## The owner's decision list: rules with no warehouse check (batch b1116a counts)

| Rule | Findings | Open | What it flags | Recommendation |
|---|---|---|---|---|
| X06 | 35 | 0 | principal_usd above 10 x fair value | Port in slice 6, beside "fair value over 10 times cost": same shape, catches principal scale and FX slips. Expect noise: 33 of 35 were as filed. |
| PP03 | 18 | 0 | comparative-period row (track only) | Not needed: a warehouse position must be dated at the period end (invariant, error). |
| text_pathway | 14 | 0 | value came from identifier text (informational) | Not needed: a provenance label; the warehouse names the rule behind every value. |
| pct_of_net_assets_identity | 10 | 0 | row pct differs from fair value / net assets | Port in slice 6 with the pct sum check: same inputs, and a wrong row pct can hide inside a plausible sum. |
| B02 | 8 | 0 | repeated position key with equal terms and values | Port later (slice 7 to 9): no warehouse test for one printed line on two contexts; a block that does not tie catches it only inside blocks. |
| FX02 | 6 | 0 | fair value unit not USD | Port later: first check what the warehouse does with a foreign-unit fair value that no rule decides; then a test that each one is decided. |
| FX03 | 5 | 0 | cost unit not USD | As FX02. |
| C04 | 5 | 0 | under 70 pct of equity rows have shares | Port later; low value (5 of 5 as filed). |
| cost_conservation | 3 | 0 | summed cost misses the filed cost total by over 5 pct | Port later: needs a filed cost total in the warehouse's inputs (none found). |
| E04 | 2 | 0 | NAV x shares against net assets, 5 pct | Port later, when the warehouse reads fund financials itself; production checks the same file until then. |
| F11 | 2 | 0 | same identity, 2 pct | As E04. |
| F30 | 2 | 0 | NAV per share outside 0.01 to 1000 | As E04. |
| PP02 | 2 | 0 | same facts on two dimension paths | As B02. |
| agentA_reference_uncorroborated | 2 | 1 | label names a reference rate, no tagged spread or rate | Not needed in slice 6; look again at the slice 9 cross-check. One Apollo finding is open in production. |
| anchor_missing | 2 | 0 | rate anchor fact not in the instance | Not needed: re-verification of production's own provenance. |
| fmt_principal_amount | 2 | 0 | principal below 0 or above 1e11 | Port in slice 6 inside the negative-value check (add principal below 0); the upper cap is not needed. |
| income_identity | 2 | 0 | NII against income less expenses, 5 pct | As E04. |
| C006 | 1 | 0 | row missing accession | Not needed: every warehouse row is keyed on accession and context. |
| X08 | 1 | 0 | fair value under 5 pct of cost | Not needed: production demoted it to track-only. |
| fmt_principal_amount_usd | 1 | 0 | principal_usd outside 0 to 1e11 | As fmt_principal_amount. |
| nav_identity | 1 | 0 | NAV x shares against net assets, 2 pct | As E04. |

Total 124 findings, 1 open.

## by_name rules the owner should also read

These have a warehouse check with a related name, but it tests a different or weaker condition:

- **X02 (49), C01 (3), dl_rate_fill (4): credit rows with no rate.** The nearest warehouse checks (K1, N6) pass a
  loan that has a principal and no rate or spread. The planned "unresolved values by reason" covers unresolved rates
  only (1,895 interest_rate values); 26,975 published interest_rate values are `absent`, reason `no_fact`, and no
  planned check looks at them. This is the largest real gap in the map.
- **X11 (7): drawn loan with no principal.** Warehouse K12 lists it as information only, never a finding.
- **X01 (9): equity with a rate.** Warehouse K11 is information only; K2 fails on a spread or reference rate, not a rate.
- **C115 (6), fmt_basis_spread (3): spread out of range.** Same test, bound 40 in the warehouse against 15.
- **F28 (40, 26 open): financials without holdings or the reverse.** One direction is tested on production's
  holdings, not the warehouse's rows.
- **issuer_name_printed (9 open), C206 (2).** The warehouse publishes the page cell, so the main risk is a wrong
  cell (N3, build-blocking). The shape test (name equals an industry label) and C206's dimension words have no
  warehouse counterpart found.

## Surprises

- Only 38 of the 488 findings sit on rules with a `same_test` match, and none of those five warehouse checks is a
  ledger finding today.
- All six maturity_not_past findings and all eight agentA_maturity_vs_xbrl findings are Apollo, the one fund with
  warehouse maturities today (spec 2.11).
- 444 of 488 findings are closed in production; 24 of the 56 rules have only verdict_retired findings on these funds.
  A `none` on such a rule loses no open finding, but loses the check for the next quarter.
- Production holds three different ranges for the same pct-of-net-assets sum (A07 50-250, PCT01 above 225, F22
  50-400). The planned warehouse check should pick one on purpose.

## Limits (what was not verified)

- Conditions were read from code; no warehouse check was run against production's flagged rows. A `same_test` grade
  says the conditions match in kind, not that the same rows are flagged.
- Line numbers cite the code as read on 2026-12-14 (main checkout, uncommitted state; worktree branch
  `warehouse-slice-6`).
- The planned slice 6 checks are not built; their grades rest on the names and one-line descriptions in spec 2.4 and
  plan S6. Their thresholds (pct range, equity exclusion for the 10 x cost check) are not fixed yet.
- Not checked: whether every non-USD principal gets the warehouse's to_usd rule (FX01); what happens to a fair value
  or cost in a foreign unit with no rule (FX02, FX03); whether readings_add_row rows can lack a filed fact on purpose
  in every case (SRC_BDC02).
- The source-recon rules (SRC_BDC01, blocking_source_position_like_parser_mismatch, E07) are graded against the
  planned "rows with no decided role". A context given the wrong role (not undecided) is caught only by a block that
  does not tie, and not at all outside blocks.
- Production rules with no finding on the five funds in b1116a are not in this map by design. A rule that fired on
  other funds, or on these funds in an earlier batch, can still be dropped silently.
- "All findings cleared" or "same_test everywhere" would not mean the data is right: no rule here detects a change in
  what a field means, a wrong value on the right row, or offsetting errors.

Note, 2026-12-14: the script is kept as `scripts/slice6/s0_rule_coverage.py.txt`. Its text names warehouse models, and the model map counts any `.py` file under `scripts/` that names a model as a reader of it. The script reads production's ledger file only. To run it, copy it to a `.py` name outside `warehouse/scripts`.
