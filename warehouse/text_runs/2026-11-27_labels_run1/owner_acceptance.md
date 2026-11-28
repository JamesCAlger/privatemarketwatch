# Owner acceptance list: run 2026-11-27_labels_run1 (text slice L task L6)

Two units passed every check. Nothing is written to a wrapper (controller ruling 24): name patterns wait for your acceptance, once per fund and format.
A passed check means the pattern fits, rebuilds and agrees with the printed issuer on the rows of its own unit. It does not mean the cut is right: no page was read by a person.

Both are Blue Owl (0001812554), both at 2026-06-30, and both are the same shape: `<issuer>  <instrument>` with a DOUBLE space between them, which is what the label keeps where
its affiliation text was cut out. They are one format, not two. Read the warning at the end before accepting.

## Unit 4d0ca742c2eebe2b

- Shape: issuer, two or more spaces, an instrument that starts "First lien" or "Second lien". 3 distinct labels, 4 positions, all at 2026-06-30.
- Real labels and what the pattern cuts (forward pattern `(?P<issuer>.+?)\s{2,}(?P<instrument_text>(?:First|Second) lien.*)`, parts issuer and instrument_text):

| Label (core) | Issuer part | Instrument part | Printed issuer | Printed instrument |
|---|---|---|---|---|
| Vessco Midco Holdings, LLC  First lien senior secured loan | Vessco Midco Holdings, LLC | First lien senior secured loan | Vessco Midco Holdings, LLC | First lien senior secured loan |
| W.A. Kendall and Company, LLC  First lien senior secured loan | W.A. Kendall and Company, LLC | First lien senior secured loan | W.A. Kendall and Company, LLC | First lien senior secured loan |
| W.A. Kendall and Company, LLC  First lien senior secured revolving loan | W.A. Kendall and Company, LLC | First lien senior secured revolving loan | W.A. Kendall and Company, LLC | First lien senior secured revolving loan |

- Dates if accepted: valid_from 2026-06-30, valid_to 2026-06-30 (the unit's own quarter), format `proposed_4d0ca742c2eebe2b`.
- Checks: both orders gave rules that cut every core identically (the two patterns differ in text); own cases hold; every core rebuilds; the proposed issuer agrees with the printed issuer on 4 of 4 positions; it fits no label of the fund that a fund rule already reads and breaks none (0 broken labels).
- What accepting changes: 4 positions go from "unparsed, whole label as the issuer, untested" to "split into issuer and instrument, untested" on the LABEL side. The published issuer and instrument are the printed page's and do not change. Their page-against-label comparison (N4, N5) would then compare the label's issuer with the page's, as for other positions.
- Cost if wrong: small. The rule is dated to one quarter and reads 4 positions. If the double space is not what separates issuer and instrument in a later quarter, nothing reads those labels (they stay unparsed, as today). A wrong cut here would show as a page-against-label disagreement the next time the units are built.

## Unit 4d4972ef999c0d7d

- Shape: the same as above. 1 label, 1 position, at 2026-06-30.
- Real label: `VCI Asset Holdings LLC  First lien senior secured loan`. Forward pattern `(?P<issuer>.+?)\s{2,}(?P<instrument_text>(?:First|Second)\s+lien.*)` gives issuer "VCI Asset Holdings LLC" and instrument "First lien senior secured loan"; printed issuer "VCI Asset Holdings LLC", printed instrument "First lien senior secured loan".
- Dates if accepted: 2026-06-30 to 2026-06-30, format `proposed_4d4972ef999c0d7d`.
- Checks: both orders cut the core identically; agrees with the printed issuer on 1 of 1; 0 broken labels. Evidence is one label.
- What accepting changes: 1 position, as above.
- Cost if wrong: the same, and the evidence is thinner (one label).

## Warning: accept ONE rule, not both

The checks test each proposal against the fund's existing rules, not against the other proposals of the run. Unit 4d0ca742c2eebe2b's pattern fits all 4 cores of both units, and unit 4d4972ef999c0d7d's pattern also fits all 4 (`q_l6_run_overlap.sql`: 3 of 3 and 1 of 1 each way). If both were written, each of those labels would match two rules and become unparsed (ambiguous), so the two together would make things worse than none. Recommendation: accept only `proposed_4d0ca742c2eebe2b` (it covers all 5 positions); leave `proposed_4d4972ef999c0d7d` unwritten. The units were separate only because the family grouping put the one-label VCI core in a different family (no comma in the issuer).

To write an accepted rule (only after you say so): `accepted_rules_to_wrappers.py --kind name --run-id 2026-11-27_labels_run1 --owner-accepted 4d0ca742c2eebe2b` writes BOTH accepted units; to write one, the unit not accepted would first have to be left out (the script has no unit filter yet). This is a gap the controller should decide on before any write.
