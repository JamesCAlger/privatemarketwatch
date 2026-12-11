-- Text slice C task C10: how class corrections land in int_class_corrected and int_class_position, never erasing. Ceiling 0 problems.
--   (1) every applied class correction on a field other than the issuer kind (step class) names a row of int_class_corrected whose value is
--       the correction's value (value_after), whose value_read differs from it, with differs_from_read true, correction_outcome applied
--       and the reason class of the applied outcome;
--   (2) a correction the roll-up reproduces or a withdrawal of an absent value states the value: the row has that value (correction_outcome
--       reproduced or absent) unless an applied correction of the same field and position states another;
--   (3) every applied issuer-category correction and every reproduced issuer correction that conflicts with the effective read
--       shows in int_class_position with the corrected issuer kind and correction provenance;
--   (4) int_class_corrected has one row per published position and field (six fields): none twice, none missing;
--   (5) a class correction on a context that is not a published position has no row in int_class_corrected or int_class_position;
--   (6) fix round 1, the converse of (1): every row of int_class_corrected with differs_from_read true is either an applied correction or the
--       issuer-kind path (reason issuer_kind_correction, no correction on the field), and the issuer-kind path has an effective issuer-category
--       correction on the position.
with applied as (
    select a.correction_id, a.accession, a.context_id, a.field_row, a.value_before, a.value_after, a.reason
    from {{ ref('int_correction_application') }} a
    where a.step = 'class' and a.outcome = 'applied'
)

, effective_issuer as (
    select a.correction_id, a.accession, a.context_id, a.value_after, a.outcome_key
    from {{ ref('int_correction_class') }} a
    left join {{ ref('int_class_position_read') }} r on r.accession = a.accession and r.context_id = a.context_id
    where a.field_row = 'issuer_kind'
      and (a.outcome_key like 'applied|%'
           or (a.outcome_key = 'no_op|reproduced_by_read' and a.value_after is distinct from r.issuer_kind_rollup))
)

select 'applied class correction not shown in int_class_corrected' as problem, a.correction_id, a.accession, a.context_id, a.field_row as field
from applied a
left join {{ ref('int_class_corrected') }} c on c.accession = a.accession and c.context_id = a.context_id and c.field = a.field_row
where a.field_row <> 'issuer_kind'
  and (c.field is null
       or c.value is distinct from a.value_after
       or c.value_read is not distinct from a.value_after
       or not c.differs_from_read
       or c.correction_outcome is distinct from 'applied'
       or c.reason is distinct from a.reason)
union all
select 'reproduced or absent class correction does not state the value', r.correction_id, r.accession, r.context_id, r.field_row
from {{ ref('int_correction_application') }} r
join {{ ref('int_class_corrected') }} c on c.accession = r.accession and c.context_id = r.context_id and c.field = r.field_row
where r.step = 'class' and r.outcome = 'no_op' and r.reason in ('reproduced_by_read', 'already_absent') and r.field_row <> 'issuer_kind'
  and c.value is distinct from r.value_after
  and not exists (
      select 1 from applied a where a.accession = r.accession and a.context_id = r.context_id and a.field_row = r.field_row)
union all
select 'effective issuer-category correction not shown in int_class_position', a.correction_id, a.accession, a.context_id, 'issuer_kind'
from effective_issuer a
left join {{ ref('int_class_position') }} p on p.accession = a.accession and p.context_id = a.context_id
where (p.accession is null
       or p.issuer_kind is distinct from a.value_after
       or p.issuer_kind_rollup is distinct from a.value_after
       or p.issuer_kind_from is distinct from 'correction')
union all
select 'issuer-category correction provenance does not match an effective correction', p.issuer_kind_correction_id, p.accession, p.context_id, 'issuer_kind'
from {{ ref('int_class_position') }} p
where p.issuer_kind_from = 'correction'
  and not exists (
      select 1 from effective_issuer a
      where a.accession = p.accession and a.context_id = p.context_id and a.correction_id = p.issuer_kind_correction_id
        and a.outcome_key = p.issuer_kind_correction_outcome_key)
union all
select 'int_class_corrected rows are not one per published position and field', null, null, null, cast(count(*) as varchar)
from {{ ref('int_class_corrected') }}
having count(*) <> 6 * (select count(*) from {{ ref('int_class_position') }})
    or count(*) <> count(distinct accession || '|' || context_id || '|' || field)
union all
select 'class correction on an unpublished context has a class row', a.correction_id, a.accession, a.context_id, a.field_row
from {{ ref('int_correction_application') }} a
join {{ ref('int_class_corrected') }} c on c.accession = a.accession and c.context_id = a.context_id and c.field = a.field_row
join {{ ref('int_row_corrected') }} r on r.accession = a.accession and r.context_id = a.context_id
where a.step = 'class' and a.outcome = 'no_op' and a.reason = 'target_not_published' and not r.is_published
union all
select 'differs from the read with no applied correction and not the issuer-kind path', c.correction_id, c.accession, c.context_id, c.field
from {{ ref('int_class_corrected') }} c
where c.differs_from_read
  and c.correction_outcome is distinct from 'applied'
  and c.reason is distinct from 'issuer_kind_correction'
union all
select 'issuer-kind path row without an effective issuer-category correction', c.correction_id, c.accession, c.context_id, c.field
from {{ ref('int_class_corrected') }} c
where c.reason = 'issuer_kind_correction'
  and (c.correction_id is not null
       or not exists (
           select 1 from effective_issuer a where a.accession = c.accession and a.context_id = c.context_id))
