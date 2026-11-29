# Design Principles and Risk Register (moved from AGENTS.md 2026-11-29)

Moved here verbatim from AGENTS.md on 2026-11-29. Read before designing validation, corrections or a refactor.

## Priority Judgment

There are two competing next-step tracks:

1. Refactor the research-oriented codebase toward production code.
2. Improve frontend data accuracy and/or publish metrics that measure remaining inaccuracy.

The better next step is usually track 2 first.

Reason: refactoring before the data-quality contract is explicit can preserve wrong behavior behind cleaner abstractions. This codebase's main risk is long-tail filing idiosyncrasy: subtotal leakage, affiliation-axis duplication, identifier parsing variation, fund taxonomy errors, and rate-scale ambiguity. A cleaner module boundary does not solve those unless the target behavior is pinned down by source reconciliation and validation gates.

Refactoring is still necessary, but it should be driven by the data-quality architecture:

- Build or strengthen reconciliation first.
- Move per-CIK quirks out of global code where possible.
- Add tests around the measured behavior.
- Then refactor the implementation while preserving those gates.

## Agentic Data Quality Design

Agents should be subroutines inside a deterministic pipeline, not autonomous owners of the truth.

Preferred architecture:

- Layer 1: global deterministic transformation rules in Python/DuckDB.
- Layer 2: per-CIK corrections with schema, mechanism, evidence, confidence, and audit trail.
- Layer 3: fund-level metadata and strategy overrides grounded in N-CEN, prospectus language, or other source evidence.
- Validation layer: independent checks that the agent cannot satisfy by editing its own output.

Strong validation gates:

- Source reconciliation against cached XBRL or source filing facts.
- GAV/total-assets reconciliation against independent fund-level data.
- Cross-quarter position stability.
- Cross-layer fund strategy versus holdings mix.
- Classification cross-reference checks.
- Yield/rate sanity checks against fund income.

Weak validation checks are useful as flags, not gates:

- Generic pct-of-net-assets range checks.
- Null/fill-rate checks without source reference.
- Internal-only anomaly scores.
- "Metric improved" comparisons without a mechanism.

Every agent-authored correction should answer:

- What changed?
- Why is this the right mechanism?
- Which source evidence supports it?
- What metric changed before and after?
- What is the confidence?
- What residual risk remains?

Escalation is better than pretending. If no mechanism is found after bounded attempts, document the hypotheses tested and stop.

## Current Product Risk Register

Known high-value risks to keep in mind:

- Subtotal/category rows leaking into position-level holdings.
- Duplicate facts from multiple XBRL dimension paths.
- `pct_of_net_assets` inflation from duplicate dimension paths or wrong denominator.
- Fund-level strategy/taxonomy errors that holdings-level rules cannot catch.
- N-PORT source fields that are mislabeled by filers.
- Rate scale ambiguity.
- PIK terminology ambiguity: disclosed PIK terms, current PIK payment/accrual evidence, and "bad PIK" transitions are different metrics with different evidence strength.
- Entity resolution undercoverage, especially N-PORT.
- Public frontend charts implying precision that validation does not support.

Do not treat a visually plausible dashboard as evidence that the data is correct.

## Production Refactor Direction

When refactoring does become the priority, the safest direction is:

- Separate extraction, normalization, correction, validation, and export boundaries.
- Move filer-specific quirks into data/config with schemas.
- Make validation outputs first-class artifacts consumed by frontend and agents.
- Keep global rules small, heavily tested, and evidence-backed.
- Preserve CLI behavior unless deliberately changing the operator workflow.

Avoid large aesthetic rewrites. The productive refactor is one that reduces silent-data-corruption risk or makes validation easier to reason about.

## Files Worth Reading First

- `AGENTS.md` (this file): current state, contracts, schemas, and operational warnings.
- `docs/reference/codex_worker_dispatch.md`: how to dispatch sandboxed Codex worker fleets (the
  reusable pattern + the four sandbox traps). Read before standing up any new terminal agent set.
- `docs/agentic_data_quality.md`: the agentic validation architecture (2026-05 proposal; now largely implemented as the quarter-pass cycle).
- `pipeline/quarter_acceptance.py` and `data/reference/quarter_acceptance_thresholds.json`: the live quality gate and its thresholds.
- `scripts/run_quarter_pass.py`: the remediation cycle that feeds the gate.
- `scripts/findings_ledger.py`: the finding lifecycle states behind the sign-off rule.
- `docs/investigations/agent_campaigns.md` (2026-10-05 entries): rule carry-forward between sign-offs and what the v0.5 funds' unfixed findings are.
- `docs/production_stack/production_data_stack_plan.md`: Parquet/dbt/R2 production stack plan and phase status.
- `docs/reference/match_gold_dispatch.md`: how position-match gold-set fleets are dispatched and scored.
- `pipeline/unified_holdings.py`: central holdings construction and classification.
- `pipeline/bdc_position_pik.py`: cache-only BDC XBRL extractor for position-level PIK income/accrual/capitalization evidence.
- `pipeline/pik_status.py`: strict current PIK status, PIK schedule-rate proxy summary, and PIK terms-started transition outputs.
- `pipeline/validate_holdings.py`: validation suite and output files.
- `pipeline/export_frontend.py`: public JSON aggregation.
- `pipeline/main.py`: orchestration and command flags.
- `pipeline/config.py`: paths, SEC settings, CIK exclusions, frontend cutoff.
- `tests/test_unified_holdings.py`: regression coverage for holdings rules.
- `tests/test_validate_holdings.py`: validation behavior.
- `frontend/src/lib/data.ts` and `frontend/src/lib/types.ts`: frontend data contract.

