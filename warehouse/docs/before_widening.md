# Before widening beyond the five v0.5 funds

The one list of work put off until the warehouse takes more funds. Add a line here when something is deferred for that
reason; do not leave it only in the document of the slice that found it. Started 2026-12-17 (owner request).

The list was built by a keyword search of `warehouse/docs`, so an item worded another way may be missing.

"Set by" says who placed the item: OWNER, or PROPOSED where the placement is the agent's and not ruled.

## Do before adding any fund

| # | Item | Why | Set by | Source |
|---|---|---|---|---|
| 1 | Tune the 40 heaviest build nodes | They took 61 pct of a 30-minute build on five funds (2026-12-11) | OWNER | `2026-12-11-slices-6-7-spec.md` section 4 |
| 2 | Incremental builds by filing | No build by filing exists today | OWNER | same |
| 3 | A written procedure to take on a new fund: wrapper copy, layout rules from two fitted filings, holdout record, acceptance run, ledger | No such document exists | PROPOSED | `HANDOFF.md`, "Next" after the totals slice, item 1 |
| 4 | Grade the production rules that fired only on other funds, or on these five in an earlier batch | The coverage map covers only what fired on the five funds in batch b1116a; the rest could be dropped silently | PROPOSED | `s0_rule_coverage_map.md`; `baseline_slice6_s0_2026-12-14.md` |

## Do when a fund needs it

| # | Item | What shows it is needed | Set by | Source |
|---|---|---|---|---|
| 5 | PIK by footnote: give the existing `pik` status to marked positions | The fund marks individual loans (see below) | OWNER 2026-12-17 | this file |
| 6 | PIK-only non-accrual as its own status, or a ruling that it counts as non-accrual | Varagon and Barings use such a footnote | PROPOSED | this file |
| 7 | Two-digit years in printed maturities (m/d/yy, mm/yy) | Maturity cells reading `not_a_date`; production reads these forms | PROPOSED | `s1_maturity_design.md` 4.2 |
| 8 | K10, component reading: a rare text shape built from known parts inherits their readings | Many rare shapes in a fund's rate text | PROPOSED | `2026-11-26-text-plan.md` |
| 9 | Commitment heading pattern (`commitment_heading_pattern`) | It rests on Blue Owl's wording; read the new fund's headings before relying on it | PROPOSED | `docs/agent_changelog.md`, 2026-12-16 |
| 10 | Footnote numbers and markers: one global read, no per-filer rule | It reads all five funds; a sixth may print numbers another way (the unresolved-marker test would show it) | PROPOSED | `slice_f_owner_review.md` J1; `baseline_text_footnote_link_f1_2026-12-10.md` |
| 11 | Class vocabulary and footnote wording rules for the fund | Always: both are per fund. New rows, not new code | PROPOSED | `2026-11-29-text-slice-c-plan.md`; `HANDOFF.md`, slice F |
| 12 | Commitments table header layouts (macro `commitment_table_layout`: three layouts, read per layout) | A layout not seen before reads nothing: the fund's `commitment_status` check then has no table and raises nothing. Count the fund's tables read per filing (`int_commitment_company`) against its filings | PROPOSED | `footnote_statuses_account.md`, sections 4 and 9 |
| 13 | A ruling per fund on its "undrawn" wording | A fund whose footnote says nothing was drawn gets `undrawn` only if the owner rules that wording so (one Ares wording today); a "position or portion thereof" wording gives `partly_drawn` or `unclear`, never `undrawn` | PROPOSED | `HANDOFF.md`, "State after the footnote statuses slice" |

## PIK by footnote: what was measured (2026-12-17)

Scan of the footnotes in the latest cached XBRL filing of the active cohort funds, for PIK wording. The count is facts
tagged to the footnote, not loans: one loan can carry several.

| Fund | Wording | Tagged facts |
|---|---|---:|
| Bain Capital Private Credit | all or a portion of the debt investment includes PIK during the period | 180 |
| Trinity Capital | interest on this loan includes a PIK provision | 138 |
| New Mountain Guardian IV | all or a portion of interest contains PIK | 42 |
| NMF SLF I | the same | 30 |
| Fortress Private Lending | interest rate includes 1.00 % of PIK | 8 |
| Overland Advantage | a PIK election for up to two-thirds, or up to one-third, of the interest | 6 each |
| Varagon Capital | non-accrual on the PIK part of the interest only (at 2025-12-31) | 56 |
| Barings Private Credit | PIK non-accrual investment | 6 |

- In the five funds no footnote marks an individual position as PIK. HPS says that certain investments have a PIK
  provision, without naming them; Blue Owl mentions PIK only in a note on additions.
- Production does not use footnotes for PIK. It uses the position's PIK rate (terms) and tagged PIK income or accrual
  (current payment).
- Not checked: whether production has a PIK rate for the loans these funds mark. If not, that is a production gap.
- Limits: one filing per fund, a keyword match, only the first wordings of each fund read. A fund not in the table is
  not shown to have no such footnote.
