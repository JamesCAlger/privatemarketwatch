# The warehouse ledger

Totals slice T8 (2026-11-30). The warehouse's own findings ledger: every finding in one place, an append-only store of
decisions, and the state each finding is in. It is built to replace production's ledger when the warehouse replaces
production. Until then production's ledger (`scripts/findings_ledger.py`, `data/decisions/`) drives sign-off, and nothing
here reads or writes it.

This file is the contract. An agent that proposes decisions works to it (task T9).

## Folder

| Path | What |
|---|---|
| `ledger/decisions/<YYYY-MM>.jsonl` | The decisions store: one JSON line per decision, one file per month of the decision's date (`at`). Empty at the start (2026-11-30): no decision is invented. |
| `ledger/decision_hashes.txt` | The recorded list of decision hashes, one per line, in the order decisions were recorded. |
| `ledger/record_decision.py` | The record script: the only writer of the two above, through its command line. Its `append()` has no default store; a pytest fails when another script imports the module (allowed: the CI fixture generator and the CI runner). |
| `models/ledger/` | `stg_ledger_decision_hash`, `stg_ledger_decision`, `ledger_finding`, `ledger_orphan_decision`, `ledger_state`; slice 6: `ledger_finding_size`, `ledger_finding_attribute`, `ledger_queue`, `stg_ledger_side_observation_hash`, `stg_ledger_side_observation` |
| `ledger/side_observations.jsonl`, `ledger/side_observation_hashes.txt` | Slice 6 S10c: the side-observations store and its recorded line hashes (section "Side observations") |
| `ledger/record_observation.py` | The only writer of the two above |
| `ledger/signature_hash.txt`, `ledger/record_signature.py` | Slice 6 S10b: the recorded sha256 of `seeds/class_value_rule_signed.csv` and the only writer of the seed and the hash (section "Signatures") |
| `macros/ledger.sql` | The list of finding models (`ledger_finding_sources`), the seen object, the decision hash |
| `seeds/ledger_decision_kind.csv`, `seeds/ledger_disposition_class.csv` | The closed lists of kinds and classes (the script reads them too) |
| `seeds/ledger_judge_check.csv` | The (check, outcome) pairs judges may record (close or fix), with the dates they are on (header only today; the script reads it too) |

No model, macro or seed here holds fund-specific logic.

## What a finding is

A finding is one row of a finding model: a model named `*_finding` that lists what a check found (a block that does not
tie, a printed total row on the wrong kind of context, a page text that disagrees with the label, a class constraint
that fails, a rate read that fails, and so on). `ledger_finding` has one row per finding of every finding model:

| Column | Meaning |
|---|---|
| `finding_id` | `<check>:<the model's own id>`. The model's id is a hash of stable parts only (each model's header says which): never an accession, a row number or a count. Unique across checks (test, error). |
| `source_finding_id` | the model's own id |
| `check` | the model's name |
| `cik` | the fund |
| `report_date` | the finding's period; empty where a finding spans periods (text findings, layout findings) |
| `summary` | a short text to read; never compared |
| `seen` | the numbers that define the finding, a JSON object with its keys sorted and its values as text (numbers as exact decimal text) |

What `seen` holds per check (macro `ledger_finding_sources`):

| Check | seen |
|---|---|
| `int_block_finding`, block | `filed_value`, `our_sum`, `difference` (and `blocks` = 1, first and last report date = the period) |
| `int_block_finding`, layout not described | `blocks`, `first_report_date`, `last_report_date` (empty sums) |
| `int_page_total_row_finding` | `printed_fair_value`, `printed_rows` |
| the five text finding models | `positions` and `example` (the values that disagree on the group's first position) |
| `int_row_coverage_finding` | `rows`, `fair_value`, `rows_without_value`, `rows_not_placed`, `report_date` |
| slice 6 S7 sources `int_label_unparsed_finding`, `int_reference_rate_unread_finding` (two former warning tests) | `group_id`, `group_version`. Size of every finding, the ten older sources included (`int_finding_size_older`, slice 6 S8), in `ledger_finding_size`, never in `seen`. See `docs/s7_s8_built.md` |
| slice 6 finding models by reason, group or check (S5, S6, S10) | the reason's or group's id and version, so a disposition holds while the condition is unchanged; exceptions: `int_owner_rule_pending_finding` (rule key and definition), `int_concept_set_changed_finding` (prior date, concepts added and removed), `int_correction_not_applied_finding` (count and md5 of the sorted correction ids), `int_status_tag_only_finding`, `int_commitment_table_finding` and `int_industry_fill_other_filing_finding` (also the md5 of its rows). Size in `ledger_finding_size`, never in `seen`. See `docs/s4_s5_findings_built.md`, `docs/s5_s6_ledger_entry_built.md` and `docs/s5_industry_fill_built.md` |
| `int_side_observation_finding` (slice 6 S10c) | `observation_id` only (the observation's text is in its id). No size (`not confirmed`) |

Coverage dispositions reopen when a counted zero becomes missing or a position loses its printed placement, even if
row count and net fair value stay unchanged. The period in `seen` also prevents the orphan matcher from treating a
different quarter with equal numbers as the missing finding under a changed id. Since 2026-12-08, coverage decisions
stored with the older two-field `seen` require review again; their records are not rewritten. Finding ids are unchanged.
This remains an aggregate comparison: offsetting changes or different uncovered positions with the same period and
all four measures do not reopen a disposition.

A text finding is a group of positions under one fund, constraint and rule pair. Its `seen` changes when a position joins
or leaves the group, so a disposition on it reopens when a new quarter adds a position. That is deliberate: a decision
made on 52 positions does not cover a 53rd nobody looked at. The cost: the 205 text findings of 2026-11-30 (five models)
span every period, so each one whose group gains a position in a new quarter reopens and needs review again. This choice
is an OWNER QUESTION for the end of the totals slice (controller ruling 21); the alternative (the example only) would let
a decision silently cover positions nobody reviewed.

Adding a finding model is one entry in `ledger_finding_sources`. A test reads the project's graph and fails when a model
named `*_finding` is not listed (`tests/ledger_finding_models_listed.sql`; also the pytest
`test_every_finding_model_file_is_listed`).

**Identity across re-filings** (owner answer 2): a re-filed quarter gives the same finding when fund, period and block
match, because no block id holds the accession. A label reworded in a re-filing gives a block a new id (T6 ruling 19):
the old id's decisions become orphans with reason `id_changed` and the new id is listed beside them. They are not
carried to the new id; a person records the decision again. Equal numbers alone do not prove identity: the old
finding stays `not_produced`, not closed, even when candidates are listed.

Printed-total-row findings (`int_page_total_row_finding`) use the same schedule identity as block findings since the
final fix wave (2026-12-01): `entity:<members>`, `fund`, or the ordinal `schedule:<seq>` only as a fallback. All 205 ids
of that model changed then (none kept; count unchanged; every one has identity `fund`;
`scripts/totals/q_tf_2_total_row_ids_after.sql`). Before 2026-12-01 their id held the table ordinal, so a re-filing that
added or reordered a schedule changed them. The real store held no decision, so nothing was orphaned.

## Decisions

One JSON line per decision, keys sorted, exactly these keys:

| Key | Meaning |
|---|---|
| `decision_id` | sha256 over the other fields in the order `finding_id, check, cik, kind, class, fix_ref, by, at, seen, evidence, reason`, joined by the unit separator (character 31), an empty field as empty text |
| `finding_id` | the finding (`<check>:<id>`), produced by the last build when the decision was recorded |
| `check`, `cik` | copied from the finding |
| `kind` | `proposal`, `disposition`, `fix_recorded`, `check_repair_request` (seed `ledger_decision_kind`) |
| `class` | a disposition's class: `as_filed`, `not_applicable`, `informational` (seed `ledger_disposition_class`, production's three). On a proposal, the class it proposes (optional). Nothing else. |
| `fix_ref` | on a `fix_recorded` only: the commit or the rule id of the fix |
| `by` | `agent:<run id>`, `owner`, `check:<name>` (a deterministic check) or `judges:<run id>` (two agreeing judges; the harness sets it) |
| `at` | the date, `YYYY-MM-DD` |
| `seen` | the finding's `seen` text when decided, copied by the script, never typed |
| `evidence` | required on a disposition: a page citation (accession, page or row) or the name of a query that shows it. Optional otherwise (an agent's proposal lists the rows it relies on here). |
| `reason` | required: why |

The kinds:

- `proposal`: a proposed cause, kind of fix or class. It decides nothing and changes no data.
- `disposition`: refused for `fix_only` and `to_confirm`. For eligible findings it closes the finding with a class and evidence, while the finding's numbers stay the ones it saw.
- `fix_recorded`: a fix was made. The finding closes when a build no longer produces it.
- `check_repair_request`: the check misfires on this finding. It is NOT a disposition and does not close the finding;
  it clears only when the repaired check stops producing it (production's rule of 2026-11-04). Then its state is `resolved`,
  reason `check_repaired` (final fix wave, ruling 25, 2026-12-01; before, such a finding stayed `not_produced`, open, for
  good). While the finding is still produced it stays `check_repair_requested`, open.

Who may record what: an agent records proposals only. A person (`owner`) or a deterministic check (`check:<name>`) records
dispositions, fixes and check repair requests. The script and the tests refuse a decision that DECLARES `agent:` and is
not a proposal.

`judges:<run id>` (slice 7) records only a `disposition` or a `fix_recorded`, only for a check and outcome switched on in seed
`ledger_judge_check` on the decision's date (outcome `close` for a disposition, `fix` for a fix_recorded; `switched_on`
inclusive, `switched_off` exclusive), never closes a finding whose kind is not `disposable` or `disposable_citation`, and
never records a fix on a finding whose kind is not `fix_only` or `disposable_citation`. The seed starts with its header alone, so judges can record nothing
today. A line is added only on the owner's word, per check and outcome, after the test of the slice 7 spec section 7. A line is never
deleted: `verify` re-checks every stored decision against the dates, so a switched-off check gets a `switched_off` date and
older decisions stay valid. The script and `tests/ledger_decision_fields_valid.sql` enforce the same rules.

**`by` is self-declared.** Nothing checks who is calling: anyone who runs the record script can write `--by owner`. The
store records judgement; it does not authenticate it. So the rule "an agent only proposes" holds only if the agent cannot
choose `by`: an agent harness (T9) must set `--by agent:<run id>` itself and never pass the agent's own choice through.
Likewise a `check:<name>` identity comes from the harness that runs the check, not from an argument. The hash list
guards against accidental edits, not forgery: the hash has no key.

## How a decision is recorded

Only through the record script, from the repository root, with no dbt running (it opens the last build read-only):

    warehouse\.venv\Scripts\python.exe warehouse\ledger\record_decision.py record --finding-id <id> --kind proposal --by agent:<run id> --reason "<probable cause; proposed kind of fix>" [--evidence "<rows relied on>"] [--class <proposed class>]
    warehouse\.venv\Scripts\python.exe warehouse\ledger\record_decision.py record --finding-id <id> --kind disposition --class as_filed --by owner --evidence "<page citation>" --reason "<why>"
    warehouse\.venv\Scripts\python.exe warehouse\ledger\record_decision.py record --finding-id <id> --kind fix_recorded --fix-ref <commit> --by owner --reason "<what>"
    warehouse\.venv\Scripts\python.exe warehouse\ledger\record_decision.py record --finding-id <id> --kind check_repair_request --by owner --reason "<how it misfires>"
    warehouse\.venv\Scripts\python.exe warehouse\ledger\record_decision.py verify

`--dry-run` validates and prints the line without writing. The script refuses a finding id the last build did not
produce, a kind or class outside the lists, a disposition without evidence, an agent recording anything but a proposal,
a field holding the unit separator (character 31), the same decision twice, and any append to a store that fails
verification. `verify` checks the hash list and also runs the contract's rules on every line (a hand-written agent
disposition with a correct hash fails it). The script prints when the database it reads was last written: `seen` comes
from that build, and a stale build gives stale numbers (the script cannot tell whether the build matches the models).
Then `.\warehouse\dbt.ps1 build --select
path:models/ledger+` (or a full build) shows the new state.

**How an agent submits a proposal (T9).** The agent reads a finding (`ledger_finding`, and the finding model's own row
for the detail), works out a probable cause, and records one `proposal` with `by agent:<run id>`, the cause and the
proposed kind of fix in `reason`, the rows or page it relies on in `evidence`, and optionally a proposed `class`. It
changes no data: no model, rule, wrapper, seed or correction. A proposal never makes a finding `disposed`; a person or a
deterministic check reads it and records the decision.

## Append-only

The store is never edited. A changed mind is a new decision (the latest deciding decision wins). Three tests fail the
build (`tests/ledger_decision_hash_recorded.sql`, error): a line whose hash is not recorded (added by hand), a recorded
hash with no line (deleted), a line whose content no longer matches its hash (edited in place); also a hash recorded
twice. `tests/ledger_decision_fields_valid.sql` fails on a line with keys other than the contract's. The pytest
`test_committed_decisions_are_kept_unchanged` checks the store against the last commit and against `dev` where that
branch exists: each committed hash list is a prefix of today's and every committed line is still there. It skips only
when no such ref holds the hash list; a git that does not run fails it.

## States (`ledger_state`)

One row per finding id: every produced finding, and every finding id a decision names that is no longer produced. The
deciding decision is the latest recorded (`seq`, the hash list's order) decision of a deciding kind with that exact
finding id. A decision never applies to another finding id, even one with equal numbers.

| State | When | Closed |
|---|---|---|
| `open` | no decision | no |
| `proposed` | only proposals | no |
| `disposed` | the deciding decision is a disposition and its `seen` equals the finding's `seen` today | yes |
| `reopened` | the deciding decision is a disposition or a fix and its `seen` differs: the numbers changed | no |
| `check_repair_requested` | the deciding decision is a check repair request and the finding is still produced | no |
| `fix_recorded` | the deciding decision is a fix and the finding is still produced with the numbers the fix saw | no |
| `resolved` | no longer produced; listed in `ledger_orphan_decision` with `check_repaired` (the deciding decision is a check repair request) or `fixed` (a fix was recorded) | yes |
| `not_produced` | no longer produced without a recorded repair or fix; orphan reason `not_produced` or `id_changed`. Equal-numbers candidates may be another block or quarter, so they do not establish resolution | no |

The queue counts all proposals for audit. Only proposals matching current `seen` and recorded after the last deciding
decision await review. A cross-filing industry citation must still match each recipient, donor filing and borrowed industry.

**Carry-forward.** A disposition carries to every later build while the finding's `seen` text is unchanged: the same id
and the same numbers give `disposed` again with no new review. When the numbers change, the state is `reopened` and the
finding needs a new decision. Decisions for finding ids no build produced are listed, never dropped.

## Signatures (slice 6 S10b, 2026-12-15)

`seeds/class_value_rule_signed.csv` holds the owner's signatures of class rules: `int_field_classed` applies a candidate rule only
where its key is there. Its bytes are bound to the sha256 in `ledger/signature_hash.txt`; both are `-text` in `.gitattributes`.
`pytests/test_signature_and_observation_stores.py` fails when they differ. A signature is recorded only on the owner's word:

    .venv\Scripts\python.exe ledger\record_signature.py --rule-key <key> --signed-on <YYYY-MM-DD> --instruction "<the owner's words>"
    .venv\Scripts\python.exe ledger\record_signature.py --check

The script refuses a key that is not in seed `class_value_rule`, a key already signed, an empty instruction, and an instruction
that names a fund of the five; it appends one row and rewrites the hash. Like the decision store it guards against accidental
edits, not forgery. dbt test `class_value_rule_signed_or_pending` fails when a rule key with candidates is neither signed nor
behind an open pending-rule finding.

## Side observations (slice 6 S10c, 2026-12-15)

Something seen while working on something else. It is not a finding until confirmed. One JSON line per event in
`ledger/side_observations.jsonl`, keys sorted: `observation_id`, `state` (`to_confirm`, `confirmed`, `rejected`), `at`, `by`
(`orchestrator`, `owner`, `agent:<run id>`, `check:<name>`; self-declared), `cik` (a CIK, several joined by `;`, or `none`), `rows`,
`what`, `evidence`, `query`, `count`, `reason`, and `line_id` (sha256 over those fields in that order joined by chr 31). The raising
line holds cik, rows, what and evidence; `observation_id` is the first 16 hex characters of sha256 over its at, by and what. A
confirmation or rejection is a new line naming the id; no line is ever edited. The hash list orders the lines.

    .venv\Scripts\python.exe ledger\record_observation.py raise --by <who> --cik <cik> --what "<seen>" --evidence <path> [--rows "<rows>"]
    .venv\Scripts\python.exe ledger\record_observation.py confirm --id <id> --by agent:<run id> --query <path.sql>
    .venv\Scripts\python.exe ledger\record_observation.py reject --id <id> --by <who> --reason "<why>"
    .venv\Scripts\python.exe ledger\record_observation.py verify

Confirmation requires one row per match with a unique, nonblank `accession` and `context_id` pair or a unique
nonblank text `match_id`. Return the matching rows directly. A scalar count cannot identify them.
Confirmation is by a query only: the script runs it read-only on the last build and records its path and row count. It refuses a
confirmation with no query, with no row returned, or by the raiser. In the ledger, `int_side_observation_finding` holds one finding
per observation still `to_confirm` (kind `to_confirm`, no size: `ledger_finding_size.size_null_reason` = `not confirmed`). A
confirmed observation leaves that source and needs a normal finding or a proposed check (not built in slice 6); a rejected one
leaves it too. Both stay in the store. dbt test `ledger_side_observation_store_intact` checks the hashes and the contract.

## What is deliberately not here

- Sign-off. No acceptance check reads this ledger; production's ledger stays the one that drives sign-off.
- Any write to production: nothing here writes `data/`, production's decision store or its ledger.
- A judgement of whether a decision is right. The ledger records judgement; it does not make it. A recorded disposition
  can be wrong, and a `disposed` state means only that someone with the right to decide said so on these numbers.
- A tie of sums is consistency, not correctness: an open block finding says a sum did not tie, not which side is wrong.
