# Class value lists and roll-up (task C2), for owner review

Date 2026-11-29 (fix round 1 the same day). Branch `warehouse-text-slice-c`. Seeds: `seeds/class_category.csv`,
`class_lien.csv`, `class_type.csv`, `class_rollup.csv`, `class_prod_value.csv`. Models `int_class_rollup`,
`int_class_rollup_resolved` (the one later tasks read).

Slice C reads three fields per position from what the filing prints: category, lien, instrument type. These lists are
the only values those fields may take, the same for every fund. The roll-up maps them to production's six class fields.
No printed text is mapped to a value here; that is task C3.

**The rule for mapping a text (controller ruling 3).** A text is mapped only to what it states by itself in that fund.
Where a text can mean two things, the field is left empty for that text and the other page source decides (the class
heading, by owner answer 1), or the text stays listed as undecided. A C3 rule may depend on the category read from the
heading (for example: a bare class letter is a CLO tranche only under a structured-finance heading). The lists define
meanings; they do not make every text decidable alone. Section 5 names the texts that need a deciding rule.

How to read the counts. "Texts" and "positions" come from a draft reading by word patterns of the two C0 inventories
(a scratch file, not tracked, not a rule). They are rough. They show that each value is used and roughly how much. The
real mapping is the C3 sheet. Instrument-text positions count each position once. Heading positions count a position
once per heading level, so heading totals are larger than the number of positions.

## 1. category

| Value | Definition | Printed example | Texts (cell / heading) | Positions (cell / heading) |
|---|---|---|---|---|
| loan | The page says loan (term loan, revolver, delayed draw loan, loan facility). | First lien senior secured loan | 34 / 0 | 31,024 / 0 |
| debt_security | A bond, note or certificate that is not a loan. | Unsecured notes | 18 / 0 | 666 / 0 |
| debt_unspecified | The page says debt, or names a debt class, without saying loan, bond or note. NEW. | First Lien Debt | 3 / 22 | 950 / 43,170 |
| structured_debt | A debt tranche of a CLO or securitisation, where the page says structured finance and debt. | Structured Finance Obligations - Debt Instruments | 0 / 2 | 0 / 1,142 |
| structured_equity | The equity tranche of a CLO or securitisation, where the page says structured finance and equity. A cell "Subordinated Notes" alone does not say it. | Structured Finance Obligations - Equity Instruments - non-controlled/non-affiliated | 0 / 1 | 0 / 265 |
| structured_unspecified | A CLO or securitisation investment where the page does not say debt or equity tranche. NEW. | Structured Finance Investments | 0 / 5 | 0 / 2,250 |
| preferred_equity | Preferred or preference stock, units or interests. | Series A preferred stock | 59 / 0 | 1,918 / 0 |
| common_equity | Common or ordinary stock, units or interests. | Common stock | 47 / 0 | 2,495 / 0 |
| equity_unspecified | The page says equity, units, shares or interests, but not common, ordinary or preferred. | Class A Units | 81 / 10 | 3,561 / 2,109 |
| warrant | A right to buy shares or units of a company. | Warrant to purchase shares of common stock | 40 / 0 | 595 / 0 |
| fund_interest | An interest the page itself calls a fund, joint venture or investment vehicle. Whether the issuer is a fund is the issuer kind, not this. | Investments in Joint Ventures | 1 / 7 | 2 / 209 |
| derivative | A swap, forward, option or other derivative contract. | (none printed today) | 0 / 0 | 0 / 0 |
| cash | Cash or a cash equivalent. | Cash and Cash Equivalents | 0 / 1 | 0 / 31 |
| other | An instrument the page names that is none of the above. | Participation rights | 1 / 0 | 11 / 0 |
| (no category from this source) | The text states no category; the other source decides. | Class ER | 23 / 5 | 724 / 1,883 |

Only loan, debt_security and debt_unspecified may carry a lien (column `takes_lien`).

Parents (controller ruling 8, added in task C3; seed column `parent`): debt_unspecified is the parent of loan and
debt_security; equity_unspecified of common_equity, preferred_equity and warrant; structured_unspecified of
structured_debt and structured_equity. Where a heading gives the parent and the cell a child, task C4 will publish the
cell's value and count it as agreement.

## 2. lien

Empty means the text does not state a lien. Equity has none.

| Value | Definition | Printed example | Texts (cell / heading) | Positions (cell / heading) |
|---|---|---|---|---|
| first_lien | First lien, as printed; not unitranche and not last-out. | First lien senior secured loan | 29 / 6 | 30,361 / 32,306 |
| first_lien_last_out | First lien, last-out tranche, as printed. | (none printed today) | 0 / 0 | 0 / 0 |
| unitranche | Unitranche, as printed. | (none printed today) | 0 / 0 | 0 / 0 |
| second_lien | Second lien, as printed. | Second lien senior secured loan | 7 / 6 | 1,134 / 1,523 |
| other_secured | Secured, printed as neither first nor second lien ("other secured"). | Other Secured Debt | 0 / 2 | 0 / 78 (77 positions: one position sits under both texts at two levels) |
| secured_unspecified | Secured, the lien is not stated. | Senior secured notes | 2 / 0 | 3 / 0 |
| unsecured | Unsecured, as printed. | Unsecured notes | 4 / 3 | 161 / 549 |
| subordinated | Subordinated, as printed (including senior subordinated). | Senior subordinated loan | 9 / 0 | 939 / 0 |

No text or heading in the five funds says "unitranche" or "last out" (all quarters). One fund tags a unitranche member
on its subtotal table (C0 section 4). The two values are kept.

## 3. instrument_type

The form of the instrument, from the cell. Empty means no form is printed. A plain "loan" prints no form.

| Value | Definition | Printed example | Texts (cell) | Positions (cell) |
|---|---|---|---|---|
| term_loan | A term loan that is not stated to be delayed draw. | First Lien Secured Debt - Term Loan | 8 | 3,992 |
| delayed_draw | A term loan or note drawn in parts after closing (delayed draw, multi-draw). | First lien senior secured delayed draw term loan | 10 | 2,946 |
| revolver | A revolving loan or revolving facility. | First lien senior secured revolving loan | 7 | 6,893 |
| bond_or_note | A bond or note, including convertible bonds and notes. | First Lien Secured Debt - Corporate Bond | 16 | 644 |
| certificate | A certificate (for example a subordinated certificate). | Subordinated certificates | 1 | 17 |
| clo_tranche | A CLO or securitisation tranche printed as a class letter, only where a structured-finance heading says so. A bare class letter alone gives no type. | Class ER (only under a structured-finance heading) | up to 17 | up to 683 |
| shares | Stock or shares, common, preferred or unstated; the category says which. REPLACES common and preferred. | Series A preferred stock | 66 | 1,973 |
| units | Units, common, preferred or unstated; the category says which. | Class A Units | 84 | 4,322 |
| lp_or_llc_interest | An interest: limited partnership, LLC, membership or other ownership interest printed as an interest. | Limited Partnership Interest | 33 | 1,420 |
| warrant | A warrant. | Warrant to purchase shares of common stock | 40 | 595 |
| other | A form the page names that is none of the above (a facility, participation rights). | Participation rights | 4 | 62 |
| (empty) | No form printed. | First lien senior secured loan | 21 | 18,399 |

## 4. The roll-up to production's fields

Production's values (measured on its published rows, `scripts/text/q_c2_1_prod_value_sets.sql`, seed `class_prod_value`,
re-checked on every full build by test `cmp_class_prod_value_drift`): asset_category LOAN, EQUITY_COMMON,
EQUITY_PREFERRED, FUND, OTHER, CASH; lien_position First Lien, Second Lien, Unsecured, empty; instrument_type Term Loan,
Delayed Draw Term Loan, Revolver, empty; asset_class PRIVATE_CREDIT, PRIVATE_EQUITY, STRUCTURED_CREDIT, OTHER,
REAL_ESTATE, CASH; exposure_type DIRECT, FUND, LIQUID; index_classification DIRECT_LENDING, COMMON_EQUITY,
PREFERRED_EQUITY, STRUCTURED_CREDIT, PRIVATE_EQUITY_FUND, PRIVATE_CREDIT_FUND, UNCLASSIFIED, DIRECT_REAL_ESTATE, CASH.
Every roll-up target is one of these (test).

The roll-up also needs the issuer kind: `company` or `fund_vehicle`. Production decides exposure and the fund classes
from whether the issuer is a fund. Slice C gets it from category `fund_interest` (always a fund vehicle) and from task
C10's `issuer_category` corrections. Otherwise the issuer is a company (production's default).

Since task C3 fix round 1 (controller ruling 11) the page can also state the issuer kind: a `class_text` rule may carry
`issuer_kind = fund_vehicle` where the printed text names a fund, joint venture or vehicle (an industry heading such as
"Investment Funds and Vehicles", a joint venture section, a cell such as "Vehicle Units"). Such a heading states the issuer
kind and no category; the cells under it keep their own category. `company` is never stated by a text; it stays the
default. Task C4 reads the field; nothing reads it yet.

"undecided" means production decides the field from words in the fund's name. These fields do not hold that, so no
value is given.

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

Lien (only where the issuer is a company; production keeps a lien only on DIRECT_LENDING rows): first_lien,
first_lien_last_out, unitranche to First Lien; second_lien to Second Lien; unsecured, subordinated to Unsecured;
other_secured, secured_unspecified, no lien, or any lien with a fund-vehicle issuer to empty.

Instrument type: term_loan to Term Loan, delayed_draw to Delayed Draw Term Loan, revolver to Revolver; every other type
and no type to empty.

The resolved form (`int_class_rollup_resolved`) has one row per combination with the six targets and a status:
`complete` (six values: 828 combinations), `undecided` (a rule for every field, one or more undecided: 72, all with a
fund-vehicle issuer: fund_interest, and preferred, common, unspecified equity, warrant and other in a fund vehicle),
`incomplete` (a field has no rule: 2,124). Incomplete is exactly the combinations that make no sense: a lien on a
category that takes none, and fund_interest with a company issuer. Such a read is a finding (task C8), never rolled up.
A read with no category has no row and no roll-up. 3,024 combinations in all; tested both ways.

## 5. Texts that need a deciding rule

The lists hold a value for each of these; what the text alone cannot say comes from the source named.

| Text or group | What the cell gives | What decides |
|---|---|---|
| "Subordinated Notes", "Subordinated Note" | debt_security, subordinated, bond_or_note | Under a structured-finance heading the heading gives the category (structured_equity where it says equity instruments) and the lien is not read: "subordinated" there is the tranche, and structured categories take no lien (C3 gives these texts a conditional rule, type only). With no class heading, the cell as given (none today) |
| "LP Interest", "LLC Interest", "Common Equity - Limited Partnership" | equity_unspecified or common_equity as printed, type lp_or_llc_interest | fund_interest only where the page itself says fund, joint venture or investment vehicle (heading or cell). Whether the issuer is a fund is the issuer kind |
| "Common Equity - Special Purpose Vehicles" | common_equity, type other | as above: the vehicle is the issuer kind, not the category |
| Bare class letters ("Class A", "Class E", "Class ER", "Class I", "Premier Class", "Investor Class") | no category, no type | The heading gives the category. clo_tranche only by a C3 rule conditional on a structured-finance heading |
| A heading that states a lien and no category ("First Lien", "Second Lien") | lien only | The cell gives the category, or the position is listed |
| "Equity and other" (heading, and its variants with an affiliation phrase) | equity_unspecified (controller ruling 9, task C3; the C2 fix round had given it no category, which narrowed the owner's rule that the class heading leads) | A cell that says preferred, common or warrant refines it (ruling 8: equity_unspecified is their parent); a cell outside the equity family under it is a listed disagreement in C4 |
| "Loan instrument units" | loan, type units | The text says loan; units is the form. Listed for the owner in C3 |
| "First Lien Secured Debt - Delayed Draw Note" | debt_security (it says note, not loan), first_lien, delayed_draw | as given |
| "Ordinary Shares" | common_equity, shares | as given (ordinary read as common) |
| "Senior preference shares" | preferred_equity, shares | as given (preference read as preferred) |
| "Class B Interest", "Preferred Interest" | equity_unspecified / preferred_equity, type lp_or_llc_interest | as given |
| Two issuer-group headings of one fund whose names end in "Loan" | nothing: they are issuer groups, not class headings | The C3 heading-role rule excludes them |
| "(no instrument text)" | nothing | The heading gives category and lien; type stays empty |
| "Subordinated certificates" (one fund, 17 positions) | debt_security, subordinated, certificate (ruling 4) | as given; the issuer is a fund vehicle (issuer kind) |

No text needed a new value.

## Choices for the owner

Each is built as recommended. Change any by editing a seed row.

1. **instrument_type `common` and `preferred` replaced by `shares`.** "Preferred units" fitted both `preferred` and
   `units`; "Series B shares" fitted neither. Type now holds the form only. Cost of keeping the draft: a precedence rule
   for every text naming both a class and a form, and type repeats category. Cost of the change: the list differs from
   the plan's scope table.
2. **New category `debt_unspecified`** for headings that say debt, not loan ("First Lien Debt", "Debt Investments"). It
   rolls up to LOAN. Alternative: read them as loan; cost: the layer says "loan" where the page does not.
3. **New category `structured_unspecified`** for "Structured Finance (Obligations / Investments)" headings that do not
   say debt or equity tranche. Without it they would be forced into one of the two.
4. **other_secured and secured_unspecified roll up to an empty lien.** Production has no "other secured" value.
   Measured by position: of 77 positions under an "other secured" heading production holds empty on 68 and Unsecured on
   9. Alternative: First Lien or Unsecured; cost: a lien the page does not print.
5. **subordinated rolls up to Unsecured.** That is production's rule.
6. **debt_security rolls up to LOAN.** Production's DEBT is held by no published row of the five funds.
7. **structured_equity rolls up to asset_category EQUITY_COMMON.** Measured: of the 265 positions under a structured
   "equity instruments" heading, production holds LOAN on 223 and EQUITY_COMMON on 42. Alternative: LOAN, to match
   production; cost of EQUITY_COMMON: about 223 differences in C11 (cause `structured_credit_mapping`). asset_class and
   index_classification are STRUCTURED_CREDIT either way.
8. **A debt claim on a fund vehicle** (owner question 7) rolls up to PRIVATE_CREDIT, PRIVATE_CREDIT_FUND, exposure FUND,
   no lien. The one example, subordinated certificates (17 positions, 16 with a production row), is now debt_security,
   subordinated, certificate (controller ruling 4). Production holds those 16 as LOAN, Unsecured, DIRECT_LENDING,
   DIRECT. Alternative: a loan to a company, matching production and losing the fund nature. Measured in task C11 (fix
   round 1): the no-lien part of this choice explains 16 lien rows (cause `rollup_drops_lien_for_fund_vehicle`, this layer
   empty, production Unsecured); the fund-vehicle exposure and index rows of the same positions sit under
   `fund_vehicle_from_page` (ruling 11).
9. **Warrants roll up to COMMON_EQUITY and PRIVATE_EQUITY,** as production's word list does.
10. **The issuer kind defaults to company** where neither fund_interest nor a C10 correction says fund (production's
    default). Cost: equity in a fund vehicle printed as plain equity rolls up as company equity.
11. **Undecided rather than a fallback** for fund interests and equity in fund vehicles. Alternative: UNCLASSIFIED /
    OTHER, production's own "no signal" values, which would look like agreement.
12. **LP and LLC interests are equity, with type lp_or_llc_interest; a fund interest only where the page says fund,
    joint venture or vehicle.** Measured: 1,554 positions print an interest in the cell; production holds EQUITY_COMMON
    on 863, FUND on 466, OTHER 58, EQUITY_PREFERRED 39, LOAN 3, no row 125. Production splits them by words in the
    issuer name. Alternative: read "LP Interest" as fund_interest for a fund; cost: a class the page does not state.
13. **takes_lien is false for structured, equity, warrant, fund, derivative, cash and other.** A lien printed on CLO debt
    or on "senior preferred" gets no roll-up and becomes a C8 finding. Alternative: let structured_debt carry a lien;
    cost: none today (no such text), but production would drop it anyway (no DIRECT_LENDING).
14. **Every type except the three loan types rolls up to an empty production type.** bond_or_note, clo_tranche, shares,
    units and the rest are kept in our field and lost only in production's schema, which has no value for them.
    Production's code also has a Unitranche type; no published row holds it, so it is not used.
15. **equity_unspecified and ordinary shares roll up to common equity** (EQUITY_COMMON, COMMON_EQUITY), as production's
    word rule does for equity without "preferred". Alternative: undecided; cost: about 3,500 cell positions without a
    production class.
16. **The loan / debt_unspecified boundary (ruling 5).** loan only where the page says loan (term loan, revolver, delayed
    draw loan, loan facility); a text that says debt or names a debt class without loan, bond or note is
    debt_unspecified. Both roll up to LOAN, so the boundary changes no production field, only what our layer claims.

## What these lists cannot show

- That a mapping row is right. Whether a printed text takes a value is C3; only the C4 heading-against-cell check tests it, where a fund prints both (corrected 2026-11-30: this said "the checks of C4 to C7"; C6 was removed and C7 was not run).
- Whether production's roll-up definitions are right. The roll-up copies production's rules where they are rules on
  these fields, and departs from them where production reads words in names (structured credit, real estate, fund kind).
- The draft counts are a word-pattern reading of the inventories, not a measurement of the C3 mapping.
