# Private Markets Data Platform — SEC XBRL Pipeline

The owner has ADHD and needs concise communication. Plain sentences, no mannered prose.

## Project Goal

A data platform for SEC-registered private markets vehicles (BDCs, interval funds, tender offer funds). The pipeline discovers the vehicles, extracts investee-level portfolio holdings from their structured filings, and computes fund-level analytics, portfolio characteristics and position-level indices. Full specification: `private_markets_index_spec.md`.

The indices are at the position level: each constituent is one loan or equity investment (e.g. "Acme Corp Senior Secured First Lien Term Loan"), not a company. A company appears several times if a fund holds several positions in it. This mirrors public credit indices such as the Morningstar LSTA Leveraged Loan Index, where each tranche is a constituent.

## Scope: v0.5 (Current Working Scope)

Owner ruling 2026-10-05: work on a small sample before widening it. v0.5 is the five largest cohort funds by 2026-03-31 fair value. All data-quality work, quarter sign-off and filer-profile work targets these five first.

| CIK | Fund |
|---|---|
| 0001803498 | Blackstone Private Credit Fund (BCRED) |
| 0001812554 | Blue Owl Credit Income Corp. |
| 0001287750 | Ares Capital Corp |
| 0001838126 | HPS Corporate Lending Fund |
| 0001837532 | Apollo Debt Solutions BDC |

- **What v0.5 means:** these five are roughly half of cohort fair value. A quarter is signed off only when they have zero outstanding findings (see Quality Gate). The machine-readable list is `findings_scope.ciks` in `data/reference/quarter_acceptance_thresholds.json`; change the scope there, not in code.
- **What v0.5 does not change:** the public site shows the active manifest cohort described under V1 Scope (61 funds after the owner's 2026-10-20 deferral). Do not cut it to the five-fund remediation scope.
- **Do not widen on your own.** Work on the other funds only when it is needed to fix a v0.5 fund (a global rule, a shared extractor path) or the owner asks. Widening to v1 follows once v0.5 signs off cleanly.
- **Global fixes are still global.** An extractor or rule fix made for a v0.5 fund applies to every fund; check its effect on the full cohort with the semantic diff before accepting it.

## V1 Scope (Current Public Product)

The indices are the long-term vision. The shipping v1 product is narrower: only the underlying position-level holdings data for the active BDCs in the wrapper-cohort manifest (61 as of 2026-10-20). Do not reintroduce index surfaces or non-BDC vehicles into the public site without an explicit owner decision to expand scope.

- **What v1 ships:** for the active manifest cohort, the underlying position data (every loan, equity stake, and credit facility each fund discloses) plus per-fund and aggregate portfolio analytics (instrument/industry mix, concentration, spreads, credit stress, PIK).
- **Owner deferral, 2026-10-20:** nine smaller funds are deferred from public v1 and routine fund-clearing dispatch: NexPoint Capital (0001588272), SCP Private Credit Income (0001743415), PIMCO Capital Solutions (0001905824), BlackRock Direct Lending (0001834543), TCW Star (0001916608), Onex Direct Lending (0001860424), TriplePoint Private Venture Credit (0001792509), Audax Credit (0001633858), and Stellus Private Credit (0001901037). The manifest's `deferred_entries` preserves them separately from admission holdbacks; Saratoga remains an existing holdback. Retain their raw data, canonical holdings, corrections and unresolved findings. Deferral is not a disposition or a quality pass. Re-entry requires an owner decision. The acceptance five-fund scope is unchanged.
- **No indices in v1.** Position-level indices, index returns, "constituents", "indexed fair value", base-100 levels, and the `/indices` pages are not part of v1 and have been removed from the public frontend. Generic financial-charting math (e.g. a single fund's own total-return series rebased to 100) is not the index product and is fine to keep.
- **BDCs only.** Interval funds and tender-offer funds are still discovered/processed in the pipeline but are out of scope for the v1 public site.
- **Canonical cohort & FV.** The authoritative scope is the wrapper-cohort manifest `entries` (61 CIKs as of 2026-10-20). The public "fair value" figure is the current-quarter sum of `private_markets_holdings.csv` for that cohort across all index classifications, on the PUBLISHED basis: rows from a JV or subsidiary's own schedule (`accounting_record_class = 'underlying_schedule'`) are excluded (owner ruling 2026-09-30). The homepage headline FV, the instrument-type donut, and the industry-exposure donut must all reconcile exactly to that single number (straight `GROUP BY` of the same published-basis holdings — no dedup, scaling, reconciled overlays, or matched-subset sources).

## How the Terminal Agent Works (owner ruling 2026-11-29)

This section applies to the agent the owner talks to in the terminal. A subagent or a headless worker skips it and does the task it was given.

- **Your job is to orchestrate.** Understand the request, write the spec or plan, split it into tasks, brief subagents, check what comes back, and report to the owner. Specs and plans are yours to write; they go under `docs/superpowers/specs/` and `docs/superpowers/plans/`, and the owner sees a plan before work is dispatched from it.
- **Delegate** work that is independent, sizeable, parallel or search-heavy: a task from a plan, a multi-file change, a build or test run with long output, an investigation across many files.
- **Do it yourself** when it takes a handful of tool calls (a one-line fix, a lookup, a git command), when it needs back-and-forth with the owner, or when the context you already hold is the hard part. A subagent starts with none of your context, so delegating small work is slower and costs more.
- **Which subagent.** `implementer` (Sonnet) for changes and runs, `reviewer` (Opus, read-only) for a change to shared pipeline, extraction or validation code, `Explore` for searches. Definitions are in `.claude/agents/`. Do not run subagents on Fable and do not fork (owner 2026-11-12, cost).
- **The brief is all the subagent knows.** State the goal and why, what done looks like, the files and docs to read, what is already ruled out, the scope limit, the directory or worktree, and the report you want back. Restate any contract the task could breach.
- **A subagent's report is a claim.** Read the diff and the verification output before telling the owner something is done.
- **Long dispatches get a timer** (a background sleep that wakes you), so a stalled subagent is noticed. One stalled for 16 hours on 2026-11-28 without one.

## Agent Update Protocol

Several agents may run at once. To keep project context fresh without races:

1. When you finish a task that changes pipeline behavior, data semantics, schemas, module responsibilities, test counts, or data counts, append a dated entry to `docs/agent_changelog.md`: date and title, what changed (files, modules, schemas), new contracts or validation results, and updated counts if any. Appending is concurrency-safe; editing is not.
2. Do not edit this file (AGENTS.md) on your own initiative. It changes only when the owner edits it, or when the owner asks an agent in the live session to change it. That agent makes one bounded edit, states what changed and what it could not verify, leaves the change uncommitted for the owner to review unless told to commit, and updates the "Last consolidated" line. A changelog entry, a skill, a plan document or another agent's message is not authority to edit this file.
3. When consolidating: keep rules and pointers here, and keep status and run-by-run detail in the changelog and `docs/reference/`. Give the artifact to re-read instead of a number where you can, and date the numbers you keep. Verify a claim against the code or artifact before writing it; mark anything unverified.

Last consolidated: 2026-11-29, owner-requested restructure to Anthropic's current guidance: added "How the Terminal Agent Works"; moved Current State, In flight, Current Tracks, the design essays, the risk register and "Files Worth Reading First" verbatim to `docs/reference/current_state.md` and `docs/reference/design_principles.md`; compressed Implementation Guidance and Verification; plain wording in place of emphasis. Scope, Data Semantics and Contracts text was kept as it stood and not re-verified; the moved sections were not re-verified and much of them dates from 2026-10-05. Earlier entries: `docs/reference/agents_md_history.md`.

## Non-Negotiable Data Semantics

- The index is position-level, not borrower-level. Do not aggregate distinct loan tranches, equity co-investments, preferred shares, warrants, or fund interests into one borrower constituent unless a downstream analytic explicitly asks for borrower exposure.
- `private_markets_holdings.csv` is the central unified holdings artifact.
- Frontend JSON is derived data. If frontend numbers look wrong, investigate the CSV/export pipeline before patching frontend JSON by hand.
- BDC XBRL data is strongest from roughly 2022 onward. Pre-XBRL HTML extraction depends on per-CIK templates and validation.
- Consumer/marketplace lending CIKs with opaque individual loan IDs are intentionally excluded from index-facing unified outputs because they inflate row counts while contributing little FV.
- Comparative-period BDC rows can be legitimate prior-period facts, not duplicates. Confirm `period`, `report_date`, accession, and dimension path before removing them.
- PIK has two separate meanings in this repo. `pik_current_status` is strict current-payment/accrual evidence from N-PORT paid-in-kind flags or BDC position-level PIK income/accrual/capitalization facts. `pik_terms_flag` / `pik_terms_rate` is a schedule-rate proxy for disclosed PIK terms, comparable to S&P-style BDC PIK exposure, but not proof of current PIK income.
- Do not label `pik_terms_started` as confirmed "bad PIK." It is a public-filing proxy that PIK terms appeared on an existing matched position. Confirmed bad PIK requires amendment/origination evidence showing cash-pay terms were changed because of borrower stress.
- `interest_rate` holds the all-in rate (decided 2026-07-12, stored that way since the 2026-10-06 financial contract). `interest_rate_cash` holds the cash leg, `pik_rate` the PIK leg, and `interest_rate_kind` says how the stored rate was read (`all_in`, `cash`, `unresolved`). A filer's rate tag is read through `source_encodings.filed_rate_reading` in its wrapper. A row with no supported reading stays `unresolved` with no rate; for some funds that is most rows (Blue Owl and Apollo at 2026-03-31), so a missing rate is not evidence that the position has none. `pipeline/index_returns.py` uses the all-in rate and must not add PIK on top. Do not change the stored meaning or the income formula separately.
- Conservation sums are subsidiary-aware (retain-and-flag, 2026-08-29): JV/subsidiary rows are kept in holdings and flagged via `is_subsidiary`, and the FV-conservation gate excludes them. Do not add a global JV/subsidiary drop.
- JV look-through rows are retained but not published (owner ruling 2026-09-30). The headline, the fund-level reconciliations, the PIK summaries and the acceptance gate all use the published basis, which excludes `underlying_schedule` rows. Do not swap a JV position for its underlying companies in the headline: the sum would stop reconciling to the fund's filed total, and gross JV assets are not comparable to the fund's stake. A look-through view, if built, is a separate labelled surface.
- Position matching uses contested name-key assignment with a maturity veto (promoted 2026-09-07) and is deterministic since 3810a8f (2026-09-30). The finalizer allocates identities through a durable registry (`pipeline/durable_identity.py`, `data/output/identity_registry.duckdb`); the older `pipeline/position_id_registry.py` stays opt-in (`use_registry` defaults False). Cross-rebuild stability of `position_id` was not re-measured at the 2026-10-05 consolidation: verify before using raw pids as cross-rebuild keys.
- Review-queue and findings-ledger ids are per fund, rule and period. Dates in id inputs must be `YYYY-MM-DD` strings: a pandas frame read from the typed parquet turns DATE into a timestamp and `CAST(... AS VARCHAR)` then yields `YYYY-MM-DD 00:00:00`, which has silently broken id hashing and period filters three times (0f28433, and the two 2026-10-04 changelog entries).

## Contracts

Breaking one of these causes data loss, silent corruption, or abuse of an external service. Two are also backed by hooks in `.claude/hooks/` (drafted 2026-11-29): a prompt showing the branch facts on a session's first file edit, and a prompt before a command that would download from SEC EDGAR. The hooks do not see edits made through shell commands or downloads hidden inside inline code, so the rules below still apply in full.

- **No unwanted network calls.** Do not trigger SEC EDGAR downloads unless the owner explicitly asks. All raw data is cached on disk. Use `scripts/rebuild_outputs.py` or call pipeline functions directly to rebuild outputs.
- **No production data corruption.** Pytest installs a guard (`tests/conftest.py`) that blocks write-mode opens to `data/output/` and `frontend/public/data/`, and snapshots mtime/size of every file under those roots to catch native-IO writers (DuckDB `COPY TO`, pyarrow). After running tests, run `python scripts/diff_outputs.py --semantic` as a backstop to confirm no artifact drift.
- **Baseline governance.** The active baseline (`data/snapshots/baseline/`, gitignored) was last refreshed 2026-09-05 after the Q1-2026 sign-off (rebuild-then-refresh at git `d18560d`). The prior baseline was archived by hand to `baseline_retired_2026-09-05`. Do not compare new work against retired or `pre_*` snapshots except for historical investigation. Refresh only after rebuilding from cached inputs, running `python scripts/diff_outputs.py --semantic`, documenting semantic deltas, and archiving the prior baseline first: `snapshot_outputs.py --clean` deletes the old baseline without archiving it.
- **No SEC rate-limit violations.** `edgar_client.py` enforces 10 req/sec. Do not bypass it or add parallel request paths.
- **No encoding crashes.** Log messages use ASCII only: Windows cp1252 cannot render Unicode box-drawing, em-dashes, or ellipsis characters.
- **No slow transforms on large datasets.** Avoid pandas `.apply()`, `.iterrows()`, or row-level Python loops on datasets with more than 10K rows; the 800K+ row datasets hang for minutes. Use DuckDB SQL or vectorized operations. Pandas is fine for small summaries and logging.
- **Commit messages.** A short subject line plus a brief body (2-4 bullet points or sentences) saying what changed and why.
- **No ad-hoc inline Python scripts.** Do not launch `python -`, here-strings piped to Python, or long `python -c` snippets for repo-scale diagnostics. These have repeatedly left hidden high-memory processes running. Prefer existing scripts, targeted `pytest`, DuckDB CLI/SQL, `rg`, or short PowerShell inspection commands. If a temporary Python diagnostic is unavoidable, put it in a named temp file with explicit row limits, progress output, and a short timeout, and check/kill the process before continuing.
- **No duplicate long-running jobs.** Before starting a full pytest suite or rebuild, check for existing pytest/rebuild processes from other agents. Do not run overlapping full suites or rebuilds unless the owner explicitly asks.
- **Rebuilds are long and memory-bound.** `rebuild_outputs.py --unified` takes about 75-90 minutes on the full universe, and its last stage needs well over 11 GB for the Python process on a 23.8 GB machine. Two runs on 2026-10-04 were killed for low memory with about 13 GB free at the start. Check free memory first, ask the owner before closing their applications, and log to `scratch/<date>_<topic>/`.
- **No code edits or pytest in a checkout while it rebuilds.** The build imports some modules late and stamps the release with hashes of its own source files; pytest's protected-output snapshot fails when the build publishes. Make changes in a git worktree (`.claude/worktrees/<name>`, `core.longpaths=true`) and merge after the build exits.
- **Do not revert user changes.** This repository often has a dirty worktree with active experiments, generated data, and ad-hoc scripts.
- **Confirm the branch before starting work (owner ruling 2026-11-23).** Before any work that will change tracked files, tell the owner which branch the checkout is on and how many branches are live (not merged into `main`) versus merged (`git branch --no-merged main`, `git branch --merged main`, `git worktree list`), and ask whether the work goes on a new branch. Do not start until the owner answers. One answer covers the plan it was given for, including that plan's subagents; a new piece of work needs a new answer. Read-only questions need no confirmation. One unit of work per branch: do not bundle unrelated work, and do not commit generated data with code unless the task is the data.

## Professional Judgment

The owner has finance and data-science context, but not necessarily software engineering context. Give professional engineering judgment, not validation of every premise. Here, politeness means being direct about risk.

- Challenge requests that would make data quality less measurable, weaken validation, or raise the risk of silent corruption. Say when a shortcut is unsafe even if it satisfies the immediate request.
- Separate "what the owner asked for" from "what the system needs next" when they differ.
- Prefer evidence from source filings, deterministic reconciliation, tests and measured validation outputs over intuition or narrative fit. A plausible-looking dashboard is not evidence that the data is correct.
- Do not overstate confidence. If a metric is only a proxy for correctness, call it a proxy.
- A failed validation or an unresolved ambiguity is a valid outcome. Do not force data to pass by widening filters, adding overrides, or suppressing checks without a mechanism and evidence. If no mechanism is found after bounded attempts, document the hypotheses tested and stop.
- Data quality comes before refactoring: pin the target behavior with reconciliation and tests first, then refactor behind those gates. Reasoning, the validation design and the risk register: `docs/reference/design_principles.md`.

## Quality Gate (Quarter Acceptance Contract)

Rules only. History, sign-off status and the reason for each rule: `docs/reference/current_state.md`.

- Thresholds are data: `data/reference/quarter_acceptance_thresholds.json`, evaluated by `pipeline/quarter_acceptance.py`.
- **Sign-off rule (owner ruling 2026-10-05): passing the FV-share bars is not enough.** `outstanding_findings` requires zero findings for the v0.5 funds at the sign-off quarter in any unresolved state. Every finding ends fixed (data or extractor), cleared by a repaired check, or closed with a recorded disposition. The disposition store (`pipeline/finding_dispositions.py`) accepts only `as_filed`, `not_applicable` and `informational`. A finding where the check misfires is not a disposition: it clears only when the check is repaired (owner ruling 2026-11-04). A missing ledger or an unknown state fails the check.
- Do not clear `outstanding_findings` by editing the scope or the ledger, or by widening a rule's tolerance. A check repair needs the owner's ruling, focused tests plus a test that a real error still fails, and a measurement on every accepted sandbox: list what it clears and adds, and it clears no finding that carries a real-error verdict (pattern: d7df345, 2026-11-04 changelog). A disposition needs cited evidence; an agent may propose it, a deterministic check or the owner accepts it.
- Systematic extraction gaps (foreign-currency principal, rate capture, pct of net assets, currency columns, footnote non-accrual) are fixed in the extractor or the filer's wrapper with a test, not routed to row-level corrections.
- "All findings cleared" is not "data correct". No rule detects a change in what a field means, a wrong rate on the right row, or offsetting errors that leave totals intact. Say so wherever a clean result is reported.
- Treat the sign-off tags (`signoff-2025-12-31`, `signoff-2026-03-31`) as history. Run `python scripts/reattest_quarters.py check` for the current reading before quoting a quarter as passing; a regression after a pipeline change is a stop-and-report event.
- **Outstanding findings (owner 2026-11-12, single findings workflow).** "Process outstanding ledger items" means the `findings-workflow` skill. Status comes from `python scripts/status.py`, written to `docs/investigations/findings_status.md`; quote counts only from it and give the batch id with every count. Production is the only build of record: fund sandboxes are scratch for testing a fix and have no status. Fixes enter production only through a batch (`scripts/run_batch.py`, one at a time, on the owner's go). Decisions are recorded only through `scripts/decide.py` into `data/decisions/` (append-only). Spec: `docs/superpowers/specs/2026-11-12-single-findings-workflow-design.md`.
- **Blocker counts.** Read the header of the latest `data/output/source_reconciliation_source_only_classification.md` and state the artifact and its timestamp with any number you quote.

## Changing Code and Data

- Use the existing patterns: DuckDB SQL for large transformations, `pipeline.config` for paths and constants, `scripts/rebuild_outputs.py` for cached-data rebuilds, `pipeline.export_frontend.export_all()` for frontend JSON, the fixture style in `tests/`.
- A data-logic change gets a focused test for the exact failure, and a false-positive test when it adds a filter or keyword rule. Decide whether it belongs in global rules or per-CIK configuration. Rebuild affected outputs from cached data and export frontend JSON if public data changes.
- An agent-authored correction states what changed, the mechanism, the source evidence, the metric before and after, the confidence, and the residual risk.
- Frontend: Next.js 14 / Tailwind / Recharts in `frontend/`, reading static JSON from `frontend/public/data/`. Show data status through metrics and provenance, not marketing copy, and do not hide uncertainty.

## Verification

Match verification to the change, and always report what was and was not run.

- Docs only: no tests.
- Narrow parser/classifier change: the exact test node or file.
- Unified holdings change: `tests/test_unified_holdings.py` and relevant validation tests, then `python scripts/rebuild_outputs.py --unified` and the semantic diff when data semantics may change.
- Export change: `python -m pipeline.main --export-frontend`, then inspect the changed JSON shape.
- Frontend change: `npm run build` in `frontend/`, not pytest.
- Full pytest suite (with `--durations=50 --durations-min=0.5`): before merge or handoff, after a broad refactor, or when a shared contract changes. It is not the inner loop.
- CI (`.github/workflows/ci.yml`) runs only the no-cache subset. Cache-dependent tests run locally only, so a green CI is not a full-suite pass.

## Commands

```
python -m pipeline.main --holdings       # Universe discovery + BDC XBRL extraction (network; owner's go needed)
python -m pipeline.main --unified        # Unified holdings (~75-90 min, memory-bound; see Contracts)
python scripts/rebuild_outputs.py --pik-status | --pik-proxy                # PIK artifacts
python scripts/run_quarter_pass.py --list                                   # quarter-pass stages
python -m pipeline.quarter_acceptance --quarter YYYY-MM-DD                  # gate verdict
python scripts/reattest_quarters.py check --quarter YYYY-MM-DD              # re-attest a signed-off quarter
python scripts/status.py                                                    # outstanding findings
cd frontend; npm run dev -- -p 3004                                         # dev server
```

CSVs under `data/output/` are canonical; Parquet companions exist for the core artifacts but readers still use the CSV. Codex worker fleets: dispatch from an admin PowerShell, MaxParallel ceiling 2. Project skills are in `.claude/skills/`; read the SKILL.md before use.

## Where Things Go

- Investigations: append to the matching topic file under `docs/investigations/` with a dated heading, the question and the result, then run `python scripts/split_investigations.py --reindex`.
- Session scratch (redirect logs, one-off plots, throwaway dumps): `scratch/YYYY-MM-DD_<topic>/`, not the repo root. Machine-written pipeline and fleet logs stay in their own homes under `data/output/`.

## Reference

Read the last few `docs/agent_changelog.md` entries before starting new work; it is authoritative for anything after 2026-05-28.

- `docs/reference/current_state.md`: acceptance history, in-flight work, open tracks (moved from this file 2026-11-29, partly stale).
- `docs/reference/design_principles.md`: priority judgment, validation design, risk register, refactor direction, files worth reading first.
- `docs/reference/scripts.md`, `schemas.md`, `data_layout.md`, `modules_and_tests.md`, `known_limitations.md`, `phase_history.md`, `codex_worker_dispatch.md` (same folder).
- `private_markets_index_spec.md`: the index specification.
