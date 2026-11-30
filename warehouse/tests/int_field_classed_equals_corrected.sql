-- Text slice C task C9: where no candidate is applied, int_field_classed.value is the corrected value (int_field_corrected.value), and
-- the model has exactly the rows of int_field_corrected. With the sign-off seed empty (2026-11-29) this means: value equals the corrected
-- value on every row. Error, ceiling 0.
with c as (select * from {{ ref('int_field_classed') }})
, f as (select accession, context_id, field, value from {{ ref('int_field_corrected') }})

select coalesce(c.accession, f.accession) as accession, coalesce(c.context_id, f.context_id) as context_id
    , coalesce(c.field, f.field) as field
    , case
        when c.accession is null then 'corrected row missing'
        when f.accession is null then 'row not in int_field_corrected'
        when c.value_before is distinct from f.value then 'value_before is not the corrected value'
        else 'value differs from the corrected value without an applied rule'
      end as problem
from c
full outer join f on f.accession = c.accession and f.context_id = c.context_id and f.field = c.field
where c.accession is null or f.accession is null or c.value_before is distinct from f.value
   or (not c.applied and c.value is distinct from f.value)
   -- with no rule signed, every value is the corrected value (whatever applied says)
   or ((select count(*) from {{ ref('class_value_rule_signed') }}) = 0 and (c.applied or c.value is distinct from f.value))
