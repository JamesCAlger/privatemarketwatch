# Slice 6 S4a: the spread rule for spread-and-PIK rows, absent spread on PIK-only coupons, and the page-over-tag measurement

Built 2026-12-14 on `warehouse-slice-6`, not committed. Design: `docs/s4_reasons_design.md` Part A and B.6. Owner approval:
`docs/2026-12-11-slice-6-plan.md`, "Owner rulings on the S4 design note (2026-12-14)". Basis for every count:
`target/warehouse.duckdb` before and after the selective build below. A count is a count. It does not show a value is right.
No page was read by a person: "the page prints" means what our page layer and printed-rate read hold.

## 1. What was built and where the rule sits

The value chain is `int_field_read` -> `int_field_rule` -> `int_rate_normalised` / `int_field_normalised` ->
`int_field_corrected` -> `int_field_classed` -> `int_observation_field`. The printed-rate read (`int_text_rate_read`) reads
`int_field_normalised`, so a rule that needs it cannot sit in `int_field_rule` or `int_rate_normalised` (a cycle). Both rules sit
after the corrections, in the class layer, as the design note A.7 says.

| File | What it is |
|---|---|
| `models/intermediate/class/int_spread_printed_total.sql` | Item 1. One row per published spread-and-PIK position with an unresolved spread, in a fund that declares `printed_margin_cash_plus_pik`. Decides T, T + P, or unresolved with a reason |
| `models/intermediate/class/int_spread_pik_only_absent.sql` | Item 2. One row per published PIK-only coupon position whose page prints no reference rate. Reason `pik_only_no_margin` |
| `models/intermediate/class/_spread_reading.yml` | Entries (kind `pipeline`), column tests, three unit tests |
| `tests/int_spread_printed_total_value_is_a_tag.sql` | A decided value is exactly T or T + P; decided iff a value; one reading rule in force; the two models do not overlap |
| `tests/int_spread_reading_rule_unique.sql` | One row per position in each model |
| `tests/int_spread_reading_rule_pinned.sql` | Decided rows per model, fund and decision, pinned exactly (var `spread_reading_rule_pin`) |
| `tests/int_field_classed_reading_rule_applied.sql` | The reading rows of `int_field_classed` are exactly the models' rows, and never meet a class candidate |
| `scripts/slice6/q_s4a_*.sql`, `q_s4p_*.sql` | The measurement queries below |

Changed:

- `int_field_classed.sql`: a second overlay. New columns `rule_kind` (`class_rule` or `reading_rule`) and `published_reason`.
  A class rule still applies only when signed. A reading rule applies with no signature key. It never takes a row with a class
  candidate (none overlap today; a test fails if one does). `rule` holds the fund's reading rule id for reading rows.
- `int_observation_field.sql`: the reason is `coalesce(int_field_classed.published_reason, int_field_corrected.reason)`. Before,
  it wrote `candidate_signed` for every applied row; `published_reason` gives the same word for those rows. Status is unchanged
  logic: applied with a value is `normalised`, applied with no value is `absent`. Still a union; it decides nothing.
- `tests/int_field_classed_nothing_applied_unsigned.sql`: reading rows are let through; every other applied row still needs a
  signed class key. `tests/int_field_classed_equals_corrected.sql`: its last line now reads "with no class rule signed, no class
  rule is applied". Neither test is weaker for class rules; reading rows are held by the new test.
- `seeds/action_field.csv`: the notes of `printed_margin_cash_plus_pik` and `pik_only_is_coupon, spread` say where each is now
  decided. `unread_input` is unchanged.
- `_text_class.yml` (int_field_classed entry, accepted values, the old unit test's new empty inputs), `_observation.yml` (the
  three unit tests' `int_field_classed` inputs gain `published_reason`; one new unit test), `dbt_project.yml` (new pin),
  `docs/MODEL_MAP.md` (regenerated, 237 models).

Not changed: `class_value_rule_signed.csv` (no fake row), `macros/ledger.sql`, wrappers, ledger decisions, production marts.

### The rule (item 1)

T is the spread tag in percent (value_filed x 100, the `gd_spread_pure` scale; value_normalised where a correction re-read set
one). P is the corrected PIK rate. M is `int_text_rate_read.spread`. Tolerance 0.011 (`text_legs_tolerance`). First that holds:

| Step | Condition | Result |
|---|---|---|
| 0 | class not in the debt family | unresolved, `not_debt` |
| 1 | read status `constraint_cash_margin_negative` | unresolved, `pik_above_printed_total` (design B.3 rank 33) |
| 2 | read status not `sum_of_legs` | unresolved, `printed_total_not_read` |
| 3 | P > M + tol | unresolved, `pik_above_printed_total` |
| 4 | M = T + P and M <> T | spread = T + P |
| 5 | M = T | spread = T |
| 6 | otherwise | unresolved, `printed_total_differs` |

The page never supplies a number. It only chooses between T and T + P.

### Item 2

Spread `absent`, reason `pik_only_no_margin`, rule id the fund's `pik_only_is_coupon` rule, where: spread and interest rate are
unresolved `text_not_read`; no spread, rate or cash-pay tag was filed; corrected PIK > 0; the fund declares the coupon reading on
the date; `int_text_rate_read.reference_rate_status = 'not_printed'`. A printed reference rate, an undecided code or no read row
keeps the row out. The class is not tested.

## 2. Counts before and after (`q_s4a_spread_status.sql`, `q_s2_field_status.sql`)

Every cell of `int_observation_field` was compared with a copy of the database taken before the build (value, status, reason,
rule id, correction id). Only spread moved:

| Fund | Before | After | Values |
|---|---|---|---|
| Ares | unresolved, `text_not_read` | absent, `pik_only_no_margin` | 1,201 |
| Blue Owl | unresolved, `text_not_read` | absent, `pik_only_no_margin` | 208 |
| Blue Owl | unresolved, `text_not_read` | normalised, `printed_total` (spread = T + P) | 164 |
| Blue Owl | unresolved, `text_not_read` | unresolved, `printed_total_not_read` | 151 |
| Apollo | unresolved, `text_not_read` | absent, `pik_only_no_margin` | 59 |
| Apollo | unresolved, `text_not_read` | normalised, `printed_total` (T + P 20, T 4) | 24 |
| Apollo | unresolved, `text_not_read` | unresolved, `pik_above_printed_total` | 4 |
| Apollo | unresolved, `text_not_read` | unresolved, `printed_total_not_read` | 190 |
| HPS | unresolved, `text_not_read` | absent, `pik_only_no_margin` | 80 |

No other field, status, value, reason or rule id moved. Per field and status (`q_s2_field_status.sql`), only three spread lines
changed:

| Spread status | Before | After |
|---|---|---|
| absent | 13,186 | 14,734 (+1,548) |
| normalised | 48,347 | 48,535 (+188) |
| unresolved | 2,125 | 389 |

Against the predictions: item 1 decided 188 (Blue Owl 164, Apollo 24), predicted 188 (164 and 24). Item 2 set 1,548 absent,
predicted 1,548. Spread unresolved 2,125 -> 389, predicted 2,125 - 188 - 1,548 = 389. Fair value reconciliation
(`q_s2_fv_reconcile.sql`): difference 0.0 in all five funds.

Latest-date effect (`q_s4a_decided.sql`): item 1 gives 23 latest positions a spread (Blue Owl 22, USD 2,219.5m; Apollo 1,
USD 107.2m). Item 2: 104 latest positions (Ares 82, Blue Owl 14, Apollo 8; HPS 0 on its latest date).

### Decided rows, examples (`q_s4a_decided_examples.sql`)

| Fund, date | Instrument | Printed cells | T | P | M | Published |
|---|---|---|---|---|---|---|
| Blue Owl, 2026-09-30 | Advancion Holdings, first lien | "S+ \| 1.00% \| 8.00%" | 1.00 | 8.00 | 9.00 | 9.00 (T + P) |
| Blue Owl, 2026-09-30 | Severin Acquisition, first lien | "S+ \| 2.75% \| 2.25%" | 2.75 | 2.25 | 5.00 | 5.00 (T + P) |
| Apollo, 2026-09-30 | MYOB US Borrower, term loan | "BBSW+250 Cash plus 2.75% PIK, 0.75% Floor" | 2.50 | 2.75 | 5.25 | 5.25 (T + P) |
| Apollo, 2025-03-31 | Orthrus Ltd, term loan | "SONIA+625 (Includes 2.71% PIK)" | 6.25 | 2.71 | 6.25 | 6.25 (T) |
| Apollo, 2025-03-31 | Elements Finco, term loan | "SONIA+500 (Includes 2.25% PIK)" | 5.00 | 2.25 | 5.00 | 5.00 (T) |

### Left unresolved by the rule (`q_s4a_unresolved.sql`): 345

| Fund | Reason | Read status | Positions | Example |
|---|---|---|---|---|
| Blue Owl | `printed_total_not_read` | not_printed | 151 | "S+ 4.50% (1.50% PIK)" |
| Apollo | `printed_total_not_read` | not_printed | 188 | "S+361 Cash plus 1.50% PIK, 0.75% Floor" |
| Apollo | `printed_total_not_read` | cash_leg_only | 2 | "STIBOR+475 (Inlcudes 8.63% PIK)" |
| Apollo | `pik_above_printed_total` | constraint_cash_margin_negative | 4 | "E+475 (Includes 7.47% PIK)" |

`printed_total_differs` and `not_debt`: 0 today. The 339 `not_printed` rows are printed shapes no reading rule reads yet. Design
A.5 predicted about 314 of them would be decided once those shapes are read; the rest are its "left unresolved" rows. They wait
for text rules, not for this rule; once read, this rule decides them with no change.

Against the design note: B.4 counted `pik_above_printed_total` as 6. Here it is 4. The other 2 are the two misspelt "Inlcudes"
rows; A.4 step 1 and unit test d of A.7 put them under `printed_total_not_read` (cash leg read only), which is what was built. The
design note's B.3 condition and its A.4 rule disagree on these 2 rows; A.4 was followed.

The other 44 unresolved spreads are not Part A: Blue Owl 37 (floating preferred, design B.6 third bullet) and Apollo 7 (3 PIK-only
rows that print a reference rate, 4 not placed). Reason still `text_not_read`.

## 3. Ceilings and pins

- New: var `spread_reading_rule_pin` (2026-12-14, cause: the two approved changes). Measured equal to the predictions:
  printed total Blue Owl T + P 164, Apollo T + P 20, Apollo T 4; PIK-only absent Ares 1,201, Blue Owl 208, Apollo 59, HPS 80.
- No existing ceiling or pin changed. `observation_value_without_rule_pin` stays `{}`: every new value names its reading rule.
- Ledger: no ledger or finding model reads `int_field_classed` or the observation tables, so the 313 finding ids cannot move.
  The ledger was not rebuilt to show it.

## 4. Item 3 (measurement only): the page over the tag, unless read from the instrument name

Owner ruling: where a tag and the page disagree, a number printed in a column of the schedule wins; a number read out of the
instrument's name or label does not. NOT applied. Queries: `q_s4p_detail.sql` (every row), `q_s4p_summary.sql`,
`q_s4p_rate_read_status.sql`, `q_s4p_differs_units.sql`, `q_s4p_values_differ*.sql`, `q_s4p_maturity.sql`.

### How the source is told

Both printed-rate reads take numbers only from `int_text_cell`, the cells of schedule tables: the accepted read
(`int_text_rate_read_cell`) only in columns a `rate_column` rule names; the proposed read (`int_text_rate_proposed`, measured by
`int_text_check_number_tag`) only in the proposed rate columns. Neither reads the XBRL label: the label's `rate_text` part
(`int_label_part`) feeds no rate. So the only way a page number could come from "the instrument name" is a rate cell that sits in
the column the page name rules take the instrument or issuer from (`int_page_name_rule.instrument_column` / `issuer_column`). The
queries test that per cell. Result: **0 of 47 pairs come from an instrument or issuer column; 0 from a label. All 47 come from
a schedule rate column** ("Coupon", "Spread", "Interest Rate", "Interest").

### The 47 pairs

A pair is a published position and field where a read and the tag disagree (by more than 0.005). 40 are in the accepted read
(`differs_from_tag` 31, `printed_wins_over_tag` 9); 7 more only in the proposed read. The 47 of `int_text_check_number_tag` are
the same 47 pairs. The tag compared is the tag before corrections.

| Basis | Fund | Published field | Pairs | Published today equals | Page - tag, size |
|---|---|---|---|---|---|
| accepted | Ares | interest_rate | 2 | page (a correction) | under 0.5 |
| accepted | Ares | pik_rate | 14 | page (a correction) | 1 of 0.5 to 5, 13 of 5 and over |
| accepted | Ares | spread | 3 | page (a correction) | 1 under 0.5, 2 of 0.5 to 5 |
| accepted | BCRED | interest_rate | 9 | **tag** | 3 under 0.5, 6 of 0.5 to 5; mean 1.23, max 2.79 |
| accepted | Blue Owl | pik_rate | 6 | page (a correction) | 0.5 to 5 |
| accepted | Apollo | interest_rate | 4 | page (a correction) | 5 and over (tag filed 0.13 for 13.00%) |
| accepted | Apollo | spread | 2 | page (a correction) | 0.5 to 5 (tag 0.38 for 3.85) |
| proposed | Blue Owl | spread | 2 | **tag** | 7.18 (page "SR + 0.0725", tag 7.25) |
| proposed | Apollo | interest_rate_cash | 3 | **tag** | 5.38 to 6.25 ("12.50% Cash plus 6.25% PIK": page cash 12.50, tag 6.25; "5.38% Cash plus 5.38% PIK": tag 0.00) |
| proposed | Apollo | pik_rate | 2 | **tag** | 2.25 ("S+225 Cash plus 2.75% PIK, 0.50% PIK": page read 0.50, tag 2.75) |

31 of 47 already publish the page number: a row correction set them. 16 publish the tag.

Other bases named in the brief:

- `values_differ`: 1 position, 3 values (Ares, 2025-06-30, accession 0001287750-25-000038, context c-32): two interest-rate tags
  disagree with each other (9.80% and 10.05%); the Coupon column prints "9.80%". The interest rate, cash leg and rate kind are
  unresolved today. This is tag against tag; the page agrees with one of them.
- Maturity: 0 published positions where the printed date and the tagged date differ (`q_s4p_maturity.sql`).

### What applying the ruling would change

- **Accepted read only: 9 values** (BCRED, 2022-09-30, `interest_rate`): published value moves from the tag to the printed
  number; mean move 1.23 points, max 2.79. A `rate_printed_wins` rule already names this filing's shifted rows, but today it acts
  only inside `int_text_rate_read`; the published value is still the tag. Their cash leg (`interest_rate_cash`) is derived from
  the tagged rate and would have to move with it.
- **`values_differ`: 1 position, 3 values** would get a value (all-in 9.80, cash leg 6.80 after the 3.00 PIK, kind all_in), if
  the ruling is read as letting the page choose between two tags.
- **The proposed read: 7 more**, not recommended. These rules were never accepted, and the numbers show why: Blue Owl's
  "SR + 0.0725" is a scale misprint (the page number would publish 0.07% for a 7.25% spread); Apollo's "0.50% PIK" is the second
  of two PIK figures; Apollo's cash numbers need a ruling on whether "12.50% Cash" is the cash leg or the all-in.
- **31 already match the page.** Applying changes nothing there.

What it would need: the final value is decided today by the tag, through `int_rate_normalised` (macro `rate_reading`) ->
`int_field_normalised`, then corrections (`int_field_corrected`), then `int_field_classed`. The page read sits after
`int_field_normalised`, so the ruling can only be applied where this build put the spread rule: a reading-rule overlay in
`int_field_classed`, reading `int_text_rate_read` statuses `differs_from_tag` and `printed_wins_over_tag`, with a source test
(cell not in the instrument or issuer column) and with the cash leg and rate kind moved together. Or as row corrections (how the
31 were set). Either way the owner should first rule on the 7 proposed rows and on `values_differ`.

## 5. dbt and test runs

| Run | Result |
|---|---|
| `dbt parse` | ok |
| `dbt seed --select action_field` | PASS=1 WARN=0 ERROR=0 TOTAL=1 |
| `dbt build --select int_spread_printed_total+ int_spread_pik_only_absent+ int_field_classed+ --exclude-resource-type unit_test` | PASS=48 WARN=0 ERROR=0 SKIP=0 TOTAL=48 |
| `dbt test` of the changed and new models, unit tests and `int_observation_field_sources_covered` | PASS=40 WARN=0 ERROR=0 SKIP=0 TOTAL=40 (6 unit tests) |
| `scripts/model_map.py`, then `--check` | 237 models, problems 0; current |
| `pytest pytests -q` | 745 passed |
| CI fixture build (`ci/run_fixture_build.py`, new empty folder) | exit 0, "fixture build passed". Step 4 PASS=3; build PASS=1798 WARN=6 ERROR=0 TOTAL=1804 (the six standing warnings); empty run PASS=2; step 7 PASS=179; step 8 PASS=127; finding ids identical across two builds (4, 3, 2, 1) |

## 6. Not run, limits

- No full build. The selective build covered the changed models and everything downstream of them; nothing else reads them.
  The ledger was not rebuilt (no ledger model is downstream).
- `int_field_corrected` and the comparison models (`cmp_rate`) do not see the change; they read the corrected value.
- T is the filed spread times 100. The unit was not checked: a spread filed in percent gives T 100 times too large, which no
  printed total equals, so such a row stays unresolved (unit test e). 1 Apollo row has that shape; today it is not read.
- A decided spread is the page agreeing with one of two tags. It does not show the tag is right.
- `pik_only_no_margin` rests on `reference_rate_status = 'not_printed'`, which is what our reader saw. A reference rate the page
  layer misses would make the absent status wrong.
- Item 3: the source test relies on the page name rules naming the instrument column. A fund whose name rule names no instrument
  column (BCRED here) cannot show an instrument-column source; its 9 cells are under the header "Interest Rate".
- No comparison with production. No page read by a person.
