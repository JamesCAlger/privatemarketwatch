# Text slice L (the label: issuer and instrument): plan, for owner review

Date 2026-11-26. Branch `warehouse-text-spec`. Nothing here is built. Build starts on the owner's go.
Measurements: `baseline_text_label_inputs_2026-11-26.md` (queries `scripts/text/q_l0_*.sql`). Governing spec:
`text_fields_spec_2026-11-19.md` (19-T1 to 19-T13). Replaces the slice L paragraph of `2026-11-26-text-plan.md` and
the tasks of `2026-11-25-text-t1-labels-plan.md`.

Agreement with the page, with production or with a correction is consistency, not correctness. Label and page are
typed by the same filer. No page was read by a person.

## What the measurements change against the 2026-11-25 plan

| # | 2026-11-25 plan | Measured | Now |
|---|---|---|---|
| 1 | The label is the source; split it by a pattern per fund | The page prints the issuer in its own cell for all five funds and the instrument in its own column for three. Where label and page differ (646 issuers), production's corrections side with the page on 494 of 513, and the 202 relabels match the page on 199 | **Two sources, read apart, each checks the other.** The page is the first source for issuer and instrument; the label split is the second source and the check. Same order as slice A for rates: printed cell first, label grammar as check |
| 2 | Task 5: Apollo's "Industry Brand Issuer" is the hard part; maybe a list of industry labels and 733 brand pairs | Industry is a level-1 heading, brand a level-0 heading, company its own cell, instrument its own column. Label head = heading 1 + heading 0 on 7,418 of 8,034 | Cut Apollo's label at the printed heading texts. No industry list or brand list needed. What a heading means (industry or brand) stays with slice I |
| 3 | Relabels applied before the split, so the split is right | The page already prints the right name on 199 of 202 relabelled contexts | Relabels are still applied to the label (task L1), but they matter only for the label check. They become a test set: reproduced by the page reading on 199 |
| 4 | Agents propose patterns per fund (task 4) and stored splits (task 6) | Existing patterns plus the page leave little: patterns agree with the page on 93.6% to 99.7% | Agents only for what neither the existing patterns nor the page rules cover (section "Agent run"). Expected: a few dozen units, not five funds of patterns |
| 5 | BCRED and HPS: no instrument | Confirmed. The instrument's kind is a section heading. 1,823 BCRED and 307 HPS cells print "Issuer - Instrument" in one cell | L cuts that cell (by the label's own cut, checked by rebuild). The heading's meaning is slice C |
| 6 | Parse share against production as the bar | Production agrees with the page on 97.7% to 99.8% of its rows | The bar is on agreement between the two sources per fund and quarter, reported, with every disagreement a finding. Production is a comparison |
| 7 | Name corrections applied on top (task 7) | Context-keyed issuer corrections equal the printed cell on 212 of 244; instrument 132 of 134 where a cell exists | Test set first (19-T11): a correction the page reading reproduces is retired and listed; the rest are applied |
| 8 | Tagged values as the check for a split | No tagged field names an issuer or an instrument; no type, lien or industry axis on any position | Checks are the page and the kind of facts on the row (principal, spread, shares). Apollo's maturity tag checks its label's maturity text |

## Scope

Slice L cuts text into parts and says where each part was read. Parts:

| Part | Funds | First source | Second source (check) |
|---|---|---|---|
| `issuer` | all | issuer cell on the row, or carried from the row above in the same schedule | label, issuer part |
| `instrument_text` | Ares, Blue Owl, Apollo | instrument cell on the row | label, instrument part |
| `instrument_text` | BCRED, HPS | the text after " - " inside the issuer cell, where printed | label, text after " - " |
| `heading_text` (level 1, level 0) | Apollo | heading rows above (`int_position_heading`) | label head |
| `rate_text`, `maturity_text` | Apollo | label only (the page prints them in their own columns, read by slice R and the tags) | not used as a source; kept as a part so the label rebuilds |
| `affiliation_marker` | all, from 2025-12-31 or 2026 | label | heading ("non-controlled/non-affiliated"): listed, not decided |
| `row_number` | all | label | none (not printed) |
| `marker` (Apollo "Investment Type") | Apollo | label | none |

L decides nothing about what an instrument is (class, lien, type: slice C), what a heading means (industry, section,
brand: slices C and I), or the rate fields (slice R). L does not normalise names.

## Method (as slice R)

- Existing rules first (19-T7): the wrappers' split patterns are loaded into `reading_rules` and measured before any
  agent runs. Measured already: section 3 of the baseline.
- Rules as data in the wrapper copy's `reading_rules`, dated per fund and format (valid_from, valid_to; a label
  format change or a table signature change ends a rule). Two kinds:
  - `label_split`: a pattern with named parts, examples that must match and must not match (the existing
    `label_examples_match` / `label_examples_no_match` form);
  - `label_source`: which printed column holds the issuer and which the instrument, keyed on the table signature
    (as slice R's `rate_column`), with the carry rule.
- An agent proposes rules only for what the patterns and page rules leave unparsed. Sonnet, one API request per
  bundle, run twice with the options reversed, run by the controller. No production values in the bundle.
- A check accepts; never the agent. The owner accepts name patterns once per fund and format (no arithmetic check
  exists for names; spec section 11).
- Grades on every value: `checked` (page and label agree, or a check accepted the rule), `matches_few_rows`
  (accepted on under 5 rows), `untested` (one source only, kept rather than left empty), `owner`.
- A reading blocked by a hard constraint is held beside the field (`int_text_name_held`), one finding per fund,
  constraint and rule (`int_text_name_finding`, stable id as K4).

## Which source leads, per fund

| Fund | Issuer | Instrument | Why |
|---|---|---|---|
| Ares | page (own or carried cell), label checks | page cell, label checks | Separate columns; label = cells on 97.4% |
| BCRED | page cell, label checks | cut inside the cell at " - ", same cut as the label; empty otherwise | One cell; the label equals the cell on 99.4% |
| Blue Owl | page cell, label checks | page cell, label checks | Separate columns; relabels show the label can name the wrong position |
| Apollo | page (own or carried cell), label checks | page cell, label checks | Four printed places; label = parts on 93.0% |
| HPS | page cell, label checks | as BCRED | One cell; label equals the cell on 99.7% |

Where the page has no reading (no printed row, a table without a header: 1 Ares position today), the label split is
the value, grade `untested`.

## Tasks, in order

Each task: implementer, then an independent reviewer, as in slices R and P. Each ends with a build
(`--threads 2`) and a baseline entry.

| # | Task | Output | Check that accepts it | What it cannot show |
|---|---|---|---|---|
| L1 | The label row: filed label; relabels applied (202, Blue Owl, from `stg_correction` kind `relabel`) with the filed label kept beside; affiliation segment, row number and Apollo marker located (start, end), not removed | `int_label` (accession, context_id): `label_filed`, `label`, `relabel_correction_id`, `affiliation_text`, `row_number` | 202 relabels applied and listed; no other label changed (test: `label = label_filed` except on relabel rows, ceiling 0) | Whether a relabel is right (task L6 compares with the page) |
| L2 | Load the existing split patterns into `reading_rules` (`label_split`), one per fund and format, dated: Ares comma (to 2026-03-31) and pipe (from 2026-06-30); Blue Owl comma and pipe (2025-12-31); BCRED, HPS: whole name or " - " cut; Apollo: marker or lien phrase. Lookaround rewritten for DuckDB, each rewrite with a unit test that the old and new forms agree on the examples. Global default rule: whole label is the issuer. Loader version 9 | five wrapper copies; `stg_reading_rule` rows | Loader tests; every published label matches exactly one pattern by date (test, ceiling 0) | Whether a pattern's cut is right |
| L3 | The label split | `int_label_part` (accession, context_id, part, text, start, end, rule_id); `int_label_outcome` (`split`, `issuer_only`, `unparsed`) | **Rebuild test: the parts in order, with the separators between them, equal the label on every row (ceiling 0).** `unparsed` under a ceiling per fund | That the cut is in the right place: two cuts can both rebuild |
| L4 | Page reading: `label_source` rules per fund and table signature (issuer column, instrument column, carry rule). Apollo heading texts used only as cut points | `int_page_name_cell` (accession, context_id): issuer text, its row, `own` or `carried`, instrument text, heading texts, rule_id | Every published position gets an issuer or is listed (ceiling: the 1 Ares table without a header); carried issuer from a row with facts in the same schedule (test) | Whether the printed name is the legal name |
| L5 | Reconcile the two sources: one value per part, its source, grade and rule | `int_text_name_read` (accession, context_id, part, value, source `page` or `label`, grade, rule_id) | Agreement share per fund and quarter (reported, not gated); every disagreement listed in `int_text_name_finding` with the label value held | Both sources wrong the same way |
| L6 | Agent run on the residue only (section below), then acceptance | proposals as seeds (`text_proposed_label_split`, `text_proposed_label_source`); accepted rules into the wrapper copies by `accepted_rules_to_wrappers.py` | The check per proposal: rebuild (label) or agreement with the page on all rows of the unit, every quarter apart; owner accepts name patterns once per fund and format | A rule that fits the rows seen and breaks on the next format: caught by the dated rule and the "changed" trigger |
| L7 | Constraints and findings (section "Constraints") | `int_text_name_constraint`, `int_text_name_held`, `int_text_name_finding` | Each constraint first runs as a count (baseline section 7); only hard ones block, after the owner sees the counts | Meaning: a consistent wrong name passes |
| L8 | Corrections as a test set (19-T11): 409 issuer, 220 instrument, 202 relabels. Reproduced by the read value: retired, listed. Not reproduced: applied in `int_field_corrected` with the reason | outcomes in `int_correction_application` for these fields; list of retired corrections | Outcomes under ceilings; none of these fields left `deferred`. The 213 corrections keyed by label text (165 issuer, 48 instrument) need key resolution first | Whether a correction typed by an agent was right; the page decides where they differ |
| L9 | Compare with production | `cmp_name` (issuer, instrument): a cause for every class of difference | `not_yet_explained` 0, or under a ceiling with rows named | Correctness: agreement is not |
| L10 | Tests and records | dbt tests, unit tests, CI fixture labels and a fixture schedule with a carried issuer; README section, HANDOFF, changelog, baseline | CI green | |

Expected causes in L9 (from the measurements; each counted, none assumed): `convention` (case, punctuation, "&" and
"and"); `production_keeps_label` (production publishes the label where the page prints another name: stale or reused
member); `production_corrected` (production's correction equals the page reading); `production_instrument_keeps_rate_text`
(Apollo: production's instrument holds rate and maturity text; L's holds the printed instrument); `old_wrong`
(production's cut is wrong, e.g. "Cadence - Southwick, Inc.", Blue Owl "Non-Affiliated Issuer First lien ...");
`malformed_label`; `not_yet_explained`.

Tests to add (with L3 to L7):

- Rebuild (ceiling 0); one pattern per label by date (ceiling 0); issuer present on every published position (ceiling
  0 after listing the exceptions).
- **False-positive tests**: an issuer name containing an instrument word ("Common Spirit Health", "Loan Depot Inc",
  "Preferred Apartment Communities") is not cut; a count with commas ("Warrant to purchase up to 1,088,780 units") is
  not cut at its comma; "Cadence - Southwick, Inc." is not cut at " - " when the page prints it as one name; a
  heading row never becomes an issuer; a carried issuer never crosses a schedule boundary.
- Unit tests for each lookaround rewrite (old and new forms agree on the examples) and for the carry rule.

## Agent run (task L6)

Units (19-T12, one bundle per unit, dependent units together):

| Unit | Example | Bundle | Expected volume |
|---|---|---|---|
| Label shape not covered by any pattern | Ares counts with commas; Blue Owl affiliation in the middle (2026-06-30); "(fka ..., Inc.)" with a comma | about 12 labels of the shape, the printed cells of those rows, tagged facts present (principal, shares, spread), no production names | tens |
| A " - " cell in BCRED and HPS whose cut is not the label's | "Cadence - Southwick, Inc." | the cell, the label, the heading above, facts on the row | under 20 |
| Table signature with no `label_source` rule | a new schedule layout | header row, first rows, title | 0 today; this is the "changed" trigger |

- Sonnet, one API request per bundle, twice with the options reversed; both runs must agree; the check accepts.
- The agent returns a rule (a pattern with named parts and examples, or a column assignment) or "cannot tell".
  Never a row's answer.
- A label that differs from the page in name (646 issuers) is not agent work: it is a finding with the page value
  published (if the owner agrees, question 1) and the label value held.

## Constraints for label parts

Hard (follow from the definition; block after a first count):

| # | Constraint | First count |
|---|---|---|
| N1 | The label parts in order rebuild the label | not built (L3); expected 0 by construction |
| N2 | Every published position has an issuer from some source | page gives one on all but 1 position |
| N3 | A page-read part comes from the position's own row, or (issuer only) from a row with facts above it in the same schedule | carry rule as measured; 4 positions carried from a heading row (Ares 2, Apollo 2) to be listed |

Flag (medium; listed, never block, never change a value):

| # | Constraint | First count |
|---|---|---|
| N4 | Page issuer and label issuer agree | 646 differ (Ares 209, BCRED 93, Blue Owl 220, Apollo 102, HPS 22) |
| N5 | Page instrument and label instrument agree (Ares, Blue Owl, Apollo) | to count in L5; Ares 324 labels carry extra text such as share counts |
| N6 | An instrument text naming debt implies principal, rate or spread on the row | Ares 53, BCRED 15, Blue Owl 2,244 (its unfunded-commitment rows), Apollo 0, HPS 160 |
| N7 | An instrument text naming only equity implies no spread | Ares 81, BCRED 61, Blue Owl 121, Apollo 8, HPS 29 (PIK preferred is legitimate; slice C decides) |
| N8 | One printed issuer cell, one issuer text on every row beneath (label issuer part = carried issuer) | Ares 151 of 12,463 differ |
| N9 | Apollo: the label head equals the heading texts above | 616 of 8,034 differ |
| N10 | An issuer text has letters, no footnote marks, no affiliation words | to count in L4 |

N6 and N7 belong to K9 (class against amounts) once slice C supplies the class; in L they run on words only, as a
count.

## Owner questions

| # | Question | Recommendation |
|---|---|---|
| 1 | Which source leads for issuer and instrument? | The printed page, with the label as check, for all five funds. The label is a reused XBRL member that goes stale (slice A: 192 of 194 rate disagreements were stale labels); the page is printed for the quarter. Production's own corrections side with the page on 494 of 513 |
| 2 | Hold the issuer as printed or normalised? | As printed (footnote marks removed). Casing and legal-form normalisation belong to position identity, not L. Differences in case or punctuation only are `convention` |
| 3 | Bar for agreement between page and label | No pass mark; report the share per fund and quarter, every disagreement a finding. A fund whose agreement falls by more than 2 points in a quarter is listed for the owner, as a "changed" signal |
| 4 | Where production's split is wrong and L's right (e.g. "Cadence - Southwick, Inc.") | Cause `old_wrong`, each case listed with its label and printed cell |
| 5 | "(fka ...)", "(dba ...)" inside the printed issuer | Keep as printed in `issuer`. Splitting the former name out is a later choice |
| 6 | Trailing row number | Keep as its own part (`row_number`), as recommended 2026-11-25. Not printed, so never compared with the page |
| 7 | Apollo's 733 brand pairs and industry list in the wrapper | Not loaded as rules; kept as a test set for the page reading of heading 0 and heading 1 |
| 8 | BCRED and HPS instrument | L fills `instrument_text` only from the " - " text in the cell; otherwise empty. The kind (lien, class) comes from the section heading in slice C |
| 9 | The 3 relabels the page does not reproduce, and the label-keyed corrections | Examined one by one in L8; applied if the printed line supports them, else listed |

## Out of scope

- What an instrument is (class, lien, type), what a heading means, the industry mapping: slices C and I.
- Rate and maturity text in Apollo's label as a source: slice R reads the cells; the tags win. Kept only as parts.
- Footnote markers and non-accrual: slice F.
- Name normalisation, entity resolution, position ids and matching.
- Any change to production, its wrappers or its stores. Network access, SEC downloads, a model call inside a build.
