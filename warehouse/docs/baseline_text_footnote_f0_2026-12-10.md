# Text slice F task F0: marker locations and wording families (2026-12-10)

Read-only measurements on the warehouse database as it stood on 2026-12-10, five v0.5 funds, every filing with page cells
(Ares and BCRED 16 filings from 2022-09-30; Blue Owl, Apollo and HPS 14 from 2023-03-31; latest 2026-06-30). Nothing is built.
Queries: `scripts/text/q_f0_3_marker_locations.sql`, `q_f0_4_marker_vs_tag.sql`, `q_f0_5_wording_families.sql`; sheet
`docs/f0_wording_families.csv` (536 rows, one per fund and family).

## 1. Where markers are printed

A marker is a bracketed number, `(4)`. Counts are cells on position rows over all filings.

| Fund | Marker location on a position row | Cells | Other locations |
|---|---|---:|---|
| Ares | a column of its own, no header | 18,599 | end of the company cell: 5,582 (marks on the issuer) |
| BCRED | a column of its own, headed "Footnotes" | 22,238 | end of the investment cell: 2,418, in the 2 filings without the column |
| Blue Owl | end of the company cell: `Conair Holdings LLC(3)(8)` | 9,179 | heading rows: 32 |
| Apollo | a column of its own, no header | 7,214 | rows that are not positions: 293 |
| HPS | end of the company cell: `TruGreen Limited Partnership (9)` | 8,275 | inside the company cell, not at its end: 286, in 6 filings |

- Blue Owl and HPS are confirmed: the markers are in the name cell, where the name read strips them (pattern
  `footnote_digit_mark_trailing`). No marker column exists for either.
- Every fund prints markers on column headers (`Cost (3)`, `Amortized Cost(2)`, `Company (1)`): between a fifth and two thirds
  of header cells. These footnotes explain a column and apply to no position.
- No fund prints a marker in a schedule title as the page models read it.
- Ares prints markers in two places: its own column (the position) and the company cell (the issuer, so every position under
  it). A per-filer rule has to say both.
- So the first per-filer rule kind is as planned: marker location (column of its own, or end of a named cell), dated, with the
  header and heading locations as global defaults.

## 2. The printed number of a footnote is not stored (new finding)

The filed footnote text does not carry its number (`fn-23` is the tag's id, not the printed "(9)"), and the numbered footnote
list is printed as prose, not as a table, so it is in no page cell (checked on one recent filing of each fund: 0 of 310
footnote texts found in a document row, bar one Blue Owl table). Nothing in the warehouse says marker (9) is footnote fn-23.

Two ways to get it:

- A. Parser: capture the text printed just before each footnote element. A change to `filed_parser/inline.py` and a reload of
  the filed layer. Direct, and independent of the tags.
- B. Infer it: a footnote's number is the marker printed on exactly the rows its tags link to.

Measurement of B, latest filing, current-period positions (`q_f0_4`):

| Fund | Footnotes linked by tag to a position row | One marker on exactly those rows | Within 10 pct | Distinct markers on position rows |
|---|---:|---:|---:|---:|
| Ares | 9 | 6 | 8 | 13 |
| BCRED | 20 | 7 | 15 | 15 |
| Blue Owl | 26 | 18 | 23 | 22 |
| Apollo | 35 | 14 | 23 | 30 |
| HPS | 46 | 32 | 37 | 41 |

B recovers the number exactly for 77 of 136 footnotes, and roughly for 106. The rest are not yet explained: the measure is
crude (issuer-level marks, positions on several rows, tags attached more widely than the marker is printed). It does show the
two routes do not simply agree, which is what the route-agreement check in F1 is for.

Recommendation: do A. B makes the page route depend on the tag route, and then the two cannot check each other. Cost: a parser
change and a filed-layer reload; to be sized at F1.

## 3. Wording families

Family = the text in lower case with month names and digit runs replaced (draft function; to be frozen and tested in F2).
"Linked" = the tags link the family to at least one published position in some filing.

| Fund | Distinct texts | Families | Linked | In one filing only | In 4 or more filings | In the latest filing | of which linked |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ares | 122 | 34 | 23 | 4 | 22 | 13 | 11 |
| BCRED | 226 | 75 | 57 | 35 | 24 | 19 | 17 |
| Blue Owl | 340 | 138 | 65 | 38 | 63 | 56 | 25 |
| Apollo | 562 | 212 | 95 | 63 | 108 | 76 | 42 |
| HPS | 315 | 77 | 58 | 27 | 19 | 38 | 32 |
| All | 1,565 | 536 | 298 | 167 | 236 | 202 | 127 |

Families by keyword (a sampling device, not a label; linked in brackets):

| Fund | non-accrual | qualifying | restricted | PIK | unfunded | none of these |
|---|---:|---:|---:|---:|---:|---:|
| Ares | 1 (1) | 7 (7) | 0 | 0 | 1 (0) | 25 (15) |
| BCRED | 2 (2) | 5 (3) | 5 (5) | 0 | 4 (4) | 59 (43) |
| Blue Owl | 2 (1) | 3 (2) | 3 (1) | 8 (0) | 7 (7) | 115 (54) |
| Apollo | 3 (3) | 15 (4) | 4 (2) | 0 | 19 (9) | 171 (77) |
| HPS | 1 (1) | 3 (2) | 3 (3) | 5 (3) | 1 (1) | 64 (48) |

How fast new families arrive (what a rule keyed on the family does not yet cover):

| Fund | New families after the first filing | of which linked | Linked, per later filing | New and linked in the latest filing |
|---|---:|---:|---:|---:|
| Ares | 22 | 12 | 0.8 | 0 |
| BCRED | 57 | 43 | 2.9 | 1 |
| Blue Owl | 96 | 39 | 3.0 | 3 |
| Apollo | 149 | 69 | 5.3 | 5 |
| HPS | 66 | 49 | 3.8 | 4 |

What this says:

- The work is small. 298 linked families cover every footnote the tags attach to a position in 74 filings; 127 are live in the
  latest filing. A status rule per family is a few hundred rows, written once.
- It carries forward. A new quarter brings zero to five new linked families per fund. Those are the "unclassified family"
  findings of the plan, and that is the per-quarter review load.
- One family serves several funds where the wording is shared (`Loan was on non-accrual status as of <date>`: Ares, BCRED,
  Apollo, HPS). Rules stay per fund; the shared family is a draft source, not a global rule.
- Ares, BCRED and Apollo have no PIK family at all, and Blue Owl's eight PIK families link to no position. PIK from footnotes
  will be thin for these funds; it mostly comes from the rate column. Not a defect of the link.
- The family function splits on things that are not wording: a printed number left at the start of the text
  (`(32)Investment was on non-accrual status ...` is its own family; 11 footnotes across the funds start this way) or an asterisk. It
  errs toward splitting, which is the safe side; F2 should strip a leading marker before freezing.
- Limit: "linked" uses the tag route only. A footnote reached only by its printed marker is counted as not linked here.

## Not done

No accuracy figure for the link exists yet: that is F1 with its Sonnet reference set. Nothing here was checked against a
filing by eye beyond the sampled rows quoted above.
