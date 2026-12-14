# Slice 6 S9, S10b, S10c: the status file, the signature hash, the side-observations store

Built 2026-12-15 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md` (S9, S10a, "Owner rulings, 2026-12-14
night", "Scope reset"). Spec: `docs/2026-12-11-slices-6-7-spec.md` 2.6, 2.7, 3.1. No new check was started. No signature and no
decision was recorded.

Basis for every count: `target/warehouse.duckdb` after the selective build below. Fair value orders the queue; it measures nothing
about error. Zero open findings would not mean the data is correct.

## 1. S10b: the signatures seed is hash-bound

| File | What |
|---|---|
| `ledger/signature_hash.txt` | New. Comment lines, then one line `<sha256>  seeds/class_value_rule_signed.csv`. Next to `decision_hashes.txt` |
| `ledger/record_signature.py` | New. The only writer of the seed and the hash file |
| `pytests/test_signature_and_observation_stores.py` | New. The real seed against its hash; the script on temporary copies |
| `tests/class_value_rule_signed_or_pending.sql` | New dbt data test: the S10a guard |
| `.gitattributes` (warehouse) | The seed and the hash file marked `-text` |

**The seed's bytes did not change.** It was already LF with a final newline (`git ls-files --eol`: `i/lf w/lf`). The first hash,
`ea0a582c5c080e87bc68dc699ff5d032f756634a9b4e397019fa70324b960650`, is of the file as it stood: the two rows R2b and R2a the owner
signed in session on 2026-12-14. The hash file's header says so. The seed keeps exactly those two rows.

Record a signature (from `warehouse/`, only on the owner's word):

    .venv\Scripts\python.exe ledger\record_signature.py --rule-key R3b --signed-on 2026-12-20 --instruction "<the owner's words, quoted>"
    .venv\Scripts\python.exe ledger\record_signature.py --check

It refuses: a key not in seed `class_value_rule`; a key already signed; an empty instruction; an instruction that is not ASCII on
one line or that names one of the five funds or writes its CIK (the seeds' fund-name pytest would fail); a bad date; any append to
a seed that fails `--check`. It appends `rule_key,owner,<date>,"Signed by the owner on <date>. The owner's instruction, quoted:
""..."""` with LF and rewrites the hash line. `--dry-run` writes nothing.

The pytest message when the seed and hash differ: "A signature is recorded only with ledger/record_signature.py, on the owner's
word; never edit the seed by hand".

**S10a guard: a dbt data test, not a pytest.** It needs the build (candidates and ledger state), and a dbt test is smaller than a
pytest that opens the database: it runs in every build and in the CI fixture. One row per fund and rule key with candidates in
`int_class_value_candidate` that is neither signed nor behind a pending-rule finding whose ledger state is not closed. Keys with no
candidates pass (seven `_unsure_basis` keys today). Passes today (0 rows).

**A conflict to rule on.** The plan lets the owner close a pending-rule finding with a "not signed" disposition. That closes the
finding while the key keeps candidates, and the guard then fails. The brief asked for an open finding, so the guard follows it; the
test's header says so. If "not signed" dispositions are used, either the key leaves the seed or the guard is amended.

## 2. S10c: the side-observations store

| File | What |
|---|---|
| `ledger/side_observations.jsonl`, `ledger/side_observation_hashes.txt` | New store and its hash list, `-text` |
| `ledger/record_observation.py` | New. The only writer |
| `models/ledger/stg_ledger_side_observation_hash.sql`, `stg_ledger_side_observation.sql` | Staging; an absent file gives no row |
| `models/intermediate/findings/int_side_observation_finding.sql`, `_side_observation.yml` | The finding source, kind `finding`, with a unit test |
| `tests/ledger_side_observation_store_intact.sql` | Hashes and contract, error |
| `dbt_project.yml` | Vars `ledger_side_observations_file`, `ledger_side_observation_hashes_file` |
| `ci/run_fixture_build.py` | The fixture passes paths that do not exist; the new source's ids are compared across two builds |

The name is `int_side_observation_finding` (no clash with `int_observation`, `int_observation_field`).

A line has exactly these keys, sorted: `observation_id`, `state`, `at`, `by`, `cik`, `rows`, `what`, `evidence`, `query`, `count`,
`reason`, `line_id`. `line_id` is sha256 over the first eleven joined by chr 31, as the decision store does. The **observation id is a
hash** (first 16 hex characters of sha256 over the raising line's date, raiser and text), not a counter: it is stable and cannot
collide between two writers. A state change is a new line naming the id; nothing is edited. `cik` is one CIK, several joined by `;`,
or `none` (an observation about a model, not a fund). Fund names are not used in the store (no test forbids them in `ledger/`; the
cik is used anyway).

Commands (from `warehouse/`):

    .venv\Scripts\python.exe ledger\record_observation.py raise --by orchestrator --cik 0001287750 --what "<seen>" --evidence <path> [--rows "<rows>"] [--query <proposed query>]
    .venv\Scripts\python.exe ledger\record_observation.py confirm --id <id> --by agent:<run id> --query scripts/<...>.sql
    .venv\Scripts\python.exe ledger\record_observation.py reject --id <id> --by <who> --reason "<why>"
    .venv\Scripts\python.exe ledger\record_observation.py verify
    .venv\Scripts\python.exe ledger\record_observation.py list

`confirm` runs the query read-only on `target/warehouse.duckdb` and records its path and the rows it returned. Refused: no query; a
query that returns no row (reject instead); a confirmer equal to the raiser; an observation that is not `to_confirm`. `reject`
needs a reason.

In the ledger: one finding per observation whose latest state is `to_confirm`, kind `to_confirm`, `seen` = the observation id.
Size: `ledger_finding_size` has one row per finding as before; for this source `size_basis` = `none`, `size_null_reason` = `not
confirmed`, positions and fair values null (macro entry keys `size_basis`, `size_null_reason`). A confirmed observation leaves the
source. **Turning it into a normal finding or a proposed check is not built here.** A rejected one leaves too; both stay in the
store.

### The first lines (2026-12-14 and 2026-12-15, raised by `orchestrator`)

| Id | Date | cik | Seen | Evidence | State |
|---|---|---|---|---|---|
| `927c0106424b87ad` | 12-14 | 0001287750 | Subordinated certificate at 2022-09-30: principal about 269.8bn against fair value about 1.12bn; in the X06 disposable group on the unfunded status | `docs/c9_owner_sign_off.md`; `docs/s6_checks_built.md` | to_confirm |
| `7849da003e25b4f2` | 12-14 | 0001837532 | Principal currency tagged KPW, 2024-06-30, FV about 141.7m | `docs/s4_reasons_design.md` | to_confirm |
| `083c4f7b0e19b42b` | 12-14 | 0001812554 | Seven rows print "12.00% (6.00% PIK)", meaning not established | `docs/s4_reasons_design.md` | to_confirm |
| `db27b7de900c0a37` | 12-14 | 0001803498 | 128 loans print an all-in rate such as "12.09% PIK" the reader does not read (C1b) | `docs/s4_reasons_design.md` Part C | **confirmed** |
| `30be5c5a8008a1f3` | 12-14 | 0001287750;0001837532 | 60 published positions made by corrections have no page row, so no page maturity | `docs/s1_maturity_design.md` 6.1; `q_s1_unplaced.sql` | to_confirm |
| `71d17db6c3411fbc` | 12-14 | 0001287750;0001803498 | No restricted-security footnote status read; not checked whether they file none | `scripts/slice6/q_s2_status_codes.sql` | to_confirm |
| `70b8dc88e8241891` | 12-15 | 0001287750 | 188 rows, no decided role, no term fact, about 5,306.7m filed FV on the latest date | `docs/s5_s6_ledger_entry_built.md`; `q_s7pre_unresolved_rows.sql` | to_confirm |
| `10edc5b62ecbceaa` | 12-15 | none | `wh_fact_observation` has no column saying whether an industry is printed or borrowed | `docs/s5_industry_fill_built.md` | to_confirm |
| `213ce257904b6a86` | 12-15 | 0001803498;0001812554 | Two block layout counts above their recorded count since 2026-12-11, still warning | `docs/s7_s8_built.md` section 5; `q_s7_block_rise.sql` | to_confirm |
| `290e9f42b94d4602` | 12-15 | 0001838126 | 272 rows in the X06 disposable group on an unfunded status nothing checks | `docs/s5_s6_ledger_entry_built.md`; `q_s7pre_x06_split.sql` | to_confirm |

Observation 4 was confirmed by this task's agent (`agent:s9-s10-build`, not the raiser) with
`scripts/slice6/q_s10c_obs04_c1b.sql`: the detail rows of the existing absent-rate finding (group `all_in_printed_not_read`, C1b)
for that fund. It returned 128 rows, the count observed. It is already a fix-only ledger finding, so it needs no new one. 9
observations stay `to_confirm`.

Dates: the brief's 2026-12-14 and 2026-12-15 were assigned per the document each observation comes from. The machine date was
2026-12-14; the confirmation was recorded with `--at 2026-12-15` to match the slice's dating.

## 3. S9: the status file

| File | What |
|---|---|
| `scripts/ledger_status.py` | New. Writes `docs/ledger_status.md`; `--check` exits 1 when the file differs |
| `docs/ledger_status.md` | New, generated, `-text` |
| `models/ledger/ledger_finding_attribute.sql` | New. field, reason or group, kind per finding, from three optional display keys added to each entry of macro `ledger_finding_sources` |
| `models/ledger/ledger_queue.sql` | New. `ledger_state` with attribute, size and `next_step`; one unit test |
| `tests/ledger_queue_one_per_finding.sql` | New. One attribute row per finding, one queue row per state row, kinds in the list |
| `pytests/test_ledger_status.py` | New. `--check`, skipped when the database is absent; three formatting tests that run anywhere |

Regenerate, from `warehouse/` after a build, with no dbt running:

    .venv\Scripts\python.exe scripts\ledger_status.py
    .venv\Scripts\python.exe scripts\ledger_status.py --check

What it reads: `ledger_queue`, `int_side_observation_finding`, `int_unresolved_reason`, `int_observation` and the seed table
`class_value_rule` from the build (each model declares the script in `config.meta.outside_readers`); `docs/s10a_owner_items.csv`;
the wrapper copies `wrappers/<cik>.json` for fund names. **Fund names come from the wrapper copies' `entity_name`, not from
`dim_fund`**, which is a production mart. The file states the build by finding count, latest report date and the md5 of the sorted
finding ids; no run time. Written twice: byte-identical (sha256 of the second run equal to the first; `cmp` found no difference).

`next`: `none` when closed; `owner` for kind owner and to_confirm, or for any kind but fix_only when a proposal waits; `agent` for
fix_only, and for everything else with no proposal (disposable kinds and the ten older sources, which carry no kind).

The **pytest skips when `target/warehouse.duckdb` is absent**, with that reason. So in CI the file is not checked: a stale file is
caught only where the build's database exists. The formatting tests run everywhere.

### Header numbers of the first file

| State | Findings |
|---|---|
| open | 488 |
| every other state | 0 |

| Kind | Findings (all open) |
|---|---|
| owner | 20 |
| to_confirm | 9 |
| fix_only | 80 |
| disposable | 35 |
| disposable_citation | 31 |
| none (ten older sources) | 313 |

| Next | Findings |
|---|---|
| owner | 29 |
| agent | 459 |
| none | 0 |

- Rows in `unexplained`: 0 values on 0 positions.
- Published positions with any unresolved field: 1,492 of 63,784.
- Groups closed by a disposition on a reason: 0 (no decision recorded).
- Rows left over with the reason each resisted: none yet.
- Waiting on the owner: 20 pending-rule findings; 65 open or unclear items from `s10a_owner_items.csv` not already in the ledger
  (those whose `in_ledger` starts with "partly" are shown); 9 side observations to confirm.

### The ten largest open findings (USD m, fair value on the finding's own latest date)

| # | cik | Check | Group | Kind | FV latest | FV all |
|---|---|---|---|---|---|---|
| 1 | 0001803498 | concept_set_changed | concepts_changed | disposable | 73,397.8 | 73,397.8 |
| 2 | 0001803498 | concept_set_changed | concepts_changed | disposable | 68,763.6 | 68,763.6 |
| 3 | 0001803498 | block | layout_not_described | - | 62,292.2 | 68,561.9 |
| 4 | 0001803498 | block | layout_not_described | - | 45,606.7 | 139,058.5 |
| 5 | 0001812554 | concept_set_changed | concepts_changed | disposable | 35,500.4 | 35,500.4 |
| 6 | 0001287750 | concept_set_changed | concepts_changed | disposable | 29,484.8 | 29,484.8 |
| 7 | 0001287750 | concept_set_changed | concepts_changed | disposable | 27,130.3 | 27,130.3 |
| 8 | 0001812554 | concept_set_changed | concepts_changed | disposable | 26,379.0 | 26,379.0 |
| 9 | 0001837532 | concept_set_changed | concepts_changed | disposable | 26,035.7 | 26,035.7 |
| 10 | 0001837532 | concept_set_changed | concepts_changed | disposable | 25,775.1 | 25,775.1 |

The top of the queue is concept-set changes (a whole filing's fair value, a prompt to look) and undescribed layouts (a fund-level
total). That is what fair value as a sort key gives; it says nothing about how wrong anything is.

## 4. The ledger before and after (`scripts/slice6/q_s9_ledger_ids.sql`; before list `s9_ledger_ids_before.tsv`)

| Source | Before | After |
|---|---|---|
| the 26 sources that existed | 479 | 479 |
| `int_side_observation_finding` | - | 9 |
| **All** | **479** | **488** |

**Id check: passed.** 0 ids missing after; for every one of the 26 older sources the md5 of the sorted ids is the same before and
after, and so is the md5 of ids with their `seen` (`q_s7_ledger_md5.sql`, run before and after). All ids: before
`ca611de1f6917a2fa7bda8ce2c1a7781`, the same 479 after. 9 new ids, all side observations.

The macro change (three display keys on every entry, two size keys on the new one) does not touch `ledger_finding`'s columns, ids,
summaries or `seen`.

## 5. Runs

| Run | Result |
|---|---|
| `dbt parse` | ok |
| `dbt build --select stg_ledger_side_observation_hash+ path:models/ledger path:tests/class_value_rule_signed_or_pending.sql path:tests/ledger_finding_models_listed.sql --exclude-resource-type unit_test` | PASS=63 WARN=0 ERROR=0 SKIP=0 TOTAL=63 |
| Unit tests of `models/ledger` and `models/intermediate/findings` | PASS=32 WARN=0 ERROR=0 (first run 1 failure: my own wrong expectation in `ledger_queue_next_step`, row q9; fixed in the test, not the model) |
| `record_signature.py --check` | matches its recorded hash |
| `record_observation.py verify` | 11 lines, 11 recorded hashes, 0 problems |
| `scripts/ledger_status.py`, twice, then `--check` | byte-identical; current |
| `scripts/model_map.py`, then `--check` | 286 models, problems 0; current |
| `pytest pytests -q` | 786 passed (763 before; 23 new: 16 in `test_signature_and_observation_stores.py`, 5 in `test_ledger_status.py`, 2 in `test_text_models_no_production.py`) |
| CI fixture build (`ci/run_fixture_build.py`, new empty folder) | exit 0, "fixture build passed". Build PASS=2039 WARN=1 ERROR=0 TOTAL=2040 (the one standing warning, as at S7); empty run PASS=2; unit tests and drift PASS=210; second build PASS=215. Ids identical across two builds for all compared models; `int_side_observation_finding` 0 ids (no fixture store: the absent-store path works). `ci_fixture_expected_ledger` unchanged and passing |

The refusals asked for are pytests on temporary copies: a signature with no instruction, an unknown key, a key already signed, a fund
name, a tampered seed (CRLF, and one changed character) failing `--check` and blocking signing; self-confirmation, confirmation with
no query, a query returning no row, a rejection without a reason, a hand-edited, deleted or added line.

## 6. Deviations and choices

- **`.gitattributes`: the decision files were not marked `-text`**, though the plan says they were. Marked now
  (`ledger/decisions/*.jsonl`, `ledger/decision_hashes.txt`); both hold no decision, so no bytes change.
- S10a guard is a dbt data test (section 1), and it follows "open finding" from the brief, which conflicts with a "not signed"
  disposition (section 1).
- `ledger_queue` and `ledger_finding_attribute` are two new ledger models the brief did not name. The status script would otherwise
  have to read all 27 finding models; this keeps its readers to five and lets `next` be unit-tested.
- The older ten sources carry no kind; the file shows `-` and `next` = agent. I did not assign them kinds.
- The owner items with `in_ledger` "partly ..." are shown in (b) as not already in the ledger; "yes (planned)" items are left out.
- `cik` in the store may hold several CIKs or `none`, so `ledger_finding.cik` for these findings is not always one fund.
- `ledger/README.md` gained two sections (signatures, side observations) and rows in its tables.

## 7. Not run, limits

- No full build (the next task). Upstream models were not rebuilt; none changed.
- The full data-test run on the real build was not repeated; the selective build ran every ledger test and the new ones.
- The store is only as good as what is entered. An observation is not a finding until confirmed, and its text is the raiser's
  reading of a document. Confirming observation 4 shows only that the existing finding holds 128 rows, not that the page prints
  what the observation says.
- The owner items come from documents read on 2026-12-14; their counts are not recomputed and may be stale.
- `by` is self-declared in both scripts. The hashes guard against accidental edits, not forgery.
- No page was read. No production file was read or written. No paid model call. Nothing committed.
