-- Text slice L task L3 (controller ruling 13): a trailing number int_label HELD because the page prints it as part of the
-- name ("Pikes Peak CLO 3") must stay inside a name part (issuer or instrument_text), not be eaten by a group of the
-- pattern. EXPECTED FAILURE until the L2 fix round removes the unnamed row-number group from the label_split patterns:
-- the patterns of L2 consume a trailing " 3" in an unnamed group, so the part ends before it. Ceiling
-- baseline_max.int_label_part_held_number_outside_name: 7 (the 7 held contexts, measured), to be tightened to 0 by the
-- controller after the L2 fix. A rise is a new held number the cut loses.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_label_part_held_number_outside_name']) }}
select l.accession, l.context_id, l.label, l.row_number_held
from {{ ref('int_label') }} l
where l.row_number_held is not null
  and not exists (
      select 1 from {{ ref('int_label_part') }} p
      where p.accession = l.accession and p.context_id = l.context_id
        and p.part in ('issuer', 'instrument_text')
        and regexp_matches(p.text, '\s' || l.row_number_held || '$')
  )
