# Footnote statuses slice: spec

APPROVED by the owner 2026-12-17, the three points of section 9 included. Place in the order: `2026-12-11-slices-6-7-spec.md` section 1.1, item 3 (before
slice 7). Branch `warehouse-footnote-statuses`. Every count is from the full build of 2026-12-16 or the cached filings,
five v0.5 funds, 77 filings. No page was read by a person.

## 1. Goal

Finish what slice F left: each status it reads but does not check is either checked and published, or dropped.

| Status | Decision | Set by |
|---|---|---|
| Unfunded | One published field with three values, checked against the fund's commitments table | OWNER 2026-12-17 |
| PIK | Nothing for the five funds; kept in `before_widening.md` | OWNER 2026-12-17 |
| Restricted | Skipped entirely. Not published, no check, BCRED's schedule-wide note not applied | OWNER 2026-12-17 |
| Issuer commitment (Ares) | Used in checks only, never published on a position | OWNER 2026-12-17 |

The rules already read for restricted stay where they are, unpublished. Deleting them gains nothing.

## 2. The field: `commitment_status`

One value per published position. It is a category of the row, not a measure of how much of the loan is drawn.

| Value | Meaning |
|---|---|
| `undrawn` | Nothing is drawn on this row |
| `partly_drawn` | The filing marks the row as partly unfunded and the row shows a drawn amount; the undrawn amount may be outside the row: in the fund's commitments table, or on a separate undrawn row of the same facility. A marker left on a loan that is now fully drawn also reads as partly_drawn |
| `unclear` | The filing marks the row as unfunded, or partly, and does not show how much |
| blank | No marker. This does NOT mean fully drawn |

Why not one flag: for Ares the note says nothing was drawn. BCRED, Blue Owl and HPS write "position or portion thereof". The
358 marked BCRED rows at 2026-06-30 carry 29.2bn of principal; the fund states 9.6bn unfunded.

How the value is given, first match wins:

1. `undrawn`: the footnote's rule says nothing was drawn (a new attribute on the wording rule; today one Ares wording), and
   fair value is not above zero.
2. `undrawn`: the row is printed under a commitments heading (`int_commitment_line`), and fair value is not above zero.
3. `partly_drawn`: the row prints an unfunded marker whose note does not say that nothing was drawn, and cost and fair value
   are both above zero.
4. `unclear`: any other row that prints an unfunded marker.

Rule 3 is an inference: an undrawn line has no positive cost, because only fees are booked on it. It is labelled as such.
A negative value is not read as undrawn: fees explain it, and a lightly drawn loan can show it too.

Correction note. Wording corrected 2026-12-17 after the final review. The first wording ("some is drawn, and some is not"; "describes the row") claimed
more than the filings show. For BCRED, Blue Owl and Apollo the marked row prints only the drawn part, and the undrawn part is in the
fund's commitments table (for Blue Owl often on a separate undrawn row of the same facility); only HPS prints the whole commitment as par.
Measured: cost at least 95 percent of principal on 3,326 of BCRED's 3,801 partly_drawn rows, 1,120 of Blue Owl's 1,421, 819 of Apollo's
1,312 and 12 of HPS's 857. A marker left on a loan that is now fully drawn reads as partly_drawn. No value changed, only its meaning.

Expected from today's build:

| Fund | Marked rows | undrawn | partly_drawn | unclear |
|---|---:|---:|---:|---:|
| Ares | 438 | 436 | 0 | 2 |
| BCRED | 3,801 | 0 | 3,801 | 0 |
| Blue Owl | 2,215 | 0 | 1,421 | 794 |
| Apollo | 2,694 | 0 | 1,312 | 1,382 |
| HPS | 2,338 | 0 | 857 | 1,481 |
| Total | 11,486 | 436 | 7,391 | 3,659 |

Blue Owl also has 2,271 rows under a commitments heading, none with a marker. Rule 2 gives `undrawn` to those with a fair
value not above zero. The two unclear Ares rows have a positive fair value under a note that says nothing was drawn; they
are raised as a finding.

## 3. The check: the fund's own commitments table

Every one of the 77 filings prints one, with the company in the first column. A new model reads the COMPANY NAMES only.

- Marked, not in the table: a position with a status whose company the table does not list.
- In the table, not marked: a listed company with published positions, none of them marked. For Ares this side uses issuer
  commitment, because its unfunded note covers only revolvers with letters of credit.

A trial of the reader on 2026-12-17, over all 77 filings and three header layouts:

| Fund | Marked rows | Company found | Listed companies (per filing) with a published position | None of them marked |
|---|---:|---:|---:|---:|
| Ares | 438 | 435 | 5,685 | 80 |
| BCRED | 3,801 | 3,773 | 3,415 | 24 |
| Blue Owl | 2,215 | 2,192 | 2,581 | 5 |
| Apollo | 2,694 | 2,642 | 2,030 | 168 |
| HPS | 2,338 | 2,331 | 1,683 | 3 |

Blue Owl's 2,271 heading rows were not in the trial. Many of the misses looked at were one name spelled two ways.

Each side is measured on the built model before it becomes a ledger finding, one finding per fund, date and side, with a size.
If a side turns out to be mostly noise, it stays a listing and comes back to the owner.

## 4. The Ares check repair

434 undrawn Ares revolvers fail K1 ("debt carries debt terms"); the same cause fails N6. Owner ruling 2026-12-17: read the
marker from the printed page.

- A new page-layer model finds rows whose own printed marker leads to a footnote that says nothing was drawn. It reads
  positions as read (`int_page_position`), never corrected ones, so `test_text_models_no_production.py` stays unchanged.
- `int_commitment_line` takes these rows as a second kind of evidence. The pass condition does not change: the row fails on
  its own rule, its fair value is not above zero, and the filing marks it.
- All 434 have a fair value of zero. A row with the marker and a positive fair value must still fail.

## 5. Where it shows

`int_observation_field`, `int_observation` and `wh_fact_observation` gain `commitment_status`, with the rule id and whether the
value is stated or inferred. The production-sourced marts and the public site do not change.

## 6. Tests

- One case per rule of section 2, plus: positive fair value under "nothing was drawn" gives `unclear`; a negative value with no
  marker gives blank; a tag with no printed marker gives blank (owner ruling 2026-12-11).
- K1 and N6: an Ares row with the marker passes; the same row with a positive fair value, or with no marker, still fails.
- The name reader: one case per table layout, including Blue Owl's older one, and a total row that is not a company.
- Accepted values; one row per position; the CI fixture covers each new finding source.
- Before and after: list every finding cleared and added. Only K1 and N6 findings may clear.

## 7. Not in this slice

- The unfunded dollar amount per loan, and ties to the stated totals. This needs the amount columns, and a match when one
  company has several loans. It is the likely way to settle many `unclear` rows.
- Letters of credit, commitments at the fund's discretion, amounts the borrower cannot draw.
- H5 and H6 of `slice_f_owner_review.md` (small gaps in the non-accrual and non-qualifying ties). The slice 6 account sent
  them here; the owner leaves them open for slice 7 (2026-12-17), because neither changes a status.
- Any paid model call or SEC download. None is needed.

## 8. Limits

- A company in the commitments table shows that the company has a commitment, not that this row is the one.
- `partly_drawn` rests on cost and fair value, not on a statement by the filer.
- A row the filer forgot to mark stays blank; only the second side of the check can show it.

## 9. Confirmed by the owner, 2026-12-17

1. Issuer commitment in checks only (section 1).
2. Blue Owl's separate commitment lines count as `undrawn` (section 2, rule 2).
3. H5 and H6 stay open (section 7).
