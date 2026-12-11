# Text slice F task FM: footnote-status model test, full run (2026-12-10)

Follows the pilot (`baseline_text_footnote_model_pilot_2026-12-09.md`). Questions approved by the owner 2026-12-09; paid calls
on the owner's go. Sonnet (`claude-sonnet-5-5`, effort low) against Jev (`jev-1.13.0`); Haiku dropped by the owner. Owner
decision 19-T5 (whether Jev is used) is still OPEN; this document gives the evidence for it.

## What was run

- Items: 186 footnote texts of the five funds (`docs/fm_full_items.csv`, query `scripts/text/q_f0_2_full_items.sql`). One text
  per wording family, no family the pilot held, spread over keyword groups (the keyword was never sent). Ares gives 26 items,
  the others 40: Ares has only 34 families in all.
- Two questions, one per call. Q1 once per status (5 statuses; yes, no, cannot_tell). Q2 once per footnote (what the footnote
  applies to; six options). 186 x 6 = 1,116 questions per run; options forward and reversed.
- Arms: Sonnet forward, Sonnet reversed, Jev forward, Jev reversed, and Jev as a check on Sonnet's forward answer.
- Calls: Claude 2,232 (cap 2,500), Jev 3,347 (cap 3,650). No error. One Sonnet answer unparsed (a scope question).
- Tokens per run: Sonnet about 500,100 in / 38,000 out, 1.3 s per call; Jev 661,400 in / 50,700 out, 0.6 s per call. Sonnet
  cost for both runs about 2.75 USD at the price list cached 2026-11-03 (not re-checked). Jev's price is not known to the agent.
- Runner `scripts/text/footnote_model_test/run_full.py`, analysis `analyze_full.py` (third argument: the rulings file). Outputs,
  not tracked: `scratch/2026-12-09_footnote_model_full/` in the main checkout.

## The key, and its weakness

Status questions only (930). Key = the owner's ruling where one exists (7, `docs/fm_full_rulings.csv`), else the answer all four
runs gave (923). Key answers: 33 yes, 897 no.

- Six of the seven rulings accept the agent's reading; the agent is a Claude model. The seventh is the owner's own: a
  contractual lock-up is not a Securities Act restricted security.
- That seventh ruling overturned a unanimous yes. So agreement between the two models is not correctness: at least 1 of the 31
  unanimous yes answers was a shared error. The owner read all 31 unanimous yes and a random 30 of the rest. The other
  unanimous no answers (about 860) were not read and are assumed right; a shared missed yes among them would not show.
- Scope (Q2) has no key. Only agreement is reported for it.

## Status results (Q1)

| Run | Right | Wrong | Abstained | Of 33 key yes, found | Yes answers that are key yes |
|---|---:|---:|---:|---:|---:|
| Sonnet forward | 927 | 3 | 0 | 33 | 33 of 36 |
| Sonnet reversed | 926 | 2 | 2 | 32 | 32 of 34 |
| Jev forward | 928 | 2 | 0 | 32 | 32 of 33 |
| Jev reversed | 929 | 1 | 0 | 33 | 33 of 34 |

Changed between option orders: Sonnet 3, Jev 1. All four runs agree on 925 of 930. Not unanimous by status: non-accrual 0,
non-qualifying 0, restricted 1, PIK 1, unfunded 3.

The errors:

- Lock-up read as restricted, two footnotes (Blue Owl "contractual restrictions on sales"): Sonnet yes on both in both runs; Jev
  yes on one in both runs. The question did not say a lock-up is excluded; the ruling came after the test. A wording fix.
- Blue Owl accounting note on dividend and PIK dividend income: Sonnet forward yes (reversed no). Jev no.
- Apollo unfunded revolver obligations: Jev forward no (reversed yes; scores 0.50 and 0.52).
- Sonnet reversed abstained twice on unfunded (a subscription-agreement table; a currency-conversion note).

The two models cannot be told apart on these numbers: one to three errors in 930. Sonnet's errors are all a wrong yes, on two
subjects. The first test where Sonnet changed its answer with the option order (the pilot had none in 250).

Jev as a check on Sonnet's forward answers (930): 3 flagged. Two of Sonnet's three errors were flagged, one flag was a false
alarm, and the shared lock-up error was not flagged. In the pilot the check caught nothing; here it caught two.

Replay of the pilot's recommendation (Sonnet twice; to the owner where the two Sonnet runs differ, Jev forward differs, or the
check does not say correct): 6 of 930 go to the owner, 1 Sonnet error remains (the shared one). Without Jev: 3 go to the owner,
2 errors remain.

## Scope results (Q2), and why the question is dropped

186 footnotes. All four runs agree on 112 (60 pct). Sonnet changed with the option order on 20, Jev on 9. Sonnet and Jev differ
on 65, of which 59 are Jev answering `marked_investments` (Sonnet: explanation 26, table_or_list 15, whole_schedule 11,
fund_level 7). Jev's top score is at least 0.9 on only 74. The check flagged 29.

A footnote's text often does not say what it applies to; where the marker is printed does. Decision (owner, 2026-12-10): Q2 is
not asked of a model. Scope comes from marker placement (task F0/F1), with text used only for named exceptions and a footnote's
own table.

## Owner rulings from this test (2026-12-10)

- A contractual lock-up is not `restricted`, for every fund. Candidate status of its own.
- Partial non-accrual is ignored: a footnote saying part of a position is on non-accrual marks the position as non-accrual.
- The seven item rulings in `docs/fm_full_rulings.csv`.

## What the test shows and does not

1. Status from footnote text is a tractable question: about 99.7 pct of answers match the key for either model, on wording none
   of the questions were written from. The three statuses with fixed legal wording had no disagreement except the lock-up.
2. Errors concentrate where the status has no fixed wording or the definition was open (lock-up, PIK accounting notes,
   commitments tables). These are settled by a ruling on the wording family, once, not by a better model.
3. Not shown: correctness of the unread unanimous no answers; anything about which positions a footnote applies to (the link,
   F1); behaviour on other funds.
4. Defect found while writing this up: re-running `q_f0_2_full_items.sql` gives the same 186 items and texts but may name a
   different filing in `accession` and `footnote_id` for 52 of them (the same text sits in several filings and the tie is not
   broken). The committed file is the one the test used. Not fixed: the columns were never sent and are not used.

## Recommendation (for the owner; 19-T5 not decided)

- Classify per wording family, not per footnote: 536 families in the five funds, about 300 of them linked to a position
  (`baseline_text_footnote_f0_2026-12-10.md`). At that size the owner can read every yes.
- Sonnet twice with the options reversed, with the lock-up exclusion added to the restricted question.
- Jev as a second opinion is now supported by evidence (it halved the errors left, at 6 questions sent instead of 3), but the
  gain is one error in 930 and it adds a second paid service. Since every yes is read by the owner anyway, the agent's
  recommendation is to leave Jev out and keep the decision open only if its price turns out negligible.
