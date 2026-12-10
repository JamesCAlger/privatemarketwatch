# Text slice F task F1: the position-to-footnote link (2026-12-10)

Built on `warehouse-slice-f`, on the owner's go. Five v0.5 funds, every filing in the filed layer (77 with positions,
2022-09-30 to 2026-09-30). The link holds no status: what a footnote says is F2.

## What was built

| Model | One row per | What it decides |
|---|---|---|
| `int_footnote_printed` | printed footnote, tagged or not | its printed number, and which footnote list of the filing it belongs to |
| `int_footnote_mark` | marker on a published position's row | the number, where it is printed, and the footnote(s) of that number in the list after the table |
| `int_position_footnote` | (position, footnote) | found by marker, found by tag; grade `checked` where both, `untested` where one |

Rules, all global (no per-filer rule was needed for these five funds):

- Number of a footnote: the text just before it in its block; else the block before; else the start of its own text. A bare
  number without brackets is a page number, not a footnote number.
- Footnote list: footnotes in document order form one list until the numbering goes down. A table inside a list does not end it
  (Blue Owl prints a table of positions inside its schedule's notes).
- A marker resolves in the first list that ends after the position's table.
- Marker places: a cell of its own; the end of a text cell; inside a text cell (HPS: `Name (4)(22) - Preferred Stock`); the
  issuer's row above, where the position's issuer is carried from it (Ares).

Tests: three key tests, accepted values, and two per-fund ceilings set to the measured counts (`dbt_project.yml`). Full build:
PASS 2,131, WARN 147, ERROR 0 (before F1: 2,104 / 147 / 0). 704 pytests pass. CI fixture build passes.

## Results

Markers on published position rows: 161,503. Resolved to exactly one printed footnote: 161,497. The six others are one HPS
filing (2023-09-30) that prints two footnotes numbered (18) and none numbered (17).

Tagged footnotes with a printed number: 4,070 of 4,479. The other 409 are lettered or starred notes of other tables
(derivatives, distributions) and a few footnotes printed mid-paragraph; under a ceiling.

(position, footnote) pairs, all filings (`scripts/text/q_f1_1_link_counts.sql`):

| Fund | Both routes (`checked`) | Marker only, tagged footnote | Marker only, untagged footnote | Tag only |
|---|---:|---:|---:|---:|
| Ares | 37,469 | 1,789 | 15,592 | 15,401 |
| BCRED | 38,663 | 282 | 4 | 68,962 |
| Blue Owl | 19,679 | 48 | 0 | 18,118 |
| Apollo | 26,161 | 331 | 0 | 41,744 |
| HPS | 21,383 | 92 | 6 | 14,439 |

Reading the table:

- Where a marker points at a tagged footnote, the tags agree in 143,355 of 145,897 pairs (98.3 pct). Of the 2,542 that do not,
  1,517 are one Ares commitments footnote in two filings whose tag is not linked to positions. Without it: 99.3 pct.
- Tag only is almost entirely footnotes the filer marks on a column header and tags to every position. Among footnotes that
  are marked on at least one row, tag-only pairs are 7,032, of which 5,899 are Apollo's currency note ("Par amount is
  denominated in USD unless otherwise noted", tagged to every position, marked only on the foreign ones).
- The rest (about 1,000 marker-only and 1,100 tag-only pairs over 77 filings) is the same few wordings on both sides (rate
  floors, unfunded commitment, pledged collateral, Level 3). Cause not established: `not_yet_explained`.
- Ares: 15,592 links go to footnotes the filer did not tag (85 footnotes over 17 filings). For these the marker is the only
  route and nothing checks it. Ares also prints issuer-level markers in the company cell; the tags never confirm or contradict
  those (the footnotes they point at are untagged or tagged elsewhere), so whether they apply to every position under the
  issuer is NOT tested.

## The reference set (marker read)

200 published position rows, 40 per fund, chosen by hash (`q_f1_2_reference_rows.sql`); each given to two Sonnet subagents as
the raw printed cells and the table's header row, nothing else (`docs/f1_reference_rows.csv`; key apart in
`f1_reference_key.csv`; answers `f1_reference_reader_a.csv`, `_b.csv`; scorer `scripts/text/f1_score_reference.py`).

| | Rows | Rows with no marker | (row, marker) pairs: both / model only / reader only | Precision | Recall |
|---|---:|---:|---|---:|---:|
| Each fund | 40 | 0 to 6 | no difference | 1.000 | 1.000 |
| All | 200 | 8 | 517 / 0 / 0 | 1.000 | 1.000 |

The two readers gave the same answer on all 200 rows.

What this does and does not show:

- It tests one thing: reading the markers off a given row. No error in 517 pairs means an error rate probably under 1 pct, not
  zero. Only 8 rows have no marker, so a marker invented on a clean row is weakly tested. Markers inside a cell (834 of
  161,503) fell into the sample rarely.
- It does not test that the row is the position's row, that the number resolves to the right footnote, or the issuer-row
  markers. The first two rest on the agreement with the tags above.
- The readers are Sonnet models, not people. Each finished in under a minute.

## Closing work (2026-12-10, later): the three open items

Owner: finish these inside F1. Selective build of the footnote models and their 32 tests passes; 704 pytests and the CI
fixture build pass; the reference score is unchanged. A full build was run before this closing work, not after it.

### 1. Every one-route link has a cause (`int_position_footnote.difference_cause`, `q_f1_3_difference_causes.sql`)

| Route | Cause | Ares | BCRED | Blue Owl | Apollo | HPS |
|---|---|---:|---:|---:|---:|---:|
| tag only | footnote_not_marked_on_rows | 15,236 | 68,614 | 18,083 | 35,326 | 14,373 |
| tag only | tagged_to_whole_schedule | 28 | 0 | 0 | 1,515 | 0 |
| tag only | tag_without_marker | 127 | 319 | 35 | 4,883 | 61 |
| tag only | neighbour_row | 10 | 29 | 0 | 20 | 5 |
| marker only | untagged_footnote | 15,592 | 4 | 0 | 0 | 6 |
| marker only | issuer_row_marker | 970 | 0 | 0 | 0 | 0 |
| marker only | footnote_tags_reach_no_position | 547 | 0 | 0 | 0 | 0 |
| marker only | marker_without_tag | 261 | 254 | 48 | 308 | 87 |
| marker only | neighbour_row | 11 | 28 | 0 | 23 | 5 |

- The earlier "about 2,100 unexplained" pairs are `marker_without_tag` (958), `tag_without_marker` outside Apollo's currency
  note (about 1,040: 542 in the other four funds, about 500 in Apollo) and `neighbour_row` (131). What was checked: for every `tag_without_marker` pair the number is printed in no
  cell of the position's row (5 exceptions, Apollo); for every `marker_without_tag` pair no tagged value on the position's row
  is linked to the footnote; the footnote is never one of another list; the position always has a single printed row. So both
  reads are faithful and the difference is in the filing: the filer printed a marker it did not tag, or tagged without
  printing. Which one the filer meant is NOT known, and about 1.3 pct of marker links stay `untested`.
- Apollo 4,883 `tag_without_marker`: about 4,400 are its currency note, tagged to most positions and marked on the foreign
  ones (the split inside Apollo is from the earlier count by wording, not a column of the model).
- These causes are under a per-fund ceiling (`footnote_route_difference_max`), so a filing with more of them fails the build.

### 2. Where each footnote's number is printed (`int_footnote_placement`)

Footnotes that reach a position by either route or are marked in a schedule table, all filings:

| Fund | Position rows | Column headers | Headings | Total rows | Nowhere in the schedule |
|---|---:|---:|---:|---:|---:|
| Ares | 242 | 53 | 0 | 0 | 1 |
| BCRED | 216 | 211 | 0 | 0 | 8 |
| Blue Owl | 351 | 117 | 18 | 7 | 4 |
| Apollo | 378 | 65 | 0 | 0 | 27 |
| HPS | 303 | 75 | 0 | 0 | 13 |

- The model also holds which column header carries the number (`amortizedcost`, `interestrate`, or the name column) and how
  far the tags reach. Examples at 2026-06-30: BCRED (19) "All securities are exempt from registration ..." sits on the header
  of the name column and is tagged to 1,234 of 1,234 positions: a schedule-wide note. BCRED (3) cost basis sits on the cost
  column: an explanation. Blue Owl (24) affiliate and control definitions sits on two section headings: it applies to the
  positions under those headings.
- It decides no scope. F2 reads it: position rows = those positions; heading = the section; name-column header = the whole
  schedule; other column header = an explanation.
- 53 footnotes are tagged to a published position and printed nowhere in the schedule tables. To look at in F2.

### 3. Ares: markers beside the company name (`q_f1_4_issuer_cell_families.sql`)

By wording family, over 17 filings: the families printed beside the company name and the families printed in the marker column
do not overlap (one stray marker in 17 filings). Beside the name: the commitments note (a table by company), equity
commitments, the affiliated-person note, the control note, the SDLP commitments note. In the marker column: pledged collateral,
rate floor, non-qualifying, non-accrual, Level 3, participating interest. So the filer keeps notes about the company apart
from notes about one position, and carrying a company-cell marker to every position under the company matches how the page
is built. Still no second route: these footnotes are untagged. The ruling per family ("about the issuer" or "about the
position") is an F2 task, on the owner's sheet.

## Open after the closing work

1. About 2,100 links (1.3 pct of marker links) where the filing's markers and tags differ: `untested`, cause named, under a
   ceiling. Not resolvable from the filing alone.
2. Positions with no single printed row have no marker route (counted in `int_page_position`).
3. Five funds only. A sixth filer may print numbers another way; the ceilings and the unresolved-marker test would show it.

All clear is not all correct: a filer who marks the wrong row is read faithfully, and the same mistake in both routes does
not show.
