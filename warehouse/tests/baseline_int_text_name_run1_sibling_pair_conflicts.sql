-- Text slice L task L6 fix round 2 (controller ruling 26): a regression through the REAL ladder, on the committed run 2026-11-27_labels_run1. Its two
-- units of one fund (4d0ca742c2eebe2b, 4d4972ef999c0d7d) are one format that the unit grouping split in two; each rule fits the other's labels. With the labels of sibling
-- proposable units left out of the would-break count, both pass the ladder and the cross-proposal rung must name them conflicts_with_accepted, each naming the
-- other. Returns a row for any of the two that has another verdict or another partner. Ceiling 0. A baseline test: it reads the committed seeds of one run
-- (not run in the CI fixture) and will need rewriting if that run is ever replaced.
select u.unit_key, v.verdict, v.conflicts_with
from (values ('4d0ca742c2eebe2b', '4d4972ef999c0d7d'), ('4d4972ef999c0d7d', '4d0ca742c2eebe2b')) u(unit_key, partner)
left join {{ ref('int_text_name_proposal_verdict') }} v on v.run_id = '2026-11-27_labels_run1' and v.unit_key = u.unit_key
where v.verdict is distinct from 'conflicts_with_accepted' or v.conflicts_with is distinct from u.partner
