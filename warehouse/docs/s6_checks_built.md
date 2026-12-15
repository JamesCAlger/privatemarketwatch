# Slice 6 S6a and S6: page against tag, and the design checks (not yet in the ledger)

Built 2026-12-14 on `warehouse-slice-6`, not committed. Plan: `docs/2026-12-11-slice-6-plan.md` (S6, S6a and the owner rulings).
Basis for every count: `target/warehouse.duckdb` after the two selective builds below (2026-12-14). Queries: `scripts/slice6/q_s6a_*.sql`
and `q_s6_*.sql`, run read-only from `warehouse/` with `scripts/slice5/run_sql_db.py`. "Latest" is each fund's own latest report date
with a published position. Fair value is a sort key, not a measure of error.

A count is a count. No page was read by a person: "the page prints" means what our page layer and printed-rate read hold. A check
that finds nothing does not show the values are right.

## Part 1. S6a: the page takes precedence over the tag

### What was built

| File | What it is |
|---|---|
| `models/intermediate/class/int_rate_page_over_tag.sql` | The reading rule. One row per published position of two cases, on the all-in rate. Decides `page` or `not_applied` with a reason |
| `models/intermediate/class/_rate_page_over_tag.yml` | Entry (kind `pipeline`), column tests, two unit tests |
| `tests/int_rate_page_over_tag_rules.sql` | One row per position; a decided value is the page number and its cash leg; a `tags_differ` page number is one of the tags; no value where not decided; no decided page number from a name column |
| `tests/int_rate_page_over_tag_pinned.sql` | Decided rows per fund and reason, pinned (var `rate_page_over_tag_pin`) |

Changed: `int_field_classed.sql` (a third reading rule in its overlay: only decided rows are carried, on `interest_rate` and
`interest_rate_cash`), `tests/int_field_classed_reading_rule_applied.sql` (holds the new rows to their model, like the spread rows),
`int_observation_field.sql` (header only: the kind is `all_in` where any `int_field_classed` rule applied, which was already the code),
`_text_class.yml` (accepted reasons; the old unit test gets an empty input), `_spread_reading.yml` (the same), `dbt_project.yml` (the pin).
Not changed: `class_value_rule_signed.csv`, `macros/ledger.sql`, wrappers, decisions, production marts.

### The rule

The page number is `int_text_rate_read.all_in_rate`: the ACCEPTED printed-rate read. It reads only cells of columns a `rate_column` rule
names. A proposed read (`int_text_rate_proposed`, `int_text_check_number_tag`) is never read (a pytest checks this). Two cases:

| Case | When |
|---|---|
| `printed_wins` | The read's all-in status is `printed_wins_over_tag` (a `rate_printed_wins` rule covers the row), and the corrected all-in rate is the tag (normalised, kind all_in, no correction) |
| `tags_differ` | The corrected all-in rate is unresolved with reason `values_differ` (two rate tags disagree), and the read holds a printed all-in rate (`read_no_tag`). The page must equal one of the tags |

Both need the fund's reading `rate_is_all_in` and no cash-pay tag, so the cash leg is derived as `rate_reading` derives it: the page less
the PIK rate, or the page where no PIK rate is a value. Not applied, with a reason, in this order: a read cell in the issuer or instrument
column of the fund's page name rule (`page_in_name_column`); a whole-coupon PIK number (`page_is_pik_coupon`); a second PIK figure (the
read's PIK status conflict or differs: `second_pik_figure`); a PIK printed and not tagged (`pik_printed_not_tagged`); page x 100 or
page / 100 equal to a tag (`scale_misprint`); a `tags_differ` page that is no tag (`page_matches_no_tag`); PIK above the page
(`pik_above_page`). Must-not unit tests: a number only a proposed rule reads; a printed 0.0725 against a tagged 7.25; a second PIK
figure; the page number in the issuer column; a page that matches neither tag; a correction; a cash-leg fund; a cash-pay tag.

Not applied today: 0 rows (every candidate is decided).

Scope, as the brief set it: the accepted pairs with status `differs_from_tag` (31 of the 47 in `s4a_spread_rule_built.md`) are not in the
rule. All 31 already publish the page number through a row correction. A new one would not be applied by this rule; it shows in check 2
as `accepted_read`.

### What moved (`q_s6a_cells_moved.sql`, against a file copy of the database taken before the build)

Every cell of `int_observation_field` was compared (value, status, status class, reason, rule id, correction id). 30 cells moved, all on
the 10 expected positions, all rate fields. Nothing else moved.

| Fund, date | Position | All-in before | All-in after | Cash after | Reason after | Rule |
|---|---|---|---|---|---|---|
| BCRED, 2022-09-30 | i0e7aaab3... | 8.74 | 8.88 | 8.88 | `printed_wins_over_tag` | b449b0e9e0fbbf0f |
| BCRED, 2022-09-30 | i4da4e708... | 9.83 | 8.63 | 8.63 | same | same |
| BCRED, 2022-09-30 | i5389d4b5... | 5.84 | 6.87 | 6.87 | same | same |
| BCRED, 2022-09-30 | i6e93beb0... | 7.17 | 8.42 | 8.42 | same | same |
| BCRED, 2022-09-30 | i8011b6f7... | 8.88 | 6.87 | 6.87 | same | same |
| BCRED, 2022-09-30 | i9ff5b566... | 8.42 | 8.74 | 8.74 | same | same |
| BCRED, 2022-09-30 | ia5333ca0... | 7.78 | 9.83 | 9.83 | same | same |
| BCRED, 2022-09-30 | id3308d2c... | 8.63 | 5.84 | 5.84 | same | same |
| BCRED, 2022-09-30 | id7ba9378... | 6.87 | 7.17 | 7.17 | same | same |
| Ares, 2025-06-30 | c-32 | unresolved | 9.80 | 6.80 (PIK 3.00) | `page_chooses_tag` | 472f489a0de92a93 |

- BCRED: the cash leg moved with the all-in rate (no PIK on these rows); the kind stays `all_in`. Before, the reason was `applied` and
  `cash_equals_all_in` under rule 58197630000fdc3d. The nine tagged values are the nine printed values in another order: the shifted tags
  the `rate_printed_wins` rule was written for.
- Ares c-32: the two tags are 9.80 and 10.05; the Coupon column prints 9.80. Interest rate, cash leg and kind go from unresolved to
  normalised. The cash leg is stored as 6.800000000000001 (9.8 - 3.0 in floating point, as `rate_reading` computes it).
- Per field and status class: `interest_rate`, `interest_rate_cash` and `interest_rate_kind` unresolved -1, has_value +1 each.

### What it did to the ledger (`q_s5_ledger_ids.sql`, `q_s6a_ledger_gone.sql`)

383 findings before, 380 after. All 380 ids present after were present before, unchanged; no new id. Three findings are no longer
produced: the `int_unresolved_value_finding` groups (Ares, `values_differ`) for `interest_rate`, `interest_rate_cash` and
`interest_rate_kind`. Their one position is c-32, which S6a resolved. Ids gone: `345d21292400b1cd`, `675b74ed37d0f2ad`,
`da519cfde813535d`. No decision names them. Every other source's id list md5 is identical to before.

## Part 2. S6: the checks, built as draft findings (not in the ledger)

### How they are built

| File | What it is |
|---|---|
| `models/intermediate/findings/int_<check>_detail.sql` (9) | The rows: one per flagged position (one per fund and date for a fund-level check) |
| `models/intermediate/findings/int_<check>_finding_draft.sql` (9) | The draft finding: one per fund and check, and field, group or date where it applies |
| `macros/check_draft.sql` | `check_draft_sources` (the list), `check_draft_finding` (id, size, example), `rate_legs_failures` (shared with `int_rate_legs_check`) |
| `seeds/check_group.csv` | Groups: id, version, suggested kind, source of the condition, description |
| `models/intermediate/findings/_check_findings.yml` | Entries (kinds `finding_detail`, `finding`), column tests, ten unit tests |
| `tests/check_draft_findings_cover_detail.sql` | Every detail row in exactly one finding; positions match; groups in the seed; ids unique |
| `pytests/test_text_models_no_production.py` | Four new tests: no production read; each draft reads its own detail; drafts held out of the ledger; S6a reads only the accepted read |
| `dbt_project.yml` | Vars `check_rate_min`, `check_rate_max`, `check_value_ratio`, `check_unfunded_words`, `check_principal_max`, `check_equity_shares_min_share` |

- **Why `_finding_draft`, not `_finding`.** The ledger's structural test (`ledger_finding_models_listed`, and the pytest
  `test_every_finding_model_file_is_listed`) fails on any `*_finding` model not in `ledger_finding_sources`. The brief forbids editing
  `macros/ledger.sql`. So the drafts carry another suffix. To enter the ledger: rename to `int_<check>_finding` and add one entry each.
- **Id.** `md5(check | cik | keys)`, first 16 hex characters. Keys: field and group, or report date and group. No accession, count or row.
- **Size** on every draft: `positions`, `latest_report_date`, `fair_value_latest` (on the finding's own latest date), `fair_value_all`.
- All read `int_observation` / `int_observation_field` and the filing (`stg_filed_fact`, `int_field_read`'s unit, `int_label`, the text
  reads). None reads production's values, ids or files (pytest).
- `int_rate_legs_check` now calls the macro. Same SQL, same output; its unit test and data test pass.

### Counts (`q_s6_summary.sql`)

| Check | Rows | Draft findings | By fund (rows) | Rows on latest date | FV latest, USD m | FV all dates, USD m |
|---|---|---|---|---|---|---|
| 1. Rate outside 0 to 40 | 0 | 0 | - | 0 | 0 | 0 |
| 2. Printed against tagged number | 7 | 3 | Blue Owl 2, Apollo 5 | 1 | 85.4 | 394.5 |
| 3. Concept set changed | 16 fund-dates (36 concepts) | 16 | Ares 2, BCRED 2, Blue Owl 2, Apollo 5, HPS 5 | 1 fund-date | 26,035.7 (the whole schedule) | 407,233.9 |
| 4. Cash plus PIK not all-in | 0 | 0 | - | 0 | 0 | 0 |
| 5. Negative value | 212 | 6 | Blue Owl 19, Apollo 31, HPS 160, Ares 2 | 8 | 1.8 | 2,242.7 |
| 6. Value ratio | 379 | 10 | Ares 55, BCRED 11, Blue Owl 16, Apollo 16, HPS 281 | 29 | 30.5 | 1,769.4 |
| 7. Foreign unit, no rule | 0 | 0 | - | 0 | 0 | 0 |
| 8. Equity share count | 12 fund-dates | 12 | BCRED 5, Blue Owl 3, HPS 4 | 2 fund-dates | 1,510.7 | 5,087.8 |
| 9. Past maturity, accruing | 27 | 2 | Ares 26, BCRED 1 | 0 | 0 | 208.8 |
| All | | **49** | | | | |

Three example rows per check: `q_s6_examples.sql`.

### 1. Rate outside 0 to 40 (`q_s6_rate_bound.sql`)

- Condition: a final all-in rate, cash leg, PIK rate or spread below 0 or above 40 percent. Threshold: plan S6 (vars).
- 0 rows. Highest all-in 20.00 (Ares), highest spread 16.00.
- **Owner question, the spread bound.** Production bounds the spread at 15 (C115, `fmt_basis_spread`). Spreads above 15 today: **1**
  (Apollo, 2024-12-31, Material Holdings first lien term loan, 16.00, set by a correction, reason `correction_converted`). The bound
  was not changed.
- Suggested kind: `disposable_citation` (a real rate above 40 exists on structured credit; a citation says so).

### 2. Printed number against tagged number (`q_s6_page_tag.sql`)

- Condition: a read and the tag differ by more than 0.005, the published value is not the page number, and neither S6a nor a correction
  settled it. Basis `accepted_read` (the accepted read) or `proposed_read` (only a proposed rule reads the page number).
- 7 pairs, all `proposed_read`; 0 `accepted_read`. Of the 47 pairs measured in S4p: 40 accepted pairs are settled (31 by a correction,
  9 by S6a); 7 remain. This is the "about 7" the brief expected.

| Fund, date | Field | Tag | Page | Cell |
|---|---|---|---|---|
| Blue Owl, 2023-09-30 (2 positions) | spread | 7.25 | 0.0725 | "SR + 0.0725" (Interest) |
| Apollo, 2025-06-30 and 2025-09-30 | cash leg | 6.25 | 12.50 | "12.50% Cash plus 6.25% PIK, 1.00% Floor" |
| Apollo, 2026-09-30 | cash leg | 0.00 | 5.38 | "5.38% Cash plus 5.38% PIK" |
| Apollo, 2026-03-31 and 2026-06-30 | PIK rate | 2.75 | 0.50 | "S+225 Cash plus 2.75% PIK, 0.50% PIK" |

- Before it enters the ledger: Blue Owl's page is a scale misprint and the tag is likely right (a `disposable_citation`). Apollo's cash
  pairs need the ruling the S4p note asked for: is "12.50% Cash" the cash leg or the all-in? The second PIK figure needs a page read.
  Suggested kind: `fix_only` (seed); the owner may prefer `disposable_citation` for the Blue Owl pair.

### 3. Concept set changed against the prior quarter (`q_s6_concept_set.sql`)

- Condition: the concepts filed on a fund's published positions at a report date differ from those at its prior report date. One
  finding per fund and date, with the concepts added and removed. A fund's first date has no finding.
- 16 findings, the same 16 fund-dates as S0. Examples: Blue Owl stops filing `InvestmentOwnedPercentOfNetAssets` at 2026-03-31; Apollo
  starts `InvestmentVariableInterestRateTypeExtensibleEnumeration` at 2025-03-31 and `PreferredEquityInterestRate` at 2026-09-30; HPS
  files the commitment concepts on and off (2023-06-30 added, 2023-09-30 removed, 2024-06-30 added, 2024-12-31 removed); Ares adds six
  commitment concepts at 2025-03-31 and removes them at 2025-12-31.
- Size is every published position of the fund on that date (the whole schedule), so fair value is large and means little.
- Before it enters the ledger: it is a prompt to look, not an error. HPS and Ares switch commitment concepts on and off; each switch is a
  finding. Suggested kind: `disposable`. Proposed `seen`: concepts added, concepts removed, prior date (a disposition holds for exactly
  that change).

### 4. Cash plus PIK not equal to all-in (`q_s6_rate_legs.sql`)

- Condition: `int_rate_legs_check` (same macro) on the final values: all three legs hold a value and cash + PIK differs from all-in by more
  than `rate_legs_tolerance` (1e-9).
- 0 rows over 3,198 positions with all three legs. With the PIK rate absent and counted as zero (owner ruling A, not part of the check):
  0 rows too.
- A guard, not a source of findings. Suggested kind: `fix_only`.

### 5. Negative value (`q_s6_negative.sql`)

- Condition (owner ruling): a negative fair value with a positive cost, or a negative cost with a positive fair value. Excused: both
  negative; a negative fair value with zero or no cost; a negative cost with zero or no fair value. Plus production's
  `fmt_principal_amount` (principal below 0, or above 1e11 where the currency is US dollars or not stated) and
  `fmt_principal_amount_usd` (principal in dollars below 0 or above 1e11), each a group of its own.

| Group | Rows | Funds |
|---|---|---|
| Negative fair value, positive cost | 56 | Blue Owl 19, Apollo 31, HPS 6 |
| Negative cost, positive fair value | 154 | HPS |
| Principal out of range | 1 | Ares |
| Principal in dollars out of range | 1 | Ares (the same position) |
| Excused (unfunded patterns) | 4,168 | Blue Owl 1,517, Apollo 1,350, HPS 1,301 |

- 4,168 + 210 = 4,378, the S0 count. Not flagged: 10 Apollo principals above 1e11 in KRW (9) and KPW (1), as production.
- The principal row: Ares, 2022-09-30, Senior Direct Lending Program subordinated certificates, principal 269,806,000,000 against a fair
  value and cost of 1,121,000,000. A scale error in the filing or the read; worth reading on the page.
- The HPS 154: a negative cost beside a positive fair value, largely foreign-currency delayed-draw lines (example: Saga Mid Co, GBP,
  cost -842,000, fair value 1,198,000). Not yet read.
- Suggested kinds: the two sign groups `disposable_citation`; the two principal groups `fix_only`.

### 6. Fair value over 10 times cost, and production's X06 (`q_s6_value_ratio.sql`)

- Fair value over cost: cost above 0 and fair value above 10 times cost. 53 rows (Ares 32, Blue Owl 11, Apollo 8, BCRED 1, HPS 1), the
  S0 count. Mostly Ares equity that has appreciated (Class A common units, Series A preferred stock).
- X06: fair value above 0, principal in dollars above 10 times fair value, and no unfunded-line word ("revolv", "delayed draw",
  "unfunded", "undrawn", "commitment", "letter of credit", "credit facility") in the issuer, instrument text or identifier label.
  Production's condition (`column_validation.py:414-427`), with the label standing for production's `bdc_investment_identifier`.
- X06: 326 rows (HPS 280, Ares 23, BCRED 10, Apollo 8, Blue Owl 5). The words excuse 14 more (Ares 2, Blue Owl 4, Apollo 8).
- **Noisy for HPS (owner question).** The 280 HPS rows have no instrument text in the warehouse and a label with no tranche words
  ("Zenith AcquisitionCo LLC 2 | Non-Affiliated Issuer"). They look like partly drawn delayed-draw lines: principal is the commitment.
  Production had 14 HPS X06 findings in b1116a (different text available). Options: excuse rows the footnote layer reads as unfunded (the
  unfunded status is read but not published, slice F), or excuse a negative or near-zero cost, or leave them. No change made.
- Ares SDLP 2022-09-30 is in X06 too (ratio 241).
- Suggested kind: `disposable_citation` for both groups (production dispositioned 33 of 35 X06 findings as filed).

### 7. Foreign unit, production's FX02 and FX03 (`q_s6_foreign_unit.sql`)

- Condition: a fair value or cost whose filed unit (`int_field_read.unit`) is not US dollars by production's token test, and whose final
  value no rule or correction decided (status class not `has_value` or `withdrawn`).
- What the warehouse does today: a fund rule with selector `unit_foreign` and action `reported_in_usd` (in four funds' wrappers) takes the
  filed number as dollars. With no such rule the amount is unresolved (`no_rule`) and holds no value.
- 0 rows not decided. Decided: **162** values (BCRED 29, Blue Owl 1, Apollo 114, HPS 18): 160 by a fund `reported_in_usd` rule, 2 by a
  correction (Blue Owl `companion_corrected`, Apollo `correction_converted`). Units: EUR, GBP, CAD, AUD, CHF, SEK, RSD, AFN.
- The unit is read from `int_field_read` (the fact as filed), not from the final table, which holds no unit for fair value. A field whose
  two facts disagree in unit has no single unit there and is not seen by this check.
- Suggested kind: `fix_only`.

### 8. Equity share count, production's C04 (`q_s6_equity_shares.sql`)

- Condition (`oracle_checks.py:849-878`): a fund and date where the share of equity positions with a share count (a value other than 0) is
  below 0.70. Equity: asset category containing "equity" or "stock" (here `EQUITY_COMMON`, `EQUITY_PREFERRED`).
- 12 fund-dates: BCRED 2025-06-30 to 2026-06-30 (0.615 to 0.696), Blue Owl 2026-03-31 to 2026-09-30 (0.607 to 0.675), HPS 2023-03-31
  to 2023-12-31 (0.000 to 0.538). Production in b1116a: Blue Owl 1, HPS 4.
- BCRED and Blue Owl fall below 0.70 as their equity books grow; whether the new rows print a share count the read misses is not known.
- Size: the equity positions with no share count and their fair value. Suggested kind: `disposable`.

### 9. Past-dated maturity on an accruing position (`q_s6_past_maturity.sql`)

- Condition (owner ruling after S1): final maturity before the report date and non-accrual status `accruing`. A month-precision date is
  stored at the month's end, so a loan maturing in its report month is not flagged.
- 27 rows, 8 positions: Ares 26 rows (7 positions: equity-like rows that print a maturity, 15 rows: ARES 2007-3R subordinated notes 7,
  CoLTs 2005-1 preferred shares 5, Olympia preferred units 3; Visual Edge first lien, matured 2022-08 and carried 4 quarters; LS DE senior
  subordinated loan, 4; Safe Home first lien, 2; Jenny C senior subordinated loan, 1), BCRED 1 (Corfin Holdings, 2023-03-27 against
  2023-03-31). 45 past-dated rows are on non-accrual and not flagged.
- Suggested kind: `disposable_citation` (a loan extended or in workout is often printed with its old date).

### 10. Sum of pct of net assets: measurement only, no finding (`q_s6_pct_sum.sql`)

Two funds file the field: BCRED (16 dates, sums 163.7 to 219.1) and Blue Owl (8 dates, 180.3 to 196.6). Production's three ranges:

| Range | Rule | Fund-dates flagged |
|---|---|---|
| Outside 50 to 250 (warn on a row above 25) | A07 | 0 (no row above 25) |
| Above 225 or below 50, at least 5 non-zero rows | PCT01 | 0 |
| Outside 50 to 400 | F22 | 0 |

None flags anything today, so the choice is about future quarters. A07 is the tightest that does not fire. Owner to pick.

### Proposed ledger entries (when the owner says yes)

| Check | report_date | seen |
|---|---|---|
| rate_bound, page_tag_differs, rate_legs, negative_value, value_ratio, foreign_unit, past_maturity_accruing | null | `group_id`, `group_version` |
| concept_set_changed | `report_date` | `prior_report_date`, `concepts_added`, `concepts_removed` |
| equity_shares | `report_date` | `equity_positions`, `with_shares` |

All with `size: true`. Ledger count would go from 380 to 429.

## dbt and test runs

| Run | Result |
|---|---|
| `dbt parse` | ok |
| S6a: `dbt build --select int_rate_page_over_tag+ --exclude-resource-type unit_test` | PASS=116 WARN=0 ERROR=0 SKIP=0 TOTAL=116 |
| S6: `dbt build --select check_group+ int_rate_legs_check+ int_<check>_detail+ (9) --exclude-resource-type unit_test` | PASS=55 WARN=0 ERROR=0 SKIP=0 TOTAL=55 |
| Unit tests of the changed and new models (19) | 18 PASS, 1 ERROR (a column alias `at` in a test input); fixed, re-run PASS=1. All 19 pass |
| `scripts/model_map.py`, then `--check` | 266 models, problems 0; current |
| `pytest pytests -q` | 756 passed (752 before; 4 new) |
| CI fixture build (`ci/run_fixture_build.py`, new empty folder) | exit 0, "fixture build passed". Step 4 PASS=3; build PASS=1952 WARN=6 ERROR=0 TOTAL=1958 (the six standing warnings); empty run PASS=2; unit tests and drift PASS=194; second build PASS=173; finding ids identical across two builds for all ten compared models. The fixture ledger test did not move. The draft models are not in the CI id comparison |
| Ledger ids after both builds (`q_s6a_ledger_gone.sql`) | 380 in both; 3 gone (S6a); 0 new |

## Ceilings and pins

- New pin: `rate_page_over_tag_pin` (2026-12-14, S6a): BCRED `printed_wins_over_tag` 9, Ares `page_chooses_tag` 1.
- No existing ceiling or pin moved; no test warned. No tolerance widened, no test deleted or lowered.

## Not run, limits

- No full build. The selective builds covered the changed models and everything downstream (including every ledger model in the S6a
  build). The older finding models were not rebuilt; they read nothing that changed.
- `int_field_corrected` and the comparison models (`cmp_rate`) do not see S6a: they read the corrected value. The comparison counts did
  not move (they read nothing S6a changed).
- No page was read. The checks see what our readers hold: a share count the read misses, or a header the page layer misses, looks like a
  finding (or hides one).
- X06's exemption reads issuer, instrument and label text; the warehouse has no instrument text on many rows, so it excuses less than
  production's does.
- The foreign-unit check misses a field whose facts disagree in unit.
- No comparison with production. No paid model call. Nothing committed.
