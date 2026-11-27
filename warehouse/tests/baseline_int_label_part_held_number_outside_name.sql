-- Text slice L task L3: a trailing number int_label HELD because the page prints it as part of the name ("Pikes Peak CLO 3") must be inside
-- a name part (issuer or instrument_text) of int_label_part, not cut off it. A plain guard, ceiling
-- baseline_max.int_label_part_held_number_outside_name = 0 (L2 fix round 1 put the patterns on the core text, which keeps a held
-- number; it was 7 before). A rise is a pattern or a cut that drops a held number.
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
