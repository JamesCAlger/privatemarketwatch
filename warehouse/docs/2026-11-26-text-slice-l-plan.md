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

## Owner decisions of 2026-11-27 (slice R items, answered before L starts)

| Item | Owner's answer | What it changes |
|---|---|---|
| Spread and the PIK margin | Three fields, the same logic as rates: `spread` (the total margin, cash plus PIK), `spread_cash`, `pik_spread` | Task L0 below. Today `int_text_rate_read` holds the cash margin as `spread` and stores a PIK margin over a reference rate as a PIK rate |
| PIK dividend on preferred stock as an all-in rate (893 Ares rows) | Decide in slice C | Nothing now. The 893 values stay as read, grade as today, and are listed at the opening of slice C |

Task L0 (before L1; a slice R change, built and reviewed as a slice R fix round):

- `spread` = `spread_cash` + `pik_spread` where both are read; where only one margin is printed, `spread` equals it
  and the other is empty, not zero.
- New hard constraint beside K1 to K3: the two legs add to the total (as the legs check for rates).
- A PIK margin printed over a reference rate ("S+# PIK") is `pik_spread`.
- Measure, do not assume: `cmp_rate` on spread before and after. The 152 differences with production were all
  attributed to this definition; the count left after the change is reported with a cause each.
- Not decided by the owner, my reading, to confirm: on a row whose PIK margin sits over a reference rate, `pik_rate`
  (the PIK leg of the all-in rate) is left as it is read today until the count above is in. Whether the reference
  rate itself is paid in cash or in kind is not printed on most of these rows.

## Owner questions

Three change what is built and need an answer before L starts (1, 2, 8). The other six can run on the
recommendation and be changed later at the cost of one model edit and a rebuild; they are listed so the owner can
overrule, not because the build waits on them.

### Needed before the build

Owner's answers, 2026-11-27: question 1, the page leads; question 2, as printed ("we can add unique identities
later"); question 8, option a. Questions 3 to 7 and 9: recommendations accepted (6 and 7 after the owner
asked why they differ: the row number is not printed, Apollo's brand and industry are). Go to build given 2026-11-27.

**Question 1. Which source leads for issuer and instrument: the printed page or the label?**

- The two differ on 646 issuers (Ares 209, BCRED 93, Blue Owl 220, Apollo 102, HPS 22) of about 63,700 positions.
- Page leads: the published name is the cell printed that quarter. The label value is held beside it and every
  difference is a finding. Example: BCRED label "Reverb Buyer, Inc.", page "Radnet, Inc."; the page name is
  published.
- Label leads: the published name is the XBRL member's name, as production does today, and production's 409 issuer
  corrections and 202 relabels are still needed each quarter.
- Evidence: production's own corrections side with the page on 494 of 513; the 202 Blue Owl relabels equal the page
  on 199.
- Risk if the page leads: a carried issuer taken from the wrong row above. Measured signal: 151 of 12,463 Ares
  carried issuers do not match the start of the label; not examined one by one. They would be findings, not silent.
- What this does not decide: which text matching across quarters uses. L keeps the filed label whole
  (`label_filed`) and its row number, so a matcher can use either. (A separate check of what production's matcher
  uses was started 2026-11-27.)
- Recommendation: the page, for all five funds.

**Question 2. Hold the issuer as printed, or normalised?**

- As printed: "Hercules Borrower, LLC (dba The Vincit Group)" stays exactly so; only footnote marks are removed.
  A difference with production in case, punctuation or "&" against "and" is counted as `convention`, not an error.
- Normalised: L would strip legal forms, casing and "dba" text. That is the work position identity already does
  with its own key, so two normalisations would exist and could disagree.
- Consequence of "as printed": the same company can appear under two spellings across funds or quarters in this
  field. Grouping by company must use the identity key, not this text.
- Recommendation: as printed.

**Question 8. BCRED and HPS print no instrument column. What goes in `instrument_text`?**

- These two funds print the kind of instrument as a section heading ("First Lien Debt"), not on the row. 1,823
  BCRED and 307 HPS cells print "Issuer - Instrument" in the one cell.
- Option a (recommended): `instrument_text` holds only the text after " - " where the cell prints it, and is empty
  on the other rows (about 13,700 BCRED and 8,100 HPS positions). The class and lien come from the heading in
  slice C.
- Option b: copy the section heading into `instrument_text` now. The field is then filled, but it mixes two things
  (a row's own text and a heading whose meaning slice C has not yet decided), and a wrong parent heading would put
  the wrong instrument on every row beneath it.
- Consequence of a: until slice C, most BCRED and HPS rows show no instrument in this field. Production shows the
  same today (instrument filled on 1,805 of 15,499 BCRED rows, 353 of 8,442 HPS rows).

### Can run on the recommendation

**Question 3. A pass mark for agreement between page and label?**

- Recommendation: none. Report the share per fund and quarter; every disagreement is a finding.
- A fund whose agreement falls by more than 2 points in a quarter is listed for the owner as a sign the filing's
  format changed. The 2 points is a first setting, not measured; today's shares are 93.0% (Apollo) to 99.7% (HPS).
- The alternative, a hard bar, would stop a fund's build when a filer renames members, which is the label's fault
  and not the reading's.

**Question 4. Cases where production's cut is wrong and L's is right.**

- Example: HPS "Cadence - Southwick, Inc." is one company; production cuts it into issuer "Cadence". Blue Owl
  2026-06-30: production's instrument reads "Non-Affiliated Issuer First lien ...".
- Recommendation: cause `old_wrong` in the comparison, each case listed with its label and printed cell, so the
  owner can see them. Nothing is changed in production.

**Question 5. "(fka ...)" and "(dba ...)" inside the printed issuer.**

- Recommendation: keep inside `issuer`, as printed. Splitting the former or trading name into its own field is a
  later choice and loses nothing if deferred.

**Question 6. The trailing row number in BCRED, HPS, Ares and Blue Owl labels ("Kaseya, Inc. 2").**

- It is the filer's way of telling apart two positions in one issuer. It is not printed on the page.
- Recommendation: its own part (`row_number`), never compared with the page, never part of the issuer.

**Question 7. Apollo's 733 "brand before legal name" pairs and its industry list in the wrapper.**

- Production needs them to cut Apollo's label. The page prints brand and industry as headings, so the page reading
  does not need them.
- Recommendation: do not load them as rules; keep them as a test set (the page reading of the two headings should
  reproduce them, and the misses are listed).

**Question 9. The 3 relabels the page does not reproduce, and the 213 corrections keyed by label text.**

- Recommendation: examined one by one in task L8. Applied where the printed line supports them, otherwise listed
  for the owner with the printed line beside the correction.

Short form of the nine, as first written:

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
