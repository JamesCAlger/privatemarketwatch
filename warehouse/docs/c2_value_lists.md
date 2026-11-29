# Class value lists and roll-up (task C2), for owner review

Date 2026-11-29. Branch `warehouse-text-slice-c`. Seeds: `seeds/class_category.csv`, `class_lien.csv`, `class_type.csv`,
`class_rollup.csv`, `class_prod_value.csv`. Model `int_class_rollup`.

Slice C reads three fields per position from what the filing prints: category, lien, instrument type. These lists are
the only values those fields may take, the same for every fund. The roll-up maps them to production's six class fields.
No printed text is mapped to a value here; that is task C3.

How to read the counts. "Texts" and "positions" come from a draft reading by word patterns of the two C0 inventories
(a scratch file, not tracked, not a rule). They are rough. They show that each value is used and roughly how much. The
real mapping is the C3 sheet. Instrument-text positions count each position once. Heading positions count a position
once per heading level, so a position under two class headings counts twice; heading totals are larger than the
number of positions.

## 1. category

| Value | Definition | Printed example | Texts (cell / heading) | Positions (cell / heading) |
|---|---|---|---|---|
| loan | A loan: a term loan, revolver, delayed draw loan or other loan facility. | First lien senior secured loan | 36 / 0 | 31,046 / 0 |
| debt_security | A bond or note that is not a loan. | Unsecured notes | 16 / 0 | 644 / 0 |
| debt_unspecified | The page says debt but not whether it is a loan or a bond. NEW. | First Lien Debt | 3 / 24 | 950 / 44,021 |
| structured_debt | A rated or debt tranche of a CLO or other securitisation. | Structured Finance Obligations - Debt Instruments | 17 / 2 | 683 / 1,142 |
| structured_equity | The equity or subordinated-note tranche of a CLO or other securitisation. | Structured Finance Obligations - Equity Instruments | 0 / 1 | 0 / 265 |
| structured_unspecified | A CLO or securitisation investment; the page does not say debt or equity tranche. NEW. | Structured Finance Investments | 0 / 5 | 0 / 2,250 |
| preferred_equity | Preferred stock or preferred units of a company. | Series A preferred stock | 59 / 0 | 1,918 / 0 |
| common_equity | Common stock or common units of a company. | Common stock | 47 / 0 | 2,495 / 0 |
| equity_unspecified | The page says equity, units, shares or interests, but not common or preferred. | Class A Units | 81 / 13 | 3,561 / 3,141 |
| warrant | A right to buy shares or units of a company. | Warrant to purchase shares of common stock | 40 / 0 | 595 / 0 |
| fund_interest | An interest in a fund, joint venture or investment vehicle. | Investments in Joint Ventures | 1 / 7 | 2 / 209 |
| derivative | A swap, forward, option or other derivative contract. | (none printed today) | 0 / 0 | 0 / 0 |
| cash | Cash or a cash equivalent. | Cash and Cash Equivalents | 0 / 1 | 0 / 31 |
| other | An instrument the page names that is none of the above. | Participation rights | 1 / 0 | 11 / 0 |

Six cell texts carry no class at all ("Class I", "Premier Class", "Investor Class", and on one fund "Class A", "Class B",
"Class C"; 41 positions). They take their category from the heading.

The draft put LP, LLC and membership interests under equity_unspecified. Whether a fund's "LP Interest" is a fund
interest or equity in a company is a per-fund question for C3 (production splits these texts both ways).

Only loan, debt_security and debt_unspecified may carry a lien (column `takes_lien`).

## 2. lien

Empty means the text does not state a lien. Equity has none.

| Value | Definition | Printed example | Texts (cell / heading) | Positions (cell / heading) |
|---|---|---|---|---|
| first_lien | First lien, as printed; not unitranche and not last-out. | First lien senior secured loan | 29 / 6 | 30,361 / 32,306 |
| first_lien_last_out | First lien, last-out tranche, as printed. | (none printed today) | 0 / 0 | 0 / 0 |
| unitranche | Unitranche, as printed. | (none printed today) | 0 / 0 | 0 / 0 |
| second_lien | Second lien, as printed. | Second lien senior secured loan | 7 / 6 | 1,134 / 1,523 |
| other_secured | Secured, printed as neither first nor second lien ("other secured"). | Other Secured Debt | 0 / 2 | 0 / 78 |
| secured_unspecified | Secured, the lien is not stated. | Senior secured notes | 2 / 0 | 3 / 0 |
| unsecured | Unsecured, as printed. | Unsecured notes | 4 / 3 | 161 / 549 |
| subordinated | Subordinated, as printed (including senior subordinated). | Senior subordinated loan | 9 / 0 | 939 / 0 |

No text or heading in the five funds says "unitranche" or "last out" (all quarters). One fund tags a unitranche member
on its subtotal table (C0 section 4), so the value can be checked against that tag later. The two values are kept.

## 3. instrument_type

The form of the instrument, from the cell. Empty means no form is printed. A plain "loan" prints no form: "First lien
senior secured loan" has an empty type.

| Value | Definition | Printed example | Texts (cell) | Positions (cell) |
|---|---|---|---|---|
| term_loan | A term loan that is not stated to be delayed draw. | First Lien Secured Debt - Term Loan | 8 | 3,992 |
| delayed_draw | A term loan or note drawn in parts after closing (delayed draw, multi-draw). | First lien senior secured delayed draw term loan | 10 | 2,946 |
| revolver | A revolving loan or revolving facility. | First lien senior secured revolving loan | 7 | 6,893 |
| bond_or_note | A bond or note, including convertible bonds and notes. | First Lien Secured Debt - Corporate Bond | 16 | 644 |
| certificate | A certificate (for example a subordinated certificate). | Subordinated certificates | 1 | 17 |
| clo_tranche | A named tranche of a CLO or securitisation printed as a class letter. | Class ER | 17 | 683 |
| shares | Stock or shares, common, preferred or unstated; the category says which. REPLACES common and preferred. | Series A preferred stock | 66 | 1,973 |
| units | Units, common, preferred or unstated; the category says which. | Class A Units | 84 | 4,322 |
| lp_or_llc_interest | A limited partnership, LLC or membership interest. | Limited Partnership Interest | 33 | 1,420 |
| warrant | A warrant. | Warrant to purchase shares of common stock | 40 | 595 |
| other | A form the page names that is none of the above (a facility, participation rights). | Participation rights | 4 | 62 |
| (empty) | No form printed. | First lien senior secured loan | 21 | 18,399 |

One fund's commitments table prints the type in a heading ("delayed draw debt commitments", "revolving debt
commitments"; 332 and 130 positions). The cell leads for type (owner answer 1); the heading is the check.

## 4. The roll-up to production's fields

Production's values (measured on its published rows, `scripts/text/q_c2_1_prod_value_sets.sql`, seed `class_prod_value`):
asset_category LOAN, EQUITY_COMMON, EQUITY_PREFERRED, FUND, OTHER, CASH; lien_position First Lien, Second Lien,
Unsecured, empty; instrument_type Term Loan, Delayed Draw Term Loan, Revolver, empty; asset_class PRIVATE_CREDIT,
PRIVATE_EQUITY, STRUCTURED_CREDIT, OTHER, REAL_ESTATE, CASH; exposure_type DIRECT, FUND, LIQUID; index_classification
DIRECT_LENDING, COMMON_EQUITY, PREFERRED_EQUITY, STRUCTURED_CREDIT, PRIVATE_EQUITY_FUND, PRIVATE_CREDIT_FUND,
UNCLASSIFIED, DIRECT_REAL_ESTATE, CASH. Every roll-up target is one of these (test).

The roll-up also needs the issuer kind: `company` or `fund_vehicle`. Production decides exposure and the fund
classes from whether the issuer is a fund, not from the instrument. Slice C gets it from category `fund_interest`
(always a fund vehicle) and from task C10's `issuer_category` corrections. Otherwise the issuer is a company (production's
own default).

"undecided" means production decides the field from words in the fund's name (credit words against private equity
words). These fields do not hold that, so no value is given. Those positions will show as a cause in task C11.

By category (issuer company / issuer fund vehicle where they differ):

| category | asset_category | asset_class | index_classification | exposure_type |
|---|---|---|---|---|
| loan, debt_security, debt_unspecified | LOAN | PRIVATE_CREDIT | DIRECT_LENDING / PRIVATE_CREDIT_FUND | DIRECT / FUND |
| structured_debt, structured_unspecified | LOAN | STRUCTURED_CREDIT | STRUCTURED_CREDIT | DIRECT / FUND |
| structured_equity | EQUITY_COMMON | STRUCTURED_CREDIT | STRUCTURED_CREDIT | DIRECT / FUND |
| preferred_equity | EQUITY_PREFERRED | PRIVATE_EQUITY / undecided | PREFERRED_EQUITY / undecided | DIRECT / FUND |
| common_equity, equity_unspecified, warrant | EQUITY_COMMON | PRIVATE_EQUITY / undecided | COMMON_EQUITY / undecided | DIRECT / FUND |
| fund_interest (fund vehicle only) | FUND | undecided | undecided | FUND |
| derivative | OTHER | OTHER | UNCLASSIFIED | DIRECT / FUND |
| cash | CASH | CASH | CASH | LIQUID |
| other | OTHER | OTHER / undecided | UNCLASSIFIED / undecided | DIRECT / FUND |

Lien (only where the issuer is a company; production keeps a lien only on DIRECT_LENDING rows):

| lien | lien_position |
|---|---|
| first_lien, first_lien_last_out, unitranche | First Lien |
| second_lien | Second Lien |
| unsecured, subordinated | Unsecured |
| other_secured, secured_unspecified | empty |
| empty, or any lien where the issuer is a fund vehicle | empty |

Instrument type: term_loan to Term Loan, delayed_draw to Delayed Draw Term Loan, revolver to Revolver; every other type
and no type to empty.

Combinations that make no sense get no roll-up: a lien on a category that takes none (equity, warrant, fund interest,
structured, derivative, cash, other), and fund_interest with a company issuer. Such a read is a finding (task C8). 900 of
the 3,024 combinations are allowed; each has a rule for all six fields (test).

The rule file has 73 rows. The most specific matching row wins. Two rows of equal specificity matching the same
combination are an error (test).

## Choices for the owner

Each is built as recommended. Change any by editing a seed row.

1. **instrument_type `common` and `preferred` replaced by `shares`.** "Preferred units" fitted both `preferred` and
   `units`; "Series B shares" and "Class A redeemable shares" fitted neither. With `shares`, the type is the form
   only and the category says common or preferred. Cost of keeping the draft: C3 needs a precedence rule for every
   text that names both a class and a form, texts with stock or shares and no class have no type, and type repeats
   category. Cost of the change: the list differs from the one in the plan's scope table.
2. **New category `debt_unspecified`.** Headings "First Lien Debt", "Second Lien Debt", "Unsecured Debt", "Other Secured
   Debt", "Debt Investments" (about 44,000 heading positions) say debt, not loan. Recommendation: read them as
   debt_unspecified; it rolls up to LOAN like loan. Cost: a little more to read. Alternative: read them as loan; cost: the
   layer says "loan" where the page does not, and a bond under a debt heading becomes a loan.
3. **New category `structured_unspecified`.** "Structured Finance Obligations", "Structured Finance Investments",
   "Structured Finance" (5 heading texts, about 2,250 heading positions) do not say debt or equity tranche. Without it
   they would be forced into structured_debt or structured_equity.
4. **other_secured and secured_unspecified roll up to an empty lien.** Production has no "other secured" value.
   Alternatives: First Lien (production's word rule reads "senior secured" as first lien) or Unsecured. Cost of empty:
   C11 will show differences where production holds a lien (on the C0 inventory, 22 "Other Secured Debt" positions where
   production says Unsecured and 1 "Senior secured notes" where it says First Lien). Cost of a lien: the layer claims a
   lien the page does not print.
5. **subordinated rolls up to Unsecured.** That is production's rule (any "subordinat" word gives Unsecured). The lien
   list keeps subordinated apart.
6. **debt_security rolls up to LOAN.** Production's code has DEBT, but no published row of the five funds holds it, so
   DEBT is not in the measured set. Cost: bonds and loans are one class in the roll-up, as in production today.
7. **structured_equity rolls up to asset_category EQUITY_COMMON.** Production holds LOAN on most CLO equity rows
   (a keyword read on "Subordinated Notes"). Alternative: LOAN, to match production. Cost of EQUITY_COMMON: C11
   differences on those rows (an expected cause, `structured_credit_mapping`). asset_class and index_classification are
   STRUCTURED_CREDIT either way.
8. **A debt claim on a fund vehicle** (owner question 7) rolls up to PRIVATE_CREDIT, PRIVATE_CREDIT_FUND, exposure FUND,
   no lien. Production holds the one example (16 positions of subordinated certificates) as LOAN, Unsecured,
   DIRECT_LENDING, DIRECT. Alternative: treat it as a loan to a company, which matches production and loses the fund
   nature.
9. **Warrants roll up to COMMON_EQUITY and PRIVATE_EQUITY.** Production's word list does the same.
10. **The issuer kind defaults to company.** Where neither category fund_interest nor a C10 correction says fund, the
    issuer is taken as a company. That is production's default. Cost: equity in a fund vehicle that is printed as plain
    equity rolls up as company equity until a correction says otherwise.
11. **Undecided rather than a fallback.** Fund interests and equity in fund vehicles get no asset_class or
    index_classification. Alternative: UNCLASSIFIED and OTHER. Cost of the alternative: those are production's own
    "no signal" values, so a fallback would look like agreement where production found a signal.

## What these lists cannot show

- That a mapping row is right. A list says what a value means; whether a printed text takes it is C3 and the checks
  of C4 to C7.
- Whether production's roll-up definitions are right. The roll-up copies production's rules where they are rules on
  these fields, and departs from them where production reads words in names (structured credit, real estate, fund
  kind).
- The draft counts are a word-pattern reading of the inventories, not a measurement of the C3 mapping.
