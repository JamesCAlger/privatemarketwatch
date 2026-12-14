# Slice 6 S5: industry on rows under a heading that is not an industry; fill traceability

Built 2026-12-15 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md`, "Owner rulings after S1 to S3"
(industry on rows under a heading that is not an industry; issuer identity; fill traceability) and "Scope reset". No new check was
started.

Basis for every count: `target/warehouse.duckdb` before (a file copy taken at the start, in the session's scratch folder, deleted at
the end) and after the selective build below. Queries: `scripts/slice6/q_ind_*.sql`, run read-only from `warehouse/` with
`scripts/slice5/run_sql_db.py`. No page was read. A borrowed industry is not a printed one.

## 1. What changed and where

| File | What changed |
|---|---|
| `seeds/industry_heading_kind_fill.csv` (+ `_seeds.yml`) | New. The rule as data: kind, may_fill, bucket_label, note. One row per non-industry heading kind |
| `models/intermediate/industry/int_industry_read_ungraded.sql` | Reads the seed. A row under a kind with may_fill false is not filled (`fill_empty_reason` `not_filled_<kind>`) and gets `industry_bucket`. `fill_from_accession` set on every fill |
| `models/intermediate/industry/int_industry_corrected.sql` | Carries `industry_fill_source`, `fill_from_accession`, `industry_bucket` (null where an applied correction sets the value) |
| `models/observation/int_observation_field.sql` | `industry_filled` on a filled row under a non-industry heading has status `filled_from_issuer` |
| `seeds/observation_status.csv` | `int_industry_corrected,filled_from_issuer,has_value` |
| `models/intermediate/industry/int_industry_fill_donor.sql` | New. One row per filled position and donor |
| `tests/int_industry_fill_donor_complete.sql` | New. Every filled position has a donor and a source filing; every donor carries the filled value; no donor row on an unfilled position; no donor twice |
| `tests/industry_heading_kind_fill_bucket.sql` | New. A bucket label exactly where may_fill is false |
| `models/intermediate/findings/int_industry_fill_other_filing_detail.sql`, `_finding.sql` | New finding source (section 5) |
| `seeds/check_group.csv` | One group: `industry_fill_other_filing`, `not_industry_heading_other_filing`, disposable_citation |
| `macros/check_draft.sql`, `macros/ledger.sql` | One entry each (the ledger entry sized) |
| `_industry_read.yml`, `_industry_correction.yml`, `_observation.yml`, `_check_findings.yml` | Entries, column docs, a relationships test (every kind in the seed), five new unit tests, seed input added to two existing unit tests, new column added to the mocks of six existing unit tests |
| `dbt_project.yml` | Two ceilings moved (section 6), each with a dated comment |
| `pytests/test_text_models_no_production.py` | Donor model added to the printed-industry production guard; new check added to the finding guards |
| `ci/run_fixture_build.py` | The new finding's ids compared across two builds |
| `ledger/README.md` | One clause in the `seen` table |
| `docs/MODEL_MAP.md` | Regenerated (276 models) |

Not changed: the fill order (same filing, then nearest other filing), the name match, `industry_text`, the read's `status`, any
wrapper, the signatures seed, the ledger decisions and their hash file, `data/`, `pipeline/`, root `scripts/`. No test was deleted or
weakened.

## 2. The bucket: representation chosen

- **Rule as data.** `seeds/industry_heading_kind_fill.csv`, keyed on the heading's kind, never the fund:

| kind | may_fill | bucket_label | why |
|---|---|---|---|
| commitments | true | | owner: keep the issuer's industry |
| structured_finance | false | Structured finance | owner: not filled, own bucket |
| vehicle_or_financing | false | Vehicles and financing | owner: not filled, own bucket |
| cash, joint_venture, section | true | | not ruled; behaviour unchanged (none is filled today) |

- **On the industry models:** a column `industry_bucket` (the label) on `int_industry_read_ungraded`, `int_industry_read` and
  `int_industry_corrected`.
- **In the observation table:** no new field. The `reason` of both industry rows is already `not_industry_kind`
  (`structured_finance`, `vehicle_or_financing`), unchanged; the label comes from the seed. This is the smallest form: no cell of
  `int_observation_field` moved for it.
- I named the vehicle bucket "Vehicles and financing", not "Financing": the same kind covers Ares "Investment Funds and Vehicles" (228)
  and Apollo "Special Purpose Entity". The label is one seed cell; the owner can rename it.
- Limit: `wh_fact_observation` has no bucket column (it holds values only). A mart consumer cannot show the bucket without the long
  table. See observations.

## 3. Before and after

### Fills under a non-industry heading (`q_ind_fills.sql`, `q_ind_kinds.sql`)

| Fund | Kind | Fill source | Before | After |
|---|---|---|---|---|
| Blue Owl | commitments | same filing | 2,230 | 2,230 (kept) |
| Blue Owl | commitments | other filing | 13 | 13 (kept, a finding) |
| BCRED | structured_finance | other filing | 123 | 0 (not filled) |
| Apollo | vehicle_or_financing | other filing | 14 | 0 (not filled) |
| **All** | | | **2,380** | **2,243** |

`fill_from_accession` is now set on all 2,253 fills of the five funds (2,230 same filing, 23 other filing); before, on the 160
other-filing fills only.

### What else carries the two kinds (all five funds)

| Kind | Fund | Positions | Filled before | Filled after | Bucket after |
|---|---|---|---|---|---|
| structured_finance | BCRED | 133 | 123 | 0 | 133 |
| structured_finance | HPS | 270 | 0 | 0 | 270 |
| vehicle_or_financing | Ares | 228 | 0 | 0 | 228 |
| vehicle_or_financing | Blue Owl | 111 | 0 | 0 | 111 |
| vehicle_or_financing | Apollo | 24 | 14 | 0 | 24 |
| vehicle_or_financing | HPS | 30 | 0 | 0 | 30 |

Only the 137 lose a value. Beyond them, on the industry models only (`q_ind_read_moved.sql`): the 659 rows of these kinds that were
already empty change `fill_empty_reason` from `no_issuer_under_an_industry` to `not_filled_<kind>` (the rule, not the missing donor, is
now why they are empty), and all 796 carry a bucket. Neither column is in the observation table or the mart.

### Cells of `int_observation_field` that moved (`q_ind_cells_moved.sql`)

| Field | Fund | Cells | What moved |
|---|---|---|---|
| industry_filled | BCRED | 123 | value and rule id emptied; status not_industry (absent), reason structured_finance, unchanged |
| industry_filled | Apollo | 14 | value and rule id emptied; status, reason unchanged |
| industry_filled | Blue Owl | 2,243 | status not_industry -> filled_from_issuer, class absent -> has_value; value, reason, rule unchanged |
| gics_sector, gics_industry_group | BCRED, Apollo | 137 each | mapped -> no_industry, has_value -> absent; value and rule emptied |
| gics_sub_industry | BCRED | 123 | the same |
| gics_sub_industry | Apollo | 14 | mapped -> no_industry, rule emptied; the value was already empty (the rule names no sub-industry) |

Nothing else moved: no other field, fund, reason, correction id or grade; no row added or dropped. `industry_text` did not move.

### `wh_fact_observation` (`q_ind_mart_moved.sql`)

`industry_filled` and the GICS columns moved on BCRED 123 rows (sector, group, sub-industry) and Apollo 14 rows (sector, group).
`industry_as_filed` moved on none. Rows and fair value per fund are equal before and after:

| Fund | Rows moved | Fair value before = after |
|---|---|---|
| Ares | 0 | 432,556,100,000 |
| BCRED | 123 | 994,081,427,000 |
| Blue Owl | 0 | 385,502,478,000 |
| Apollo | 14 | 231,918,627,000 |
| HPS | 0 | 218,346,901,000 |

## 4. Donors (`q_ind_donors.sql`)

| Fund | Fill source | Filled positions | Donor rows | One donor | Several | Most |
|---|---|---|---|---|---|---|
| Blue Owl | same filing | 2,230 | 2,972 | 1,610 | 620 | 5 |
| Blue Owl | other filing | 13 | 20 | 8 | 5 | 4 |
| Ares | other filing | 10 | 22 | 4 | 6 | 3 |
| **All** | | **2,253** | **3,014** | **1,622** | **631** | |

72 pct of filled positions borrow from one donor, 28 pct from several (all of one industry, as the fill requires). Test
`int_industry_fill_donor_complete` passes: every filled position has a donor and a source filing; every donor carries the value.

## 5. The new finding

- Source `int_industry_fill_other_filing_finding` over `int_industry_fill_other_filing_detail`. A detail row: a published position
  with `not_industry_kind` set and `industry_fill_source` `issuer_other_filing`. The condition names no fund and no kind; the seed
  decides which kinds can reach it (commitments today).
- One finding per fund. Id `md5('industry_fill_other_filing' | cik | group_id)`, first 16 characters.
- seen: group id, version, md5 of the sorted positions (a disposition reopens when a position joins or leaves, as for the tag-only
  statuses). Kind disposable_citation (the page shows the issuer's industry in the filing the value came from). Sized.
- Today: one finding, Blue Owl, 13 positions, id `int_industry_fill_other_filing_finding:9f1fdda42b06d99f`. Fair value latest
  -0.09 m, all dates -4.70 m (unfunded commitment rows carry small negative values).
- Same-filing fills are not a finding (owner).
- **Other-filing fills on rows with no heading at the level:** 10 (Ares, 2026-06-30, status `no_heading_at_level`). Not the same
  case (no non-industry heading), so no finding was added. They are already in the ledger: unresolved-value finding
  `int_unresolved_value_finding:2d1d5f5f766a83ad` (Ares, industry_filled, no_heading_at_level, exactly these 10 positions).

## 6. Counts and ceilings that moved

| Where | Before | After | Cause |
|---|---|---|---|
| `industry_filled_missing_max` BCRED | 71 | 194 | ruling 3: 123 structured finance rows not filled |
| `industry_filled_missing_max` Apollo | 30 | 44 | ruling 3: 14 "Financing" rows not filled |
| `cmp_industry_max` Apollo sector non_industry_section | 0 | 14 | ruling 3: the 14 rows lost their text sector; production holds one (agree -> only_production) |
| `cmp_industry_max` Apollo industry_group non_industry_section | 9 | 14 | the same; 5 of the 14 had agreed on the group |

Inside `cmp_industry`, without a ceiling change (`q_ind_cmp_moved.sql`): BCRED industry_filled, sector, group, sub-industry: 123 rows
each moved differ -> only_production, cause non_industry_section unchanged (164 per field before and after). Apollo industry_filled:
14 moved differ -> only_production, cause correction unchanged (24). `int_industry_gics`: BCRED mapped 15,459 -> 15,336 and
no_industry 71 -> 194; Apollo 8,054 -> 8,040 and 30 -> 44. `industry_gics_unmapped_max` unchanged (no unmapped row moved).

Other readers that moved, no test on them changed: `int_industry_fund_period_share` filled and text-sector shares fell on 2 BCRED
dates (2022-09-30 0.9601 -> 0.9538; 2022-12-31 0.9553 -> 0.9478) and 9 Apollo dates (at most 0.0035); the production-sourced mart
`fact_observation` (not edited) shows `wh_industry_filled` empty on the same 137 rows.

## 7. Ledger and id check (`q_ind_ledger_ids.sql`)

| | Before | After |
|---|---|---|
| Findings | 468 | 469 |
| Ids before missing after | | 0 |
| New ids | | 1 (`int_industry_fill_other_filing_finding`) |
| `seen` changed on a kept id | | 0 |
| md5 of the sorted 468 ids | fc74c2c6fb66c672686de0f11ced831e | fc74c2c6fb66c672686de0f11ced831e |

**Id check: passed.** Every source's sorted id list has the same md5 before and after. `int_industry_finding` keeps its 9 ids and
`seen`: it reads printed industries and blocks only, never the fill.

## 8. Runs

| Run | Result |
|---|---|
| `dbt parse` | ok |
| Selective build `industry_heading_kind_fill+ check_group+ observation_status+ int_industry_read_ungraded+` and the three named tests, no unit tests, first run | ERROR=1: `industry_filled_missing_fund_ceiling` 2 (BCRED, Apollo; expected, section 6), 309 skipped |
| Same, after the ceiling | PASS=358 WARN=7 ERROR=1 TOTAL=366: `baseline_cmp_industry_above` 2 (Apollo sector, group; expected, section 6). The 7 warnings are the standing ones (five `one_*`, `fund_quarter_without_positions` 6) and `baseline_cmp_industry_moved` 2 |
| `dbt test --select cmp_industry`, after the ceiling | PASS=15 WARN=0 ERROR=0 |
| Same selective build, final run | PASS=360 WARN=6 ERROR=0 SKIP=0 TOTAL=366 (the six standing warnings: five `one_*` at their baseline numbers, `fund_quarter_without_positions` 6) |
| Unit tests of the industry and observation folders, the new finding detail, cmp_industry, industry held and freshness | PASS=26 WARN=0 ERROR=0 |
| `scripts/model_map.py`, then `--check` | 276 models, problems 0; current |
| `pytest pytests -q` | 758 passed |
| CI fixture build (new empty folder) | exit 0, "fixture build passed". Build PASS=2006 WARN=6 ERROR=0 TOTAL=2012 (was 1982 / 1988: the new seed, models and tests); empty run PASS=2; unit tests and drift PASS=206 (was 201: five new unit tests); second build PASS=207. The new finding's ids are compared across two builds, but the fixture has no fill, so it compares two empty lists and proves nothing yet |

## 9. Observations (not built)

- **Ruling 4 not applied to 10 Ares fills (stop and report).** The 10 Ares rows of 2026-06-30 with no heading at the level carry an
  industry from another filing and keep status `no_heading_at_level` (class unresolved). Giving them `filled_from_issuer` would make
  them has_value, remove them from `int_unresolved_reason`, and drop ledger finding `int_unresolved_value_finding:2d1d5f5f766a83ad`
  (it holds exactly these 10). That changes a ledger id, which the brief forbids. The status change is applied only to fills under a
  non-industry heading (`not_industry`, `label_not_industry`). Owner question: should a fill on a row with no heading read as a fill
  (and the unresolved finding close), or stay unresolved until the heading is read?
- `wh_fact_observation` carries no bucket and no fill source; a mart reader cannot tell a borrowed industry from a printed one, nor
  show "Structured finance". A column would be a mart change.
- The 2,243 Blue Owl commitment rows: 620 of the same-filing fills borrow from several donor positions. All carry one industry, but a
  donor under a wrong heading would pass the value on. Nothing checks donors beyond the fill's own rule.
- Kinds `cash`, `joint_venture`, `section` are not ruled; the seed keeps the fill for them. None is filled today.
- The vehicle bucket label is my choice ("Vehicles and financing"); the owner may prefer "Financing".

## 10. Deviations

- Ruling 4 applied to fills under a non-industry heading only; the 10 Ares no-heading fills are held back (section 9).
- Bucket label "Vehicles and financing" instead of the brief's example "Financing".
- `fill_empty_reason` changed on 659 already-empty rows of the two kinds (the rule now names why they are empty). Not in the
  observation table or the mart.

## 11. Not run, limits

- No full build. The selective build covered the changed seeds and models and all their downstream (comparison, observation, ledger,
  marts). Nothing upstream changed.
- No page was read. The fill matches the issuer's name, case-folded, until slice 9 builds an issuer id (spec 2.12): a renamed issuer
  is a different issuer, two issuers with one name are one.
- A borrowed industry is not a printed one, and the status `filled_from_issuer` says so; nothing shows the borrowed industry is right.
- No comparison with production beyond the existing `cmp_industry`. No paid model call. Nothing committed.
