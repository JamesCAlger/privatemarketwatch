-- Text slice L task L8: how name corrections land in int_name_corrected, never erasing. Ceiling 0 problems.
--   (1) every applied name correction (step text) names a row of int_name_corrected with status corrected, or withdrawn for a
--       withdrawal, whose value is the correction's text (value_after; null for a withdrawal) and whose value_read is the value
--       the correction saw (value_before: the read's);
--   (2) a correction the read reproduces (no_op reproduced_by_read) changes nothing: where no applied correction sets the same name,
--       the row has status read and the value of the read;
--   (3) every row has the read's value beside the value (value_read) as the read gives it: a row with status read has value = value_read;
--   (4) differs_from_page is set exactly on an applied row, true where the page has a value that differs from the corrected one.
with applied as (
    select a.correction_id, a.accession, a.context_id, a.field_row as field, a.is_withdrawal, a.value_before, a.value_after, a.reason
    from {{ ref('int_correction_application') }} a
    where a.step = 'text' and a.outcome = 'applied'
)

select 'applied name correction not shown in int_name_corrected' as problem, a.correction_id, a.accession, a.context_id, a.field
from applied a
left join {{ ref('int_name_corrected') }} n on n.accession = a.accession and n.context_id = a.context_id and n.field = a.field
where n.field is null
   or n.status not in ('corrected', 'withdrawn')
   or n.status is distinct from case when a.is_withdrawal then 'withdrawn' else 'corrected' end
   or n.value is distinct from a.value_after
   or n.value_read is distinct from a.value_before
   -- fix round 1: the row carries the reason class of the applied outcome (it changes no value)
   or n.reason is distinct from case when a.is_withdrawal then 'correction_withdrawn'
                                     when a.reason is null then 'correction_applied'
                                     else 'correction_applied_' || a.reason end
union all
select 'reproduced correction changed the published value', r.correction_id, r.accession, r.context_id, r.field_row
from {{ ref('int_correction_application') }} r
join {{ ref('int_name_corrected') }} n on n.accession = r.accession and n.context_id = r.context_id and n.field = r.field_row
where r.step = 'text' and r.outcome = 'no_op' and r.reason = 'reproduced_by_read'
  and not exists (
      select 1 from applied a where a.accession = r.accession and a.context_id = r.context_id and a.field = r.field_row)
  and (n.status <> 'read' or n.value is distinct from n.value_read)
union all
select 'status read but value is not the read value', null, accession, context_id, field
from {{ ref('int_name_corrected') }}
where status = 'read' and value is distinct from value_read
union all
select 'differs_from_page not set as defined', correction_id, accession, context_id, field
from {{ ref('int_name_corrected') }}
where (status = 'read' and differs_from_page is not null)
   or (status <> 'read' and differs_from_page is null)
   or (status <> 'read' and differs_from_page is distinct from (page_value is not null and page_value is distinct from value))
