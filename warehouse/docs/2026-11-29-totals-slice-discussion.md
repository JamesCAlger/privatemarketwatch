# Totals and subtotals: state of the discussion (2026-11-29), for the owner to pick up

Not a plan. Nothing here is built. This records where the brainstorm stood when the owner took the totals work out of
text slice C (2026-11-29, in session) to plan it as its own slice later. Branch at the time: `warehouse-text-slice-c`.

Agreement of a sum with a filed total shows the bucket adds up. It does not show any row is right. No page was read
by a person.

## 1. Why this came up

Slice C reads class, lien and instrument type from what the filer prints. Every check inside slice C compares two
texts the same filer typed (heading against cell, page against label). The filers' own totals are the first numbers
that were computed separately. The plan's task C6 ("fund-level totals") was meant to use them. In discussion it grew
from one task into a piece of work that touches the row roles, the page model and a reconciliation model, and that
serves industry (slice I) and the fund-level reconciliation (slice 6) as much as class.

## 2. Decisions the owner has made

| Date | Decision |
|---|---|
| 2026-11-29 | The totals work is removed from slice C and becomes its own slice, to be planned with the owner. Slice C finishes without it; that is recorded as a limit of slice C (section 8) |
| 2026-11-29 | Preference, not yet a final design: extend the existing row ROLE to cover subtotals, and do not add ever more columns to the row table |
| 2026-11-29 | Direction, not yet a final design: break the aggregate role down into totals and subtotals so that positions can be compared against each total |
| 2026-11-29 | Positions against a subtotal should use the iXBRL and the printed page (which rows sit under which total), not a mapping from our class values to the filer's buckets |

The owner said he had not finished brainstorming "exactly what it does and where it fits". Sections 6 and 7 are the
controller's proposal and the open questions, not agreed design.

## 3. What the warehouse does today (read from the code, 2026-11-29)

Every tagged context gets one role (`int_source_row`, rules in order, first match decides):

| Rule | Test | Role |
|---|---|---|
| 0 | The filing is not the one selected for its quarter | superseded |
| 1 | The context has no investment-identifier member | not_schedule |
| 2 | The date is not the filing's period end | comparative |
| 3 | No fair value | not_schedule |
| 4, 5 | The identifier's label reads as a total, net assets, an affiliation heading, or the cash bucket (`int_role_text`, seed `role_pattern`) | aggregate |
| 6 | The label is a prefix of other rows' labels and its fair value and cost equal their sum (`int_role_subtotal`) | aggregate |
| 7 to 9 | The rest | position |

Cross-check: a row called an aggregate that carries loan or share terms becomes `unresolved`.

So `aggregate` exists, but only for totals the filer tagged with an investment identifier (totals inside the
schedule's identifier space). A class total such as "first lien debt" is tagged with a class member and NO identifier:
rule 1 fires first and it lands in `not_schedule`, together with borrowings, share classes, roll-forwards and every
note table. Nothing distinguishes it.

## 4. What was measured (task C0; `baseline_text_class_2026-11-29.md` sections 4 and 5)

Queries: `warehouse/scripts/text/q_c0_4a` to `q_c0_4h` (tagged), `q_c0_5a` to `q_c0_5c` (printed).

**No filer tags class on a position.** Every position context carries only the identifier (0 pct, five funds).

**All five tag class totals on separate contexts.** Fair-value facts at period end, one member, no identifier:

| Fund | Axis of the class totals | Members read as classes | Tagged total member |
|---|---|---|---|
| Ares | InvestmentTypeAxis | 7 (plus 3 that are parts of another) | none |
| BCRED | InvestmentTypeAxis | 6 | `InvestmentPortfolioMember` |
| Blue Owl | FinancialInstrumentAxis (its InvestmentTypeAxis always has a second axis) | 8 | none |
| Apollo | InvestmentTypeAxis | 4 to 6 | none |
| HPS | InvestmentTypeAxis, and FinancialInstrumentAxis without the joint venture | 7 to 9 | `TotalInvestmentsMember` (ex joint venture) |

The members sum to the fund's total fair value in 77 of 77 fund-quarters, after five recorded exceptions. That tie was
FITTED: the reading of the members was made with the sums in view. It shows the tagged members cover the total. It
tests no position.

Things found in the members that any design must handle:
- **Twin names**: one amount under two member names, for some quarters only (BCRED unsecured, 4 quarters; HPS "other
  secured", 2 quarters, with DIFFERENT values in the two members: the first measurement dropped the wrong one and
  reported a false 9.5M gap; Apollo common equity, 1 quarter).
- **Parts of another member**: Ares unitranche is part of first lien (adding it would overshoot by 22 to 45 pct);
  BCRED structured debt and equity are parts of structured finance.
- **Members that name no class**: Ares "other aggregated investments", 2.6B, about 9 pct of the fund.
- **Members that are not classes**: cash, restricted, totals; one HPS member whose value does not match its name.
- **A context with two members** (class by affiliation, class by industry) is a breakdown of a breakdown.
- **Basis**: Apollo's total excludes cash; HPS has one total with its joint venture and one without; Ares prints whole
  millions with one decimal.
- **Power**: first lien is 99.3 pct of Apollo, 95 pct of HPS, 91 pct of BCRED, 87 pct of Blue Owl, 58 pct of Ares. A
  total says little about the small classes of a fund one class dominates.

**Printed subtotal rows in the schedule** (latest two filings; each such row carries tagged facts):

| Fund | Class totals | Affiliation totals | Grand totals | Industry totals | What the page can check |
|---|---|---|---|---|---|
| BCRED | about 21 per filing | 3 | 8 | 3 | class and lien |
| HPS | 12 | 3 | 5 | about 94 | class, lien and industry |
| Blue Owl | about 18, as class by affiliation | 3 | 1 | 1 | class within each affiliation group |
| Apollo | none | none | 2 | about 56 | industry only |
| Ares | none | none | 1 ("Total investments") | 0 | the grand total only |

For BCRED the printed class total row and the tagged class member are the same fact printed once. For the others the
printed row and the note-table member are two facts of the same filing.

## 5. How the idea changed during the discussion

1. First proposal (controller): a stored flag that splits `not_schedule` into kinds of total. The owner asked how the
   aggregate flag is populated today; the controller had mis-stated the roles and corrected it (section 3).
2. Owner: extend the row role itself and avoid more columns. Controller agreed, with one refinement: the role can say
   "aggregate" but cannot hold WHAT it totals; that detail belongs in a narrow side table with rows only for
   aggregates, not in the role value and not in new columns on the row table.
3. Owner: break aggregates into totals and subtotals so positions can be compared with each. Controller: the level
   follows mechanically from the number of dimensions (none = total, one = subtotal, two or more = cross subtotal). It
   is not a tree: class, industry and affiliation cut across each other.
4. Controller described "positions against a subtotal" as needing a second mapping, from our class values to each
   filer's buckets (bucket rules per fund, some keyed on a named issuer).
5. Owner: use the iXBRL and the page for that. This is the simpler and stronger route: the positions that belong to a
   printed subtotal are the rows printed between its heading and its total row. No bucket rules, no reading of member
   names. The controller should have led with it: C0 section 5 had already found the rows, and slice P had deferred
   exactly this check (plan item P4).

## 6. The proposal as it stood (controller's, not agreed)

| Part | Content | Per-fund rule data |
|---|---|---|
| A. Role and detail | A fair-value context at period end with no identifier, carrying only class, industry or affiliation members (or none), and a printed "Total" row, become `aggregate`. One narrow detail table for aggregates: level, dimensions, member or printed text, what it totals, duplicate-of, how recognised (label, sum, member, printed row). The rest of `not_schedule` stays as it is | almost none |
| B. Page reconciliation | For each printed total row: the positions printed between its heading and the row, summed, against the printed total. All levels (class, affiliation, industry, grand total). One check table: aggregate, filed value, our sum, difference, status, where the membership came from | none |
| C. Note-table totals | For the two funds that print no class subtotal in the schedule (Ares, Apollo): the tagged class members, with a small member reading and bucket rules. Weakest part (Apollo 99 pct first lien; Ares 2.6B unreadable). Could be left out | about 20 member rows, a few bucket rules |

What part B would test: a missing row, a duplicated row, a wrong amount, a row attached to the wrong heading. It would
localise known defects to a block (HPS holdings sum about 6 pct above its filed total; BCRED drops 11 real positions:
both recorded in `AGENTS.md`, not re-checked here). For the two funds whose class comes from the heading (BCRED, HPS)
a block that ties leaves only one inference: that the heading text means that class, and the total row's own label
says so in the filer's words.

What it would not test: the vocabulary of cell texts (Ares, Blue Owl, Apollo take class from the cell and no printed
total groups rows by cell text); offsetting errors inside a block; that a tie means the rows are right.

## 7. Open questions for the owner

1. **Role values.** Keep one role `aggregate` and hold total or subtotal in the detail table (controller's mild
   preference: the role is read by many tests and ceilings), or add role values `total` and `subtotal`? Either works.
2. **How far to go inside `not_schedule`.** Only fair-value totals on class, industry and affiliation axes (proposal),
   or more of the note tables?
3. **Printed total rows as part of the page model.** Today a row that carries tagged numbers is never a heading or a
   structural row. Two known consequences: one fund's "revolving debt commitments" heading is missed in one quarter
   (135 positions wrongly listed as "cell differs from heading" in slice C); and the heading model keeps an earlier
   section heading above the one that replaced it, because structure alone cannot tell a new section from a subsection
   (451 rows listed as `superseded_section_heading` in slice C; BCRED 272 positions, HPS 124). A total row is the signal
   that a section ended. Should the totals slice change the heading model, or only read beside it?
4. **Tolerance.** The printing unit times a small stated count, not a percentage. What count? Per filer?
5. **Nested and crossing totals.** A class total inside an affiliation total inside the grand total; each must sum its
   own level only. Blocks that continue across pages ("(continued)").
6. **Part C.** Build the note-table reading for Ares and Apollo, or accept that those two have only the grand total?
7. **Where it sits.** Before slice I (industry subtotals are the same check and Apollo and HPS print about 56 and 94
   per filing), or after I and F? How it relates to the fund-level reconciliation planned for slice 6 and to
   production's conservation gate.
8. **Discipline against fitting.** Readings of members and any bucket rule must be fixed as rule data BEFORE a
   comparison is run; a reading chosen from the sums must be marked as such. Agreed in principle; not written as a rule.
9. **Does a tie upgrade a grade?** In slice C a class is `checked` only where two page sources state the same value.
   Should a block that ties to its printed total grade its positions' class as checked for that fund and quarter?

## 8. What slice C looks like without it

Slice C's checks are: heading against cell (real force only for Blue Owl, and mostly at family level; BCRED and HPS on
a few hundred positions; none for Ares and Apollo, where the cell is the only page source); the label check; the
freshness list across quarters; the constraints between class and the numbers on the row; the owner's read of the
vocabulary sheet; the LLM reader if approved. For Ares and Apollo nothing independent tests the class. That is the
limit the totals slice is meant to lift.

## 9. Compatibility with what is built

Nothing in slice C has to be reworked for this. The page reconciliation does not read class. It needs: each position's
printed row (`int_page_position`, and `int_name_corrected_page_cell` for the 60 positions placed after corrections);
fair value after corrections; the heading path (`int_position_heading`); the filed document rows and fact placements
(`stg_filed_document_row`, `stg_filed_fact_placement`) for the total rows; and, to say what a heading means, the class
vocabulary (`int_class_text_rule`). If the heading model changes (question 3), the class read re-runs on it; published
class values should not move because the read already takes the nearest heading.

## 10. When picking this up, measure first

- How many tests, ceilings and unit expectations count rows per role (the blast radius of changing `not_schedule`).
- Whether any context would be an aggregate twice: once by label (rules 4 to 6) and once by member or printed row.
- For the latest two filings per fund: every printed "Total" row, its level, the rows between it and its heading, the
  sum of their fair values, the difference. A hand count on one filing per fund before any model.
- How many positions sit in a block that continues across a page.
- Whether the printed industry totals (Apollo, HPS) tie, as a first look for slice I.

## 11. Where to read more

- `warehouse/docs/baseline_text_class_2026-11-29.md`: section 4 (tagged subtotals, the member reading, the twins),
  section 5 (printed subtotal rows), section "C4" and its fix round (superseded section headings; the heading the page
  model misses).
- `warehouse/docs/2026-11-29-text-slice-c-plan.md`: the slice C plan and its change note of 2026-11-29.
- `warehouse/models/intermediate/int_source_row.sql`, `int_role_structure.sql`, `int_role_text.sql`,
  `int_role_subtotal.sql`: the roles.
- `warehouse/docs/2026-11-26-text-plan.md`: slice P item P4 (printed subtotals under a heading), deferred.
- `warehouse/docs/c4_class_superseded_sections.csv`: the superseded section headings, per fund.
