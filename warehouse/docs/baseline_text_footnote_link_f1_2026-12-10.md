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

## Open

1. The roughly 2,100 unexplained pairs where one route has a link and the other does not.
2. Ares issuer-level markers and untagged footnotes: no second route. A hand-read of one Ares schedule page by the owner
   would settle whether an issuer-cell marker covers every position under the issuer.
3. Where a footnote's number is printed other than on rows (column header, title) is not yet a model; F2 needs it for scope
   (BCRED (19), the schedule-wide restricted note).
4. Positions with no single printed row have no marker route (counted in `int_page_position`).
5. Five funds only. A sixth filer may print numbers another way; the two ceilings and the unresolved-marker test are what
   would show it.

All clear is not all correct: a filer who marks the wrong row is read faithfully, and the same mistake in both routes does
not show.
