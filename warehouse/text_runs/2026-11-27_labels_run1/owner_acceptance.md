# Owner sheet: run 2026-11-27_labels_run1 (text slice L task L6)

Recommendation (controller ruling 25): accept NEITHER rule. Nothing is written to a wrapper (ruling 24). The facts are below so you can overrule.

What the checks say now (fix round 2): both units pass every check on their own and are `conflicts_with_accepted`: each rule fits the other unit's labels, so they cannot both be written. First reading: `accepted_by_check`;
after fix round 1: `would_break_other_labels`, which was wrong for this case (the labels it counted belong to the sibling unit, not to labels the fund reads today; controller ruling 26). Neither is an acceptance; your recommendation below is unchanged.
The two units are Blue Owl (0001812554), both at 2026-06-30, and one format that our unit grouping split in two: `<issuer>  <instrument>` with a DOUBLE space between them.

## Why not, in plain words

- The only cue that separates the issuer from the instrument in these labels is that double space. It is not in the filing as a separator. Our own cut of the affiliation text leaves it behind in the label core. A rule that reads it describes our cut, not the filing.
- (Amended by the final fix wave, ruling 35.) The stray space is NOT collapsed: the label core keeps it by design, because the core maps back to label positions. The recommendation stands for the same reason as before: the space is ours, not the filing's, so a rule that reads it does not describe the filing.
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

## If you overrule: the exact steps for "I want unit X anyway"

Name ONE of the two units, X = `4d0ca742c2eebe2b` (its rule also fits the 5th position, so once written it covers both units' labels). From the repository root, in this order. Nothing is written until step 3.

1. Freeze (reads the verdicts once, writes `warehouse\text_runs\2026-11-27_labels_run1\accepted_rules.json`; `--owner-accepted` makes the grade `owner` and records that you accepted it; leave it out and the grade stays `untested`):
   `warehouse\.venv\Scripts\python.exe warehouse\scripts\text\accepted_rules_to_wrappers.py --kind name --run-dir warehouse\text_runs\2026-11-27_labels_run1 --freeze --units 4d0ca742c2eebe2b --owner-accepted 4d0ca742c2eebe2b`
2. Check (reads only the record; exit 1 means a wrapper would change, which is expected the first time):
   `warehouse\.venv\Scripts\python.exe warehouse\scripts\text\accepted_rules_to_wrappers.py --kind name --run-dir warehouse\text_runs\2026-11-27_labels_run1 --check`
3. Write (adds the rule to `warehouse/wrappers/0001812554.json` after its other `label_split` entries; the same command without `--check`):
   `warehouse\.venv\Scripts\python.exe warehouse\scripts\text\accepted_rules_to_wrappers.py --kind name --run-dir warehouse\text_runs\2026-11-27_labels_run1`
4. Reload the wrapper copies: `.\warehouse\load_readings.ps1`
5. Rebuild: `.\warehouse\dbt.ps1 build --threads 2`. The two units leave the worklist; their labels are read by the rule (grade as chosen). Run step 2 again: it must report no change.
To add another unit later, or retire this one: `--freeze --replace --units KEY` (existing rules are carried over) or `--freeze --replace --retire 4d0ca742c2eebe2b`.

Which verdicts you can overrule this way: only `accepted_by_check`, and `conflicts_with_accepted` (name ONE unit of the pair; naming both is an error). Which you cannot: `would_break_other_labels`, `page_disagrees`, `rebuild_fails`,
`cases_fail`, `runs_differ`, `page_covers_too_few`, `unstable`, `cannot_tell`, `loader_refused`, `rule_unusable`, `invalid_reply`. `--units` refuses them ("not an accepted unit"). For those a check found a fault in the rule or in the evidence: the rule has to change
(a new proposal run) or the check be revisited, not be overruled.
