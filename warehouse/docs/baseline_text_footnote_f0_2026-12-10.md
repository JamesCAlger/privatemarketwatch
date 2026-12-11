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

## 4. Task F0b: printed page capture (parser version 4), built 2026-12-10

Owner decision 2026-12-10: printed page capture is required. Built on `warehouse-slice-f`.

What the parser now stores (spec: `filed_layer.md`, table `text_block` and decision 14):

- `text_block`: the prose outside tables, one row per paragraph, in document order, with the table it follows. The printed
  footnote lists are in it, tagged or not. 151,447 rows over 86 filings.
- On `footnote`: the text printed just before it in its block (`prefix_text`, usually the number), its order in the document,
  the table it follows.
- No interpretation in the parser. Which block is a footnote and what its number is are read in dbt (F1).

Checks: the nine earlier tables have the same content hash on all 86 filings (only the version stamp differs); 704 pytests pass
(6 new); the CI fixture build passes; the dbt staging views and their 16 tests pass on the version 4 files.

Where it is: the shared filed layer (`warehouse/data/filed`, used by every checkout) was re-parsed to version 4 on the
owner's go, 2026-12-10 (86 filings, 311 s, no failure; every table's content hash equals the copy the measurements below
were made on; the 58 filed staging tests pass, one standing baseline warning). Log: `scratch/2026-12-10_f0b/`. Other
branches read the nine earlier tables by name; that they still build was reasoned from the code, not run.

### Does every tagged footnote get its printed number? (`q_f0b_1_printed_label.sql`, all filings)

| Fund | Tagged footnotes | Number just before it | Number in the block before | No number found |
|---|---:|---:|---:|---:|
| Ares | 392 | 387 | 0 | 5 |
| BCRED | 582 | 582 | 0 | 0 |
| Blue Owl | 1,175 | 1,169 | 0 | 6 |
| Apollo | 1,690 | 302 | 1,375 | 13 |
| HPS | 640 | 639 | 0 | 1 |
| All | 4,479 | 3,079 | 1,375 | 25 |

Of the 25: 12 have the number inside the tagged text itself (`(32)Investment was on non-accrual ...`), 9 are Apollo notes
under distribution tables (not the schedule), 4 sit mid-paragraph. So the location of the number is a per-filer rule with two
values so far (same block; block before), as the marker location is.

Printed footnotes with no tag (a paragraph starting with a number, next to tagged ones): Ares 216, Blue Owl 107, BCRED 39,
HPS 35, Apollo 5. Version 3 did not store these at all. Example: Ares footnote (1) on control and affiliate status.

### Do the two routes agree, now that the number is known? (`q_f0b_2_marker_label_vs_tag.sql`, latest filing, current period)

Unit: one (position row, footnote) pair.

| Fund | Both routes | Marker only | Tag only | of which footnotes never marked on a row | of which marked footnotes tagged more widely |
|---|---:|---:|---:|---:|---:|
| Ares | 2,579 | 1 | 1,042 | 1,040 (1 footnote) | 2 |
| BCRED | 3,235 | 20 | 5,998 | 5,989 (5) | 9 |
| Blue Owl | 1,722 | 2 | 1,350 | 1,347 (4) | 3 |
| Apollo | 2,702 | 21 | 4,528 | 3,922 (5) | 606 |
| HPS | 2,356 | 2 | 1,629 | 1,489 (5) | 140 |

- Where a marker is printed on a row, the tags say the same in all but 46 of 12,640 pairs. The earlier 77-of-136 figure was
  the crude measure, not a real disagreement.
- Almost all "tag only" pairs are footnotes marked on a column header or not on rows at all, which the filer tags to every
  position (cost basis, valuation level, "unless otherwise indicated"). That is the scope-from-placement rule working: a header
  footnote is not a position status. One of them matters: BCRED (19) "All securities are exempt from registration ...", a
  schedule-wide restricted status with named exceptions.
- To explain in F1: Apollo (3) currency note (554 rows tagged, 111 marked); HPS (4), (5), (7) tagged 25 to 46 rows more than
  marked (HPS prints some markers inside the name, not at its end); HPS (22) restricted, tagged to 41 rows, marker not found on
  any row.
- Ares: 452 markers on position rows (5 numbers) resolve to no tagged footnote. They are the untagged printed footnotes; the
  page route is the only route for them.
- Draft measure: issuer-row marks are not carried down, and for a number printed in both schedules the footnote is picked with
  help from the tags. F1 replaces both.

## 5. Totals the funds state (latest filing, period 2026-06-30)

Searched: prose outside tables and rows of tables that hold tagged values. Not searched: tables with no tagged value.

| Fund | Non-accrual | Non-qualifying | Unfunded commitments |
|---|---|---|---|
| Ares | 2.4 pct of total investments at cost, 1.4 pct at fair value | 24 pct of total assets | commitments table with totals; no single sentence |
| BCRED | not found | 25.8 pct of total assets | 9.6 bn USD, and a table total |
| Blue Owl | not found | 14.3 pct of total assets | table total (4.74 bn USD) |
| Apollo | 0.8 pct at cost, 0.4 pct at fair value | not stated (only the 70 pct rule) | 4.9 bn USD, and a table |
| HPS | 0.70 pct at fair value, 1.27 pct at cost, of debt and income-producing investments excluding joint ventures | 22.1 pct of total assets | 2,823.4 m USD |

- F4 (non-accrual against the fund's own total) is possible for Ares, Apollo and HPS. BCRED and Blue Owl rest on the route
  agreement and the reference set. HPS uses its own denominator.
- F6 (non-qualifying) has a stated figure for four funds, to one decimal or less, on total assets "as calculated in accordance
  with regulatory requirements": the tie will be approximate.
- One filing per fund was read. Whether the sentence is there every quarter is not checked.
