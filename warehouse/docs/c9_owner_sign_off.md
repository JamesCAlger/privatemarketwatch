# C9: class-dependent values, for the owner to sign

Date 2026-11-29 (fix round 1 the same day). Text slice C task C9. Nothing on this page is applied. Each rule below is a candidate change
to a published number that depends on the class read. A rule is applied only when its key is added to seed
`warehouse/seeds/class_value_rule_signed.csv` on your word, with a HANDOFF line. Today that seed is empty, so every published number is
unchanged.

How to read the counts. Positions are over all quarters (2022-09-30 to 2026-09-30). "Latest" is each fund's latest quarter with a
published position (2026-09-30, except BCRED: 2026-06-30); fair value is the corrected fair value there. "cmp" is the comparison with
production: what a signature would move there. Equality with production after signing is consistency, not correctness. Lists, one line
per group: `c9_r1_principal_on_equity.csv` (with `c9_r1d_latest_rows.csv`, the R1d latest-quarter rows one by one),
`c9_r2_pik_only.csv`, `c9_r3_preferred_dividend.csv`, `c9_r4_structured_equity.csv`, and `c9_not_reached.csv` (rows no rule reaches).

What every rule rests on: the class read (task C4). A candidate is only as good as the class. No page was read by a person.

Unsure basis (controller ruling 32). Every rule has a second key `<key>_unsure_basis` for positions whose class rests on a vocabulary line
the owner sheet marks unsure, or on the label fallback. Signing a key does not sign its `_unsure_basis` twin. Today: `R2a_unsure_basis`
13 positions and `R1d_unsure_basis` 1 position; every other `_unsure_basis` key has 0. No candidate rests on the label alone.

Amounts in millions of US dollars.

## R1 no principal on an equity or fund position (decision D17)

The principal and the dollar principal of an equity or fund position with a non-zero principal would be emptied. Cost still holds the
amount invested. 202 positions in all (Blue Owl 128, HPS 42, BCRED 24, Apollo 8). Production has these principals empty on 162 of them;
this layer publishes them today under cause `owner_review`. How the 166 unit-count principals of D17 fall: R1a 33, R1b 52, R1c 15, R1d 62,
and 4 are no candidate (a tagged zero principal). Read with the brief's own definition of R1c ("one of the 166, not R1a or R1b"), R1c would
be 77 (15 + 62); the model does not read the comparison with production, so it cannot use that definition.

**Added 2026-11-30 (owner ruling 57).** 18 Ares positions entered R1 because the owner ruled that the subordinated certificates and notes of
a fund vehicle ("Senior Direct Lending Program, LLC" and others under "Investment Funds and Vehicles") are `fund_interest`: R1d 17 (16
"Subordinated certificates", 1 "Subordinated notes"), R1c 1 ("Subordinated certificates", 2023-06-30). The latest one is the 2026-09-30
certificate with principal 1,152.8M (fair value 1,152.8M). Controller's recommendation (added by the implementer at the controller's
instruction): no R1 list (R1c, R1d) may be signed without first excluding or deciding these positions. Emptying the principal of a 1.15
billion position because of a naming ruling would lose a real number. (`q_co2_4_c9_entered.sql`.) One of them, the 2022-09-30 certificate,
carries a principal of 269,806M against a fair value of 1,121.0M: a scale error upstream of the class, not examined here.

### R1a: the principal equals the share count on the row

- 34 positions (Blue Owl 31, Apollo 3); latest quarter 0.
- cmp: 33 principal rows move from `production_empty` / `owner_review` to equal; 1 Blue Owl row (KOBHG Holdings, 3,520) is equal today and
  would become a difference.
- If signed: 34 principals and their dollar principals become empty; cost is unchanged.
- If not signed: the 34 principals stay published as filed (a count in a dollar column).
- Rests on: the number itself (principal = share count) and the class equity or fund (22 Blue Owl rows from the heading "Equity Investments").
- Controller's recommendation: sign. The principal is the share count; cost holds the amount invested.
- Implementer's view (mine): sign.
- Owner: sign / do not sign / ask

### R1b: preferred equity with a rate on the row

- 52 positions (BCRED 24, Blue Owl 23, HPS 5); latest quarter 2 (BCRED), 35.0.
- Example: BCRED "Senior Preferred Interest", Cambium Holdings, LLC, principal 29,194,330 with a rate.
- cmp: all 52 principal rows move from `owner_review` to equal (44 `par_tagged_loan_test_stand_in`, 8 `unverified_unit_count`).
- If signed: 52 principals become empty, including any real stated or liquidation amount of a preferred.
- If not signed: the 52 principals stay published; production has them empty.
- Rests on: the cell says preferred and a dividend rate is on the row. The principal may be a real stated amount (owner question 4).
- Controller's recommendation: do not sign yet. Decide the preferred-dividend question (R3a) first: a preferred with a dividend rate may print a real stated amount.
- Implementer's view (mine): do not sign until question 4 is answered.
- Owner: sign / do not sign / ask

### R1c: a principal this layer moved from a share count (par_tagged_as_units)

- 17 positions (HPS 16, Blue Owl 1); latest quarter 1 (HPS, Holdings 2, L.P., principal 187.5M), 184.8.
- cmp: 15 rows move from `owner_review` to equal; 2 HPS rows (Holdings 2, L.P.) are equal to production today (production holds 187.5M as
  principal, classed as a loan) and would become differences.
- If signed: 17 principals become empty, among them 187.5M on Holdings 2, L.P. in the latest quarter.
- If not signed: the 17 stay; 15 differ from production as today.
- Rests on: this layer's own rule turned a share count into a principal because the row has a debt term; the class now says equity.
- Controller's recommendation: read the 17 lines, then sign. They include one 187.5M position that both page sources read as equity and production holds as a loan.
- Implementer's view (mine): sign.
- Owner: sign / do not sign / ask

### R1d: any other non-zero principal on an equity or fund position

- R1d: 98 positions (Blue Owl 73, HPS 21, Apollo 4); latest quarter 28 (all Blue Owl, 2026-09-30), 1,611.6.
- R1d_unsure_basis: 1 position (Apollo "Common Equity - Special Purpose Vehicles", Pegasus UK Bidco Limited, 2026-09-30, principal 69.4
  against cost 48.8), 48.8.
- The pattern (`q_c9_18_r1d_pattern.sql`; all 99 positions, all quarters):

| Fund | Positions | Principal within 1.5 pct of cost | A share count on the row | Class from a heading alone (the cell states no class) |
|---|---:|---:|---:|---:|
| Blue Owl | 73 (28 latest) | 60 (25 of 28 latest) | 2 (0 latest) | 0 |
| HPS | 21 (0 latest) | 8 | 0 | 11 (no instrument text printed) |
| Apollo | 5 (1 latest) | 0 | 4 | 0 |
| All | 99 | 68 | 6 | 11 |

  On the 28 latest Blue Owl rows the class comes from the heading "Equity Investments" and the cell states equity too ("LP Interest",
  "LLC interest", "Specialty finance equity investment", "Class B Units", "Common equity"): both page sources say equity. Many sit under
  "Controlled/affiliated portfolio company investments" (joint ventures, specialty finance vehicles). The three latest rows outside 1.5 pct:
  Belron 1.03, LSI Financing 1 DAC 0.985, BEHP Co-Investor II 7.9 (0.06 against 0.008).
  Added 2026-11-30 (owner ruling on joint ventures, HANDOFF ruling 56): 9 of the 73 Blue Owl positions (3 of them in 2026-09-30) sit under
  the "Joint ventures" heading and are now published as fund_interest, not equity_unspecified (`c9_r1d_latest_rows.csv`,
  `q_co_10_constraint_c9_old_new.sql`). They stay under R1d (R1 covers the equity and fund families); no candidate entered or left a key under ruling 56. Ruling 57 then
  added 17 Ares positions to R1d (see the note under the R1 heading).
- Two readings, and no query here tells them apart:
  1. An amount invested printed in the principal column. Emptying loses nothing: cost holds the same number.
  2. A debt position printed under an equity heading. Then the class is wrong, and emptying would lose a real principal.
  The cell agreeing with the heading on the Blue Owl rows weighs toward reading 1 for those rows; the 11 HPS rows with no cell rest on the
  heading alone.
- cmp: 62 rows move from `owner_review` to equal; 8 are equal today and would become differences; 28 are not compared (2026-09-30);
  the R1d_unsure_basis row is not compared either.
- If signed: 98 principals become empty (1,611.6 of latest fair value on positions whose principal goes); cost is unchanged.
- If not signed: they stay published; 62 keep differing from production.
- Rests on: the class only; on 68 of 99 the principal is within 1.5 pct of cost.
- Controller's recommendation (final fix wave, ruling 47): R1d: do not sign yet. For the fund with most of these rows both printed sources
  state equity and the principal is within 1.5 percent of cost on 60 of 73: an amount invested printed in the principal column is the
  likelier reading, and emptying it would lose nothing, since cost holds it. That is a reading of numbers, not of a page: a person should
  read two or three filings first. The 11 positions whose class comes from a heading alone and the 5 with share counts are the doubtful part.
  (Re-measured: 6 positions carry a share count, Blue Owl 2 and Apollo 4, in the table above; the ruling's "5" is kept as written and this
  note gives the measured 6.) The first version of this recommendation said the class "comes from a heading alone" as a general statement;
  that was wrong: it holds for 11 HPS positions only.
- Implementer's view (mine): as the controller: read two or three filings first.
- R1d_unsure_basis: controller's recommendation not given for this key separately; implementer's view: do not sign.
- Owner: sign / do not sign / ask

## R2 the PIK-only rate needs a debt class

The numeric reading of a row with only a PIK tag (`pik_only_is_coupon`, `pik_only_is_margin`) is WITHHELD on every such row, pending "the
printed rate type and the loan class" (`seeds/action_field.csv`, controller ruling 2026-11-23; slice 4 owner ruling 1: "Wait for printed
text. No fund-level PIK-only rule now"). The class read supplies the loan test; the printed reference rate (text slice R) supplies the rate
type. The list is the values the reading would publish.

### R2a: coupon reading (no printed reference rate)

- R2a: 491 positions (Ares 291, Blue Owl 75, Apollo 63, HPS 62); latest quarter 31, 1,163.6.
- R2a_unsure_basis: 13 positions (Ares, "Loan instrument units" and similar, read as loan by an unsure vocabulary line); latest 1, 22.2.
- cmp (R2a): the 406 rows `printed_rate_type_and_loan_class_not_read` and 54 Apollo rows `identifier_text_not_read` move to equal; 31 not
  compared. Cash leg: 406 rows both empty today become `production_empty` (production leaves it empty), 54 Apollo rows move to equal.
  R2a_unsure_basis: 12 rate and 12 cash rows both empty today would become `production_empty` (production has no rate); 1 not compared.
  Equality with production after signing is consistency, not correctness.
- The 0.48 group: 15 Blue Owl positions of R2a, "Unsecured notes" (2023-03-31 to 2026-09-30), get a rate of 0.48 (`q_cf_4_low_pik.sql`,
  re-measured 2026-11-30 as candidate positions whose value after is below 1; this page said 23 before, a count that was not the candidates'
  and could not be reproduced). That number is the PIK tag after the normalisation step `fraction_to_percent`, upstream of this task;
  production holds the same value. It is not examined here. Every signed R2a position would publish it as the all-in rate.
- Why no separate sign-off key for the 0.48 group (final fix wave, ruling 47): the only existing column that records the normalisation of
  the PIK value is `int_field_corrected.action`, and it reads `fraction_to_percent` on 489 of the 491 R2a positions (the default scaling of
  the five funds, `q_cf_3_pik_action.sql`), not only on the 15. It does not mark the group, and the ruling forbids new logic to find it.
- If signed: the all-in rate is set to the PIK rate (kind all_in) and the cash leg becomes 0 on 491 positions.
- If not signed: these rows keep no all-in rate and no cash leg; 460 rate rows keep differing from production.
- Rests on: the class family debt, the absence of a printed reference rate, and the fund's declared coupon reading.
- Controller's recommendation (final fix wave, ruling 47): R2a: do not sign until the 15 rows at 0.48 are examined or split out (the ruling's
  text said 23; re-measured 15). R2a_unsure_basis: do not sign yet. No split key was built: no existing column marks the 0.48 rows (above).
  The first version of this recommendation said "R2a, without its unsure-basis rows: sign", which would have published 0.48 as the all-in
  rate on those positions.
- Implementer's view (mine): as the controller: examine the 0.48 rows first; do not sign R2a_unsure_basis yet.
- Owner: sign / do not sign / ask

### R2b: margin reading (a printed reference rate, fund declares the margin reading)

- 303 positions (Blue Owl 215, HPS 88); latest quarter 26, 578.4. R2b_unsure_basis: 0.
- cmp: the 287 spread rows `printed_rate_type_and_loan_class_not_read` move to equal; 16 not compared. Equality with production after
  signing is consistency, not correctness.
- If signed: the spread is set to the PIK rate on 303 positions; the all-in rate and the cash leg stay empty (the cash leg does not become
  0 under the margin reading).
- If not signed: the spread stays empty; 287 keep differing from production.
- Rests on: the class family debt, a printed reference rate on the row, the fund's declared margin reading, and the owner's 2026-11-27
  answer that `spread` is the total margin (on a PIK-only row the total margin is the PIK margin; `pik_spread` is not set here).
- Controller's recommendation (restated 2026-11-30): R2b can be signed on its own; it does not depend on R2a. The first version said
  "sign with R2a". R2a's recommendation is now "do not sign until the 0.48 rows are examined", and no R2b value is below 1
  (`q_cf_4_low_pik.sql`), so the 0.48 group is not in R2b. What signing rests on is in the "Rests on" line above; equality with
  production afterwards is consistency, not correctness.
- Implementer's view (mine): sign.
- Owner: sign / do not sign / ask

Not reached by R2 (`c9_not_reached.csv`): 3 Apollo debt rows with a printed reference rate (2023; Apollo declares only the coupon reading;
production has no rate on them either).

## R3 a PIK dividend on preferred equity as an all-in rate (owner question 4)

Published today on these rows: the PIK rate (the tag); the all-in rate and the cash leg are empty (`text_not_read`, the withheld PIK-only
reading); production holds no rate. The text read of slice R (read side, published by no model) holds the printed "#% PIK" coupon as an
all-in rate on the Ares rows; its record says: "If a PIK dividend is not an all-in rate, the 893 equity and fund values are wrong in meaning;
decide in slice C."

- If "yes": the all-in rate is set to the PIK rate (kind all_in) and the cash leg to 0. With the cash leg at 0, a yield built from the cash
  leg shows no cash income on these positions.
- If "no": no published value changes. The read-side all-in rate of slice R on these rows is then wrong in meaning and should be held there
  (a change to the rate read, outside this task).

### R3a: preferred equity

- 834 positions (Ares 716, Blue Owl 118); latest quarter 60, 2,470.2. R3a_unsure_basis: 0.
- cmp: 774 rate rows and 774 cash rows are both empty today and would become `production_empty`; 60 not compared.
- If signed: the all-in rate becomes the PIK rate and the cash leg becomes 0 on 834 preferred positions.
- If not signed: the rate fields stay empty; the PIK rate stays published.
- Rests on: the class preferred equity, a PIK rate and no other rate on the row, no printed reference rate.
- Controller's recommendation: the owner's question; no recommendation to sign today. Signing changes what the all-in rate means on 834 preferred positions (2.47 billion of latest fair value) and any yield built on it; it should be decided together with how income is computed from the all-in rate.
- Implementer's view (mine): ask; decide with the income formula.
- Owner: sign / do not sign / ask

### R3b: other equity and fund positions with only a PIK rate

- 214 positions (Ares 181, HPS 18, Blue Owl 15); latest quarter 12, 103.9. R3b_unsure_basis: 0.
- cmp: 202 rows both empty today become `production_empty`; 12 not compared.
- If signed: the all-in rate becomes the PIK rate and the cash leg becomes 0 on 214 positions.
- If not signed: unchanged.
- Rests on: the class (common, unspecified equity or fund) and a PIK rate; constraint K11 lists such rows as odd in themselves.
- Controller's recommendation: do not sign. A common or unit position with a PIK rate may be a wrong class; wait for R3a.
- Implementer's view (mine): do not sign.
- Owner: sign / do not sign / ask

How the Ares 893 rows fall: R3a 664, R3b 170 (138 equity_unspecified, 32 common_equity), R2a 12 (the read says loan; these are the R2a
unsure-basis rows), and 47 are no candidate: 46 carry a tagged spread beside the PIK rate (not PIK-only rows), 1 has no PIK tag.

Not reached by R3 (`c9_not_reached.csv`): 37 Blue Owl preferred equity rows with a printed reference rate (a PIK margin on a floating
preferred: Knockout Intermediate Holdings I, Zoro TopCo, KWOR Intermediate I, Picard Holdco, Dodge Construction Network), 3 of them in the
latest quarter. R3 takes only a coupon (no printed reference rate) and R2b is for debt only.

## R4 no principal on structured equity (owner question 8)

- 259 positions (BCRED); latest quarter 48, 263.1. R4_unsure_basis: 0. Example: "Structured Finance Obligations - Equity Instruments",
  Galaxy 34 Clo Ltd, principal 20,000,000.
- What production holds: the principal on 245 (equal today); empty on the 14 "Units" rows of D27 (`old_wrong`
  `principal_emptied_before_section_reclass`).
- Measured (`q_c9_16_r4_par_signals.sql`): principal equals cost within one dollar on 14 of the 14 rows production empties and on 22 of
  the 245 it keeps (36 of 259; within 1 pct: 14 and 24). A maturity date is published on 0 of 259: this fund's maturity is not tagged,
  and this layer publishes only tagged maturities. The maturity on the 14 Units rows is from the filed page (slice 5 owner item b), not a
  published field. Principal currency USD on 242 of 259.
- cmp: 14 rows move from `old_wrong` to equal; 245 rows equal today would become `new_empty`.
- If signed: 259 principals become empty, 245 of them ones production keeps.
- If not signed: the 259 stay published; the 14 Units rows keep differing from production.
- Rests on: the class heading "Structured Finance Obligations - Equity Instruments". The column header "Par Amount/Units" does not settle
  whether the amount is a par.
- Controller's recommendation: do not sign. Production keeps 245 of 259 of these principals; the amount may be a real par of a subordinated note.
- Implementer's view (mine): do not sign.
- Owner: sign / do not sign / ask

## What signing would need next

A signed rule changes `int_field_classed` only. Nothing reads it yet: the readers of the corrected values today are `cmp_amount`,
`cmp_rate` and `cmp_row_set` (no mart reads this layer's values yet; that is slice 6). They, and any slice 6 mart, would have to read
`int_field_classed` (and take the rate kind all_in for a signed R2a or R3 rate) before a signature shows anywhere.
