# Text slice F task F2: what each footnote says (2026-12-10)

Built on `warehouse-slice-f`, on the owner's go. Five v0.5 funds. Nothing is applied to positions yet (that is F3) and no mart
changed. Every rule below is a draft by a model that NOBODY HAS READ; the owner's sheet is `docs/f2_family_sheet.csv`.

Checks: full dbt build PASS 2,169, WARN 147, ERROR 0; 724 pytests; CI fixture build passes.

## What was built

| Task | What | Where |
|---|---|---|
| F2a | The wording-family function, frozen, with cases that must merge and cases that must split | macro `footnote_family`, `tests/footnote_family_cases.sql`; `family_key` on `int_footnote_printed` |
| F2b | The status list as data: five statuses, each with the question phrase the model test measured | seed `footnote_status` |
| F2c | Sonnet's draft per wording family: five status questions and "who is it about", each asked twice (options reversed) | `scripts/text/footnote_model_test/run_rules.py`; sheet `docs/f2_family_sheet.csv` |
| F2d | Scope from where the number is printed: marked positions, section, whole schedule, explanation, not in schedule | `int_footnote_scope` |
| F2e | The rule kind `footnote_status` in the wrappers (loader version 18), the rule file, its two generators, the rule and classification models | `scripts/text/footnote_rules.json`, `int_footnote_rule`, `int_footnote_class` |
| F2f | Footnotes tagged to a position and printed nowhere in the schedule: a cause | `difference_cause` `footnote_of_another_list` |

Adding a status: one row in the seed, one more question in the drafting run, rules re-drafted. No model of the link changes.

## F2c: the drafting run

- 316 wording families need a rule: a footnote of the family reaches a published position by either route, or is printed for
  the whole schedule or a section, and is not the explanation of a column (Ares 39, BCRED 46, Blue Owl 89, Apollo 90, HPS 52).
- 3,792 calls to `claude-sonnet-5-5` (cap 4,000), no error, no unparsed answer. About 1.6 M tokens in, 126 K out: about
  4.5 USD at the price list cached 2026-11-03 (not re-checked).
- The restricted question now says a contractual lock-up is not a restricted security (owner ruling 2026-12-10).

Status answers, families with both runs yes:

| Fund | Non-accrual | Non-qualifying | Restricted | PIK | Unfunded |
|---|---:|---:|---:|---:|---:|
| Ares | 1 | 7 | 0 | 0 | 7 |
| BCRED | 2 | 3 | 7 | 0 | 4 |
| Blue Owl | 1 | 2 | 1 | 0 | 5 |
| Apollo | 3 | 4 | 2 | 0 | 3 |
| HPS | 1 | 2 | 3 | 0 | 1 |

- The two runs gave different answers, or could not tell, on a status for 5 of 316 families (1,580 status questions). Those
  five have NO rule and are listed as unclassified under a ceiling until the owner rules: Ares's schedule-wide note (1)
  (restricted yes / no), an Ares letters-of-credit note, a Blue Owl joint-venture note, two wordings of Apollo's "negative
  fair value is the result of the commitment being valued below par" (unfunded yes / cannot_tell).
- No family is drafted as PIK. Consistent with F0: the PIK footnotes of these funds are accounting or rate notes, and PIK
  sits in the rate column.
- BCRED's seven restricted families are all its schedule-wide note "All securities are exempt from registration ...". The
  status is in the rule; applying it to every position except the ones the text names is not built (below).
- The eight non-accrual families are the plain sentence ("Loan was on non-accrual status as of <date>") and three longer
  wordings that start with it (BCRED one, Apollo two, naming a company).

"Who is it about" (new question, not part of the model test):

| Answer | Families |
|---|---:|
| one investment (`position`) | 142 |
| neither (`general`) | 107 |
| the company (`issuer`) | 33 |
| the two runs differ, or cannot tell | 34 |

- The two runs differ on about one family in nine: a noisier question than the status questions, as the scope question was in
  the model test. Where they differ the rule says `undecided`.
- Ares, the fund the question was added for: the affiliated-person and control notes printed beside the company name are
  answered `issuer` in every wording (8 families). Its commitments note (a table by company; 15,029 links) is answered
  `general`, and the equity-commitments and SDLP notes are split. So for the notes that matter for a status later
  (affiliate, control) the answer agrees with where Ares prints them.

## F2d: scope

Footnotes by scope, all filings (those that reach a position or are marked in a schedule table):

| Fund | Marked positions | Whole schedule | Section | Explanation | Not in schedule |
|---|---:|---:|---:|---:|---:|
| Ares | 242 | 19 | 0 | 34 | 1 |
| BCRED | 216 | 71 | 0 | 140 | 8 |
| Blue Owl | 351 | 79 | 18 | 45 | 4 |
| Apollo | 378 | 5 | 0 | 60 | 27 |
| HPS | 303 | 25 | 0 | 50 | 13 |

- Whole schedule = the number is printed on the header of the name column. These are the "Unless otherwise indicated, all ..."
  notes. Explanation = printed on another column's header (cost, rate) or a total.
- Global default, no per-filer rule. A filer who prints a status footnote on the header of a column other than the name
  column would be read as an explanation; none seen in these five.

## F2e: rules and classification

- 311 rules in `scripts/text/footnote_rules.json`, written into the five wrapper copies (Ares 37, BCRED 46, Blue Owl 88,
  Apollo 88, HPS 52), all `draft_source` `sonnet_two_runs_agree`, grade `untested`. An owner ruling on the sheet
  (`owner_ruling`: `statuses=nonaccrual; about=position`, or `statuses=none`) turns a row into an `owner_ruled` rule the next
  time the drafting script runs; a ruling is also how the five open families get a rule.
- A rule is keyed on the fund and the wording family, dated from the first filing the family was seen in, open-ended.
- `int_footnote_class`, footnotes that need a rule: classified 366, ruled no status 1,344, unclassified 50 (the five open
  families).

How a rule fails, and what shows it:

| Failure | What shows it |
|---|---|
| A new quarter brings a wording not seen before | `int_footnote_unclassified_fund_ceiling` fails the build; the footnote is listed, never guessed |
| A rule no longer matches anything (family function changed, wrong fund) | `footnote_rule_matches_a_footnote` fails |
| A rule names a status that is not in the list | `footnote_rule_statuses_valid` fails |
| Two rules for one family at once | the loader refuses the wrapper |
| The family function changes by accident | `footnote_family_cases` fails |
| The rule is wrong (the draft misread the wording) | NOT shown by any test. Only the owner's reading, and in F4 the fund's own stated total |

## F2f: tagged to a position, printed nowhere in the schedule

53 footnotes. 40 belong to another footnote list than the one of the position's table: comparative-period notes ("... as of
December 31, 2023" in a 2024 filing) whose tag also reaches a few current positions. Their links (171 pairs) now carry the
cause `footnote_of_another_list` and are not to be relied on. The other 13 (Apollo 12, Ares 1) sit in the schedule's own
list with their number found on no row, header or heading; not explained.

## Not built, and limits

1. Nothing is applied to positions. F3 does non-accrual; it should use only links of grade `checked` or with a cause that is
   not `footnote_of_another_list`, and say which.
2. Whole-schedule and section statuses are not applied: BCRED's restricted note needs its named exceptions read from the text,
   and a section note needs the positions under the heading. Separate tasks after F3.
3. An issuer-row marker is still carried to every position under the issuer regardless of the rule's `about`. F3 must use
   `about` (carry only where `issuer`) before any issuer-row link gives a status.
4. No rule has been read by a person. Agreement of two runs of one model is not correctness: the model test found one shared
   error in 31 unanimous yes answers.
5. The family function splits on amounts written in words and on company names inside a note, so one meaning can be several
   families (Ares's affiliated-person note is four). That costs duplicate rules, by design.
6. All clear is not all correct.

## Owner rulings, 2026-12-10 (later the same day)

The owner read the 87 sheet rows marked `to_read` in eight groups in the live session and accepted the agent's recommendation
for every group. Recorded per row in `docs/f2_family_rulings.csv` (written by `scripts/text/f2_write_rulings.py`); the sheet's
`owner_ruling` column is filled from it. This supersedes the counts above where they differ.

| Group | Families | Ruling |
|---|---:|---|
| A. Non-accrual, plain sentence (a partial non-accrual counts) | 8 | `nonaccrual`, about the position |
| B. Not a qualifying asset | 18 | `non_qualifying`; about the issuer where the note says "this portfolio company" (Ares, Blue Owl), else the position |
| C. Restricted, marked on individual positions | 6 | `restricted`, about the position |
| D. Unfunded, stated of the position | 10 | `unfunded`, about the position |
| E. No status; only "about" was undecided (rate, Level 3, collateral, lock-up, ...) | 23 | no status |
| F. Unfunded by a commitments table | 10 | Ares (6, marked beside the company): new status `issuer_commitment`, about the issuer. Apollo (2, marked on rows): `unfunded`. BCRED Investee Funds (2): no status |
| G. BCRED's schedule-wide restricted note | 7 | `restricted`, schedule-wide; applied to no position until that task is built |
| H. The five families the two runs left open | 5 | no status |

- New status `issuer_commitment` (seed row, by owner ruling only; no model was asked about it): a commitments table marked
  beside the company says the company has an unfunded commitment, not that each of its positions is unfunded. Added with a
  seed row and rules, and no change to a model of the link: the extensibility the plan asked for, shown early.
- After the rulings: 316 rules, 87 `owner_ruled`, 229 still `sonnet_two_runs_agree` (all of them "no status", read by nobody).
  Every family that gives a status is owner-ruled. Footnotes that need a rule: classified 363 (grade owner), no status 184
  (owner) and 1,213 (untested), unclassified 0.
- What the owner accepted is the agent's grouping and reading, and the agent is a Claude model; six of the eight groups
  follow Sonnet's draft. Nothing independent of a Claude model stands behind a rule. The fund's own stated total (F4) is the
  first check that does.
- Checks after the rulings: every model downstream of the rules rebuilt, PASS 1,692, WARN 143, ERROR 0 (two selective runs;
  the full build earlier the same day covered the rest); 725 pytests; CI fixture build passes.
