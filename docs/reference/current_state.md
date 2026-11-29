# Current State and Tracks (moved from AGENTS.md 2026-11-29)

Moved here verbatim from AGENTS.md on 2026-11-29 so it no longer loads into every session. Most of it was written 2026-10-05 and was not re-verified at the move: treat it as history and check docs/agent_changelog.md and the artifacts before relying on it. The rules of the Quarter Acceptance Contract that still bind are kept in AGENTS.md; where the two differ, AGENTS.md governs.

## Current State

Phases 1-6 (through the 2026-05 compatibility refactor) are complete; see [`docs/reference/phase_history.md`](./phase_history.md). Everything after that is recorded in `docs/agent_changelog.md`, which is authoritative for anything dated after 2026-05-28.

### Quarter Acceptance Contract (the live quality gate)

- Thresholds are data: `data/reference/quarter_acceptance_thresholds.json`, evaluated by `pipeline/quarter_acceptance.py`. Ten checks under v4: fund_coverage, reconcile_rate, flagged_fv_share, source_blocking_fv_share, verified_fv_share, promoted_rule_drift, promoted_rule_health, over_inclusion_fv_share, unfinished_investigations, outstanding_findings.
- **Sign-off rule (owner ruling 2026-10-05, v4 provisional): passing the FV-share bars is not enough.** `outstanding_findings` requires zero findings for the v0.5 funds at the sign-off quarter in any unresolved state: open in either lane, confirmed real with no fix, fix staged or pulled, waiting on a human, or waiting on evidence. Every finding ends fixed (data or extractor), cleared by a repaired check, or closed with a recorded disposition. The disposition store (`pipeline/finding_dispositions.py`) accepts only `as_filed`, `not_applicable` and `informational`. A finding where the check misfires (`rule_problem`, or a `false_alarm` caused by the check) is not a disposition: it clears only when the check is repaired (owner ruling 2026-11-04). Proposals must use the store's classes and carry a `rerun`. The source is the findings lifecycle ledger (`scripts/findings_ledger.py`; the quarter pass writes `findings_ledger_pre.csv` / `_post.csv`). A missing ledger or an unknown state fails the check.
- Never clear `outstanding_findings` by editing the scope or the ledger, or by widening a rule's tolerance. A check repair is allowed only with the owner's ruling, focused tests plus a test that a real error still fails, and a measurement on every accepted sandbox: list what it clears and adds, and it clears no finding that carries a real-error verdict (pattern: d7df345, 2026-11-04 changelog). A disposition needs cited evidence; an agent may propose it, a deterministic check or the owner accepts it. A rule that keeps misfiring for the same fund quarter after quarter gets repaired or retired for that fund.
- "All findings cleared" is not "data correct". No rule detects a change in what a field means, a wrong rate on the right row, or offsetting errors that leave totals intact. Say so wherever a clean result is reported.
- Why the rule exists: both signed-off quarters passed with more than half of their cohort findings outstanding (Q4-2025 434 of 796, Q1-2026 525 of 888 in the final pass ledgers), most of them confirmed errors never sent for a fix. For the v0.5 funds about 62 pct of confirmed-unfixed findings were systematic extraction gaps (no USD conversion of foreign principal, rates not captured, pct of net assets not extracted, currency fields from the wrong column, footnote non-accrual not carried), not row-level corrections. Fix those in the extractor or the filer's wrapper with a test; do not route them to B2. See `docs/investigations/agent_campaigns.md` (2026-10-05 entries).
- v2 signed off by the owner 2026-08-20 (reconcile >= 90, flagged <= 10, blocking <= 1, verified_fv >= 70).
- Q4-2025 (2025-12-31) PASS 7/7 under v2, git tag `signoff-2025-12-31`. Q1-2026 (2026-03-31) PASS 7/7 twice-stable, signed off 2026-09-05, git tag `signoff-2026-03-31`.
- v3 (2026-09-07, provisional) moves the numerator to the PUBLISHED basis and adds over_inclusion and unfinished_investigations. Q1-2026 re-run under v3 is EXPECTED to fail the FV-share checks; that is the gate seeing the over-inclusion, not a regression. The FV-share bars are still to be calibrated on Q2-2026 actuals.
- **Both signed-off quarters currently REGRESS on re-attestation** (since the 2026-09-30 base build, and they will also fail `outstanding_findings`). Treat the sign-off tags as history, not as a statement about today's build. Run `python scripts/reattest_quarters.py check` for the current reading before quoting either quarter as passing.
- Remediation cycle: `scripts/run_quarter_pass.py` (staged: rebuild, oracle, validate, provenance, shadow, queue, ledger, preflight, select) plus the `quarter-pass-operator` skill for Codex fleet dispatch and verify/promote. `scripts/reattest_quarters.py` re-attests signed-off quarters after any pipeline change; a regression there is a stop-and-report event.

**Outstanding findings (owner 2026-11-12, single findings workflow).** "Process outstanding ledger items" means the `findings-workflow` skill. Status comes from `python scripts/status.py`, written to `docs/investigations/findings_status.md`; quote counts only from it and give the batch id with every count. Production is the only build of record: fund sandboxes are scratch for testing a fix and have no status. Fixes enter production only through a batch (`scripts/run_batch.py`, one at a time, on the owner's go). Decisions are recorded only through `scripts/decide.py` into `data/decisions/` (append-only). Spec: `docs/superpowers/specs/2026-11-12-single-findings-workflow-design.md`.

### Current Blocker Accounting

When asked how many "blockers" remain, read the header of the latest source-reconciliation residual artifacts. Do not quote numbers from this file without re-checking.

Relevant artifacts:
- `data/output/source_reconciliation_source_only_classification.md` (totals in the header)
- `data/output/source_reconciliation_source_only_detail.csv`
- `data/output/source_reconciliation_residual_classification.md` / `.csv`
- `data/output/quarter_pass/<pass_id>/` for the per-pass battery, gate verdicts, and selected packets

At the 2026-09-08 rebuild the source-only pool was 9,335 blocking rows (of 15,338 source-only rows reviewed). The old 25-bundle `data/output/bdc_cik_review/` batch is historical only; do not regenerate a queue from it. Blocker selection now runs inside a quarter pass and ranks by output-side FV with a fund-leverage tiebreaker. Always state which artifact and timestamp/count basis you used.

### In flight (2026-10-05; this block goes stale fastest, check the changelog)

Main checkout is on `ensemble-fp-experiment`. Other work lives in worktrees under `.claude/worktrees/`.

- **Published data is the 2026-10-01 build.** Fixes committed since then (GICS labels no longer depend on the previous run, load-rejected promoted inputs fail the gate, review-id fixes) are not in the published holdings until a unified rebuild completes, followed by `--returns`, the frontend export, the semantic diff and re-attestation. Check `scratch/` for the latest rebuild log before starting another.
- **Acceptance v4** (`outstanding_findings`): commit 1907eaf, merged into `ensemble-fp-experiment` 2026-10-05. Open defect: outside a quarter pass the check reads `data/output/agent_b2/findings_ledger.csv`, which was last written 2026-08-16, and nothing rejects a stale ledger. Regenerate the ledger (`scripts/findings_ledger.py`) before trusting a standalone acceptance or re-attestation reading.
- **The unified rebuild does not complete on this machine at present.** Three attempts since 2026-10-04 were stopped for low memory (two at the hand-off to the finalizer, one inside it); the last completed build predates commit b665895. Cause not established. Do not start another without the owner; see the 2026-10-05 changelog entry.
- **Filer profiles** (branch `filer-profile-pilot`, pushed, not rebased): per-filer documents built for 8 pilot filers at 2025-12-31; nothing in production reads them; the sub-project 3 exit test is NOT met. Spec `docs/superpowers/specs/2026-09-29-filer-profile-programme-design.md` on that branch. Direction under review by the owner: the profile's first job becomes carrying finding dispositions forward (stable identity, validity condition, evidence) for the v0.5 funds, ahead of completing the full per-field document. Only two of the v0.5 funds (BCRED, Ares) are among the 8 pilot filers.
- **Known open defects on v0.5 funds:** HPS 2026-03-31 holdings sum about 6 pct above its filed total (a B2 fix was rejected by its gate); HPS net asset value per share extracted as 1000; BCRED drops 11 real positions; an Ares issuer rollup is double-counted. Re-check each against the current build before acting.
- Published-basis gate (v3) shipped with the underlying-schedule exclusion; remaining owner items in `docs/superpowers/specs/2026-09-07-published-basis-conservation-gate-design.md` and the 2026-09-30 changelog entries.
- Refactor "programme" builds: V13 retired by owner ruling, no V14. `data/programme/candidates/` keeps the two newest candidates only; history in `docs/production_stack/candidate_history_2026-10-03.md`.
- Jev screening pilot (worktree `jev-screening-pilot`): paused at the owner's request 2026-10-04; see its changelog entries before resuming.
- Match quality and chain completeness (`docs/superpowers/plans/2026-09-08-chain-completeness.md`) and the production stack (`docs/production_stack/`; Parquet companions live, CSV canonical until the reader flip) are unchanged since 2026-09-08 as far as this consolidation checked.

## Current Tracks

Track 2 (data quality first) was chosen and its original six-step sequence is done: the quarter acceptance contract, deterministic source reconciliation, fund-strategy validation, audited per-CIK corrections, agents scoped to residuals with escalation, and quality tiers in the shadow ledger. The objective behind them (owner, 2026-10-05): cut the per-fund, per-quarter work. A fix or a disposition made in quarter x should keep working in quarter x+1, with a check that says when it has stopped fitting. Measured baseline between the two sign-offs: no wrapper changed, but 35 new rules were needed across 27 of 70 funds and 30 of those 35 are tied to one filing's rows, so they cannot carry forward.

The open tracks as of 2026-10-05, in priority order, all scoped to the v0.5 funds first:

1. **Restore a trustworthy current build.** Complete the unified rebuild, `--returns`, frontend export, semantic diff and re-attestation; merge acceptance v4.
2. **Clear the v0.5 backlog.** Fix the systematic extraction gaps in the extractor or wrapper (start with the HPS overshoot, then foreign-currency principal, rate capture, pct of net assets). Route the row-level remainder through B2. Give every remaining finding a recorded disposition. Target: `outstanding_findings` = 0 for the sign-off quarter.
3. **Make dispositions and rules carry forward.** Filer profiles, re-aimed at storing dispositions and reusable (not row-pinned) rules for the v0.5 funds. Headline measure per quarter: share of findings auto-cleared by a still-valid disposition versus newly reviewed, and the count of new per-fund fixes.
4. **Detection beyond the existing rules.** Pipeline integrity checks on every build (determinism, unique ids, explained row-count change); then the pilot checks (rollup, composition, row-by-row census comparison); then an agent reading pass for changes of meaning, measured on recall, false alarms and repeat-run stability before it is relied on.
5. **First out-of-sample quarter.** Q2-2026 for the v0.5 funds. Downloading the filings needs the owner's explicit go.
6. **Then widen** to v1 (the active manifest cohort) and resume the parked tracks: FV-share bar calibration, the production stack reader flip and R2 backup, match quality and chain completeness.

Before starting new work, read the last few `docs/agent_changelog.md` entries: the state above moves faster than this file.
