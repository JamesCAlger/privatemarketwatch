# Text slice F task FM: footnote-status model pilot (2026-12-09)

Owner's go for the paid calls: 2026-12-09, live session. Question tested: can a model say, from a footnote's text alone, whether
the footnote gives the investments it marks one of five statuses. Jev (`jev-1.13.0`) against Sonnet (`claude-sonnet-5-5`) and
Haiku (`claude-haiku-5-5`, both effort low). Owner decision 19-T5 (whether Jev is used) stays OPEN: seven hard items do not
settle it.

## What was run

- Items: 50 distinct footnote texts, 10 per fund (`docs/fm_pilot_items.csv`, query `scripts/text/q_f0_1_pilot_items.sql`),
  spread over keyword groups; the keyword is a sampling device and was never sent.
- One request per (item, status, option order): 5 statuses, options `yes`, `no`, `cannot_tell` forward and reversed. `cannot_tell`
  was added to the plan's yes/no so that an unclear footnote does not force a guess; it is scored as an abstention.
- Arms: Sonnet forward and reversed, Haiku forward and reversed, Jev forward and reversed (250 questions each), and Jev as a
  check on Sonnet's forward answer ("a reviewer answered X; is that correct?", 249 questions: Sonnet abstained on one).
- Calls: Claude 1,000 (cap 1,100), Jev 749 (cap 750). No error, no retry. Runner `scripts/text/footnote_model_test/run_pilot.py`
  (the Anthropic API over HTTP: no SDK in the warehouse venv); analysis `analyze_pilot.py`. Outputs, not tracked:
  `scratch/2026-12-09_footnote_model_pilot/` in the main checkout.

## The key, and its weakness

No independent labels exist. Key = the answer all six classifier runs gave where they agree (243 of 250), else the owner's ruling
(7, `docs/fm_pilot_rulings.csv`). The owner's seven rulings accept the agent's reading; the agent is a Claude model, so the key
may lean toward Sonnet. Of the 243 unanimous answers the owner read 61 (a random 30, then all 31 unanimous `yes`) and changed
none; the other 182 (all `no`, most of them a footnote about one status asked about another) are assumed right.

## Results

| Run | Right | Wrong | Abstained | Changed between option orders | Mean seconds | Tokens in / out (250 q) |
|---|---:|---:|---:|---:|---:|---|
| Sonnet forward | 249 | 1 | 0 | 0 | 1.2 | 86,720 / 5,916 |
| Sonnet reversed | 249 | 1 | 0 | | 1.2 | 86,720 / 5,972 |
| Haiku forward | 245 | 2 | 3 | 3 | 1.2 | 86,720 / 5,650 |
| Haiku reversed | 245 | 1 | 4 (one unparsed) | | 1.2 | 86,720 / 5,271 |
| Jev forward | 246 | 3 | 1 | 1 | 0.6 | 130,310 / 10,002 |
| Jev reversed | 246 | 3 | 1 | | 0.6 | 130,310 / 10,002 |

Cost at the price list cached 2026-11-03 (not re-checked): Sonnet about 0.47 USD, Haiku about 0.02 USD for 500 calls each. Jev's
price is not known to the agent.

By status, not unanimous: non-accrual 0, non-qualifying 0, restricted 0, PIK 2, unfunded 5. The three statuses with fixed legal
wording were answered alike by every run, the planted trap included ("qualifying" in a note on interest expense).

- Sonnet's one error: `F38126-37594859` PIK, a schedule-wide note on reference rates that says some investments may pay PIK
  (yes both times; ruled cannot_tell). Jev made the same error with scores 0.80 and 0.90.
- Jev's score: 492 of 500 p(yes) are at most 0.1 or at least 0.9. Its two other errors have middling scores (0.42 to 0.73).
- Jev as a check on Sonnet: 247 correct, 2 incorrect. Both flags were false alarms by the key (one is Jev's own error on the
  fund's credit facility); it did not flag Sonnet's one error.
- Replay, Jev first and Sonnet where Jev's p(yes) is between 0.1 and 0.9 or Jev says cannot_tell: 249 right, 1 wrong, 5 of 250
  sent to Sonnet. Same accuracy as Sonnet alone. Not recommended: it saves cents (about 1,600 distinct footnote texts in the
  five funds; five questions each on Sonnet is about 8 USD once) and adds a second paid service and a threshold.

## What the pilot shows and does not

1. On these items Sonnet is the most accurate and the only model whose answer never changed with the option order. Haiku
   abstains on the hard items. Jev is close, faster, and its score separates its own doubtful answers.
2. The question was too loose. "Does the footnote say that the investment it marks ..." does not fit three kinds of footnote
   seen here: one that covers the whole schedule with named exceptions (BCRED restricted: "All securities are exempt ... excluding
   Loar Holdings ..."), one that introduces a table (Ares and Apollo commitments), and a general explanation (the HPS rate note).
   A link from marker to position would apply the BCRED footnote wrongly. The full test asks about scope separately.
3. Candidate statuses seen beyond the five: non-income-producing (Ares: "Investments without an interest rate are non-income
   producing"). Rate-floor and reference-rate notes are rate information, not a status.
4. Not shown: accuracy on wording not in the sample; anything about applying a status to positions (the link, task F1); that
   agreement between models is correctness beyond the 61 answers read.

## Recommendation (for the owner; nothing decided)

Sonnet as the classifier, twice with the options reversed. Haiku dropped (no useful saving). Jev, if used, as an independent
second opinion on Sonnet rather than a first stage: an item goes to the owner where Sonnet's two runs differ, Jev disagrees
with Sonnet, or Jev's score is middling (4 of 250 here). 19-T5 is settled by the full test, not by this pilot.

## Draft questions for the full test (about 200 items; to be approved by the owner before any call)

Q1, once per status. "Does the footnote assert that the investments it applies to <status>? Answer yes only if the footnote
asserts it of those investments. Answer no if it only says that some unnamed investments may, if it describes a policy, a
calculation or a movement table, or if it is about the fund's own borrowings." Options yes, no, cannot_tell. Status phrases:
are on non-accrual status; are not qualifying assets under Section 55(a) of the 1940 Act; are, or may be deemed, restricted
securities; pay or may pay some or all of their interest or dividends in kind under their terms; have an unfunded or undrawn
commitment.

Q2, once per footnote. "What does the footnote apply to?"
- marked_investments: the specific investments that carry its marker.
- whole_schedule: every investment in the schedule, or every investment of a named class, with or without named exceptions.
- table_or_list: it introduces a table or list printed with the footnote; the detail per investment is in that table.
- explanation: it explains a column, an abbreviation, a convention or how a number is calculated, and says nothing about the
  status of particular investments.
- fund_level: it is about the fund itself (its borrowings, expenses, policies, totals), not about investments.
- cannot_tell.
