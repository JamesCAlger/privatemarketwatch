# C9: class-dependent values, for the owner to sign

Date 2026-11-29. Text slice C task C9. Nothing on this page is applied. Each rule below is a candidate change to a published number that
depends on the class read. A rule is applied only when its key is added to seed `warehouse/seeds/class_value_rule_signed.csv` on your
word, with a HANDOFF line. Today that seed is empty, so every published number is unchanged.

How to read the counts. Positions are over all quarters (2022-09-30 to 2026-09-30). "Latest" is each fund's latest quarter with a
published position, and fair value is the corrected fair value there. "cmp" is the comparison with production: what a signature
would move there. The lists, one line per group (fund, printed class text, sub-rule): `c9_r1_principal_on_equity.csv`,
`c9_r2_pik_only.csv`, `c9_r3_preferred_dividend.csv`, `c9_r4_structured_equity.csv`.

What every rule rests on: the class read (task C4). A candidate is only as good as the class. Agreement with production is consistency,
not correctness. No page was read by a person. `class_basis` on each row says whether the class came from the page (`page`), from the
label fallback (`label_only`: 0 rows) or from a vocabulary line marked unsure (`unsure_rule`: 14 positions, named below).

Amounts in millions of US dollars.

## R1 no principal on an equity or fund position (decision D17)

What would change: the principal and the dollar principal of an equity or fund position with a non-zero principal would be emptied.
Cost still holds the amount invested. 202 positions in all (Blue Owl 128, HPS 42, BCRED 24, Apollo 8). In production these principals
are empty on 162 of them; this layer publishes them today under cause `owner_review`.

### R1a: the principal equals the share count on the row

- 34 positions (Blue Owl 31, Apollo 3); latest quarter 0 positions.
- Rests on: a number query. The principal tag holds the same number as the share count, so it is a unit count tagged as principal.
- cmp: 33 principal rows move from `production_empty` / `owner_review` to equal; 1 Blue Owl row (KOBHG Holdings, 3,520) is equal today
  and would become a difference (production keeps it).
- Unsure: whether the class is right on the 22 Blue Owl rows whose class comes from the heading "Equity Investments" alone.
- RECOMMENDATION:
- Implementer's view: sign. The number itself shows it is a count, and production already empties it.
- Owner: sign / do not sign / ask

### R1b: preferred equity with a rate on the row

- 52 positions (BCRED 24, Blue Owl 23, HPS 5); latest quarter 2 positions (BCRED), 35.0.
- Example: BCRED "Senior Preferred Interest", Cambium Holdings, LLC, principal 29,194,330 with a rate.
- Rests on: the cell says preferred and a dividend rate is on the row. The principal may be a stated or liquidation amount, which is a
  real dollar amount (owner question 4).
- cmp: all 52 principal rows move from `owner_review` to equal (44 `par_tagged_loan_test_stand_in`, 8 `unverified_unit_count`).
- Unsure: this is the sub-rule most likely to remove a real number. The C8 reviewer read 24 BCRED rows as preferred with a stated
  amount and a rate.
- RECOMMENDATION:
- Implementer's view: do not sign until question 4 is answered; if a preferred's stated amount is to be kept, it belongs in its own
  field, not in principal.
- Owner: sign / do not sign / ask

### R1c: a principal this layer moved from a share count (par_tagged_as_units)

- 17 positions (HPS 16, Blue Owl 1); latest quarter 1 position (HPS, Holdings 2, L.P., principal 187.5M), 184.8.
- Rests on: this layer's own rule `par_tagged_as_units` turned a share count into a principal because the row has a debt term; the class
  now says equity.
- cmp: 15 rows move from `owner_review` to equal; 2 HPS rows (Holdings 2, L.P.) are equal to production today (production holds 187.5M as
  principal, classed as a loan) and would become differences.
- Unsure: Holdings 2, L.P. is the plan's example of production's class looking wrong ("L.P. Interest" under "Equity Investments"); emptying
  its principal removes 187.5M of principal from the latest quarter.
- RECOMMENDATION:
- Implementer's view: sign. If the class is right, a count moved into principal is wrong twice.
- Owner: sign / do not sign / ask

### R1d: any other non-zero principal on an equity or fund position

- 99 positions (Blue Owl 73, HPS 21, Apollo 5); latest quarter 29 positions, 1,660.4 (Blue Owl 28, 1,611.6, all in 2026-09-30, a quarter
  not compared with production; Apollo 1, 48.8).
- Example: Blue Owl "Equity Investments", 25CXBFS SCSP (dba Xplor), principal 78,640,000 in 2026-09-30.
- Rests on: the class only. No number shows what the principal holds. The C8 reviewer read about 45 pct of such rows as a dollar amount in
  the principal column (probable, not measured).
- cmp: 62 rows move from `owner_review` to equal; 8 are equal today and would become differences; 29 are not compared.
- Unsure: 1 Apollo position rests on an unsure vocabulary line ("Common Equity - Special Purpose Vehicles").
- RECOMMENDATION:
- Implementer's view: ask. Emptying is D17's rule, but here the principal is often a dollar amount; check a few filings first.
- Owner: sign / do not sign / ask

How the 166 unit-count principals of D17 fall: R1a 33, R1b 52, R1c 15, R1d 62, and 4 are no candidate (a tagged zero principal; Blue Owl).
Read with the brief's own definition of R1c ("one of the 166, not R1a or R1b"), R1c would be 77 (15 + 62). R1 also reaches 40 positions
outside the 166 (Blue Owl 30, HPS 9, Apollo 1, as C8 found).

## R2 the PIK-only rate needs a debt class

What the records say: the numeric reading of a row with only a PIK tag (`pik_only_is_coupon`, `pik_only_is_margin`) is WITHHELD on every
such row, pending "the printed rate type and the loan class" (`seeds/action_field.csv`, controller ruling 2026-11-23; slice 4 owner ruling 1:
"Wait for printed text. No fund-level PIK-only rule now"). So the list is the values the reading would publish. The class read supplies the
loan test; the printed reference rate (text slice R, `int_text_rate_read`) supplies the rate type.

### R2a: coupon reading (no printed reference rate)

- What would change: the all-in rate is set to the PIK rate (kind all_in) and the cash leg to 0 (slice 4 owner ruling 3).
- 504 positions (Ares 304, Blue Owl 75, Apollo 63, HPS 62); latest quarter 32 positions, 1,185.8.
- cmp: the 406 rows `printed_rate_type_and_loan_class_not_read` all move to equal; 54 Apollo rows `identifier_text_not_read` move to equal;
  12 Ares rows are both empty today and would become `production_empty` (production has no rate on them); 32 not compared. Cash leg: 418
  rows both empty today become `production_empty` (production leaves the cash leg empty; your ruling 3 says 0); 54 Apollo rows move to equal.
- Unsure: the 12 Ares rows above are "Loan instrument units" of CFC Funding LLC, read as loan by an unsure vocabulary line (13 positions
  `unsure_rule`). One group of Blue Owl "Unsecured notes" (23 positions) gets a rate of 0.48; production holds the same value. It looks like
  a scale question, not a class question.
- RECOMMENDATION:
- Implementer's view: sign, except that the 13 unsure-rule positions should wait for the vocabulary line.
- Owner: sign / do not sign / ask

### R2b: margin reading (a printed reference rate, fund declares the margin reading)

- What would change: the spread is set to the PIK rate; the all-in rate stays empty.
- 303 positions (Blue Owl 215, HPS 88); latest quarter 26 positions, 578.4.
- cmp: the 287 spread rows `printed_rate_type_and_loan_class_not_read` move to equal; 16 not compared.
- Unsure: your 2026-11-27 answer made `spread` the total margin and `pik_spread` a PIK margin over a reference rate. On a PIK-only row the
  total margin is the PIK margin, so setting `spread` agrees with it, but `pik_spread` is not set here (it is a text read field).
- RECOMMENDATION:
- Implementer's view: sign.
- Owner: sign / do not sign / ask

Not reached by R2: 3 Apollo debt rows with a printed reference rate (the fund declares only the coupon reading; production has no rate on
them either), and every PIK-only row on equity (that is R3).

## R3 a PIK dividend on preferred equity as an all-in rate (owner question 4)

What is published today on these rows: the PIK rate (the tag); the all-in rate and the cash leg are empty (`text_not_read`, the withheld
PIK-only reading). The text read of slice R (`int_text_rate_read`, read side, published by no model) holds the printed "#% PIK" coupon as an
all-in rate on the Ares rows; the slice R record says: "If a PIK dividend is not an all-in rate, the 893 equity and fund values are wrong in
meaning; decide in slice C."

- If "yes": the all-in rate is set to the PIK rate (kind all_in) and the cash leg to 0. That is what R3a and R3b list.
- If "no": no published value changes. The read-side all-in rate of slice R on these rows is then wrong in meaning and should be held there
  (a change to the rate read, not part of this task).

### R3a: preferred equity

- 834 positions (Ares 716, Blue Owl 118); latest quarter 60 positions, 2,470.2.
- cmp: 774 rate rows and 774 cash rows are both empty today and would become `production_empty` (production holds no rate); 60 not compared.
- RECOMMENDATION:
- Implementer's view: ask. A PIK dividend is a return on the position, but `interest_rate` feeds income; mixing dividends into it changes
  every yield built on it.
- Owner: sign / do not sign / ask

### R3b: other equity and fund positions with only a PIK rate

- 214 positions (Ares 181, HPS 18, Blue Owl 15); latest quarter 12 positions, 103.9.
- cmp: 202 rows both empty today become `production_empty`; 12 not compared.
- Unsure: a common equity or unit position with a PIK rate is odd in itself (constraint K11 lists them).
- RECOMMENDATION:
- Implementer's view: do not sign. If "yes" on preferred, these still need a look: the class may be wrong.
- Owner: sign / do not sign / ask

How the Ares 893 rows fall: R3a 664, R3b 170 (138 equity_unspecified, 32 common_equity), R2a 12 (the read says loan), and 47 are no
candidate: 46 carry a tagged spread beside the PIK rate (so they are not PIK-only rows) and 1 has no PIK tag. Not reached by R3: 37 Blue Owl
equity rows with a printed reference rate (a PIK margin on a floating preferred).

## R4 no principal on structured equity (owner question 8)

- What would change: the principal of a structured equity position (a CLO equity tranche) would be emptied. The alternative is to keep it as
  a par.
- 259 positions (BCRED); latest quarter 48 positions, 263.1. Example: "Structured Finance Obligations - Equity Instruments", Galaxy 34 Clo
  Ltd, principal 20,000,000.
- What production holds: the principal on 245 of them (equal today); it empties it on the 14 "Units" rows of D27 (`old_wrong`
  `principal_emptied_before_section_reclass`).
- cmp: 14 rows move from `old_wrong` to equal; 245 rows equal today would become `new_empty`.
- Rests on: the class heading "Structured Finance Obligations - Equity Instruments". On the 14 "Units" rows the principal equals cost to the
  dollar, in USD, with a maturity date (slice 5 owner item b). The column header "Par Amount/Units" does not settle it.
- RECOMMENDATION:
- Implementer's view: do not sign. The numbers look like a par (principal equals cost, a maturity date), and production keeps 245 of 259.
- Owner: sign / do not sign / ask

## What signing would need next

A signed rule changes `int_field_classed` only. Nothing reads it yet: the readers of the corrected values today are `cmp_amount`,
`cmp_rate` and `cmp_row_set` (no mart reads this layer's values yet; that is slice 6). They, and any slice 6 mart, would have to read
`int_field_classed` (and take the rate kind all_in for a signed R2a or R3 rate) before a signature shows anywhere.
