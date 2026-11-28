# Owner sheet: run 2026-11-27_labels_run1 (text slice L task L6)

Recommendation (controller ruling 25): accept NEITHER rule. Nothing is written to a wrapper (ruling 24). The facts are below so you can overrule.

After fix round 1 the checks themselves no longer call either rule accepted: each fits labels the other unit leaves unparsed (verdict `would_break_other_labels`; first reading: `accepted_by_check`).
The two units are Blue Owl (0001812554), both at 2026-06-30, and one shape: `<issuer>  <instrument>` with a DOUBLE space between them.

## Why not, in plain words

- The only cue that separates the issuer from the instrument in these labels is that double space. It is not in the filing as a separator. Our own cut of the affiliation text leaves it behind in the label core. A rule that reads it describes our cut, not the filing.
- That stray space is to be collapsed in the final fix wave. After that these labels have no separator between issuer and instrument, and no pattern reads them: they stay unparsed.
- The second unit is a single label. One label is no evidence of a format.
- The two rules fit each other's labels (3 of 3 and 1 of 1 each way, `q_l6_run_overlap.sql`). Written together, each of the 5 labels would match two rules and become unparsed.

Cost of not accepting: the 5 positions stay unparsed on the label side. The published issuer and instrument come from the printed page and do not change.

## The facts (so you can overrule)

Unit 4d0ca742c2eebe2b: 3 distinct labels, 4 positions, 2026-06-30. Forward pattern `(?P<issuer>.+?)\s{2,}(?P<instrument_text>(?:First|Second) lien.*)`, parts issuer and instrument_text.

| Label (core) | Issuer part | Instrument part | Printed issuer | Printed instrument |
|---|---|---|---|---|
| Vessco Midco Holdings, LLC  First lien senior secured loan | Vessco Midco Holdings, LLC | First lien senior secured loan | Vessco Midco Holdings, LLC | First lien senior secured loan |
| W.A. Kendall and Company, LLC  First lien senior secured loan | W.A. Kendall and Company, LLC | First lien senior secured loan | W.A. Kendall and Company, LLC | First lien senior secured loan |
| W.A. Kendall and Company, LLC  First lien senior secured revolving loan | W.A. Kendall and Company, LLC | First lien senior secured revolving loan | W.A. Kendall and Company, LLC | First lien senior secured revolving loan |

Unit 4d4972ef999c0d7d: 1 label, 1 position, 2026-06-30. Label `VCI Asset Holdings LLC  First lien senior secured loan`. Forward pattern `(?P<issuer>.+?)\s{2,}(?P<instrument_text>(?:First|Second)\s+lien.*)` gives issuer "VCI Asset Holdings LLC", instrument "First lien senior secured loan"; printed issuer "VCI Asset Holdings LLC", printed instrument "First lien senior secured loan".

- Dates if accepted: 2026-06-30 to 2026-06-30 for each (formats `proposed_4d0ca742c2eebe2b`, `proposed_4d4972ef999c0d7d`).
- Checks passed in the first reading: both orders cut every core identically; own cases hold; every core rebuilds; the issuer agrees with the printed issuer on 4 of 4 and 1 of 1; no label the fund already reads is made ambiguous.
- What accepting would change: the label side of 4 (and 1) positions would go from "unparsed, whole label as the issuer, untested" to "split into issuer and instrument, untested". The published values do not change either way.
- Cost if wrong: small (one quarter, 5 positions), but see the first two points above: the rule would read an artifact.

## If you overrule

Write only ONE of the two (the 4d0ca742c2eebe2b rule covers all 5 positions): freeze with `accepted_rules_to_wrappers.py --kind name --run-dir warehouse/text_runs/2026-11-27_labels_run1 --freeze --units 4d0ca742c2eebe2b --owner-accepted 4d0ca742c2eebe2b`, then `--check`, then the write, then `load_readings.ps1` and a dbt build. `--units` is
refused if the unit is not an accepted unit; since the first reading no unit is `accepted_by_check`, so naming one needs the checks to be revisited first (their count of other unparsed labels is what now stops both).
