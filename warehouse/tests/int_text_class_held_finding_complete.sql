-- Text slice C task C4: every disagreement is a held row and every held row is in exactly one finding. Ceiling 0, error, for each:
--   differ without held row   a read row with status differ and no cell_differs_from_heading held row for its field
--   label differ not held     a read row with label_check differ and no label_differs held row
--   held twice                two held rows with the same position, field, constraint, value, source and rule
--   finding rows differ       the sum of finding held_rows is not the number of held rows
select r.accession, r.context_id, r.field, 'differ without held row' as problem
from {{ ref('int_text_class_read') }} r
anti join {{ ref('int_text_class_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.field = r.field
       and h.constraint_name = 'cell_differs_from_heading'
where r.status = 'differ'
union all
select r.accession, r.context_id, r.field, 'label differ not held'
from {{ ref('int_text_class_read') }} r
anti join {{ ref('int_text_class_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.field = r.field and h.constraint_name = 'label_differs'
where r.label_check = 'differ'
union all
select accession, context_id, field, 'held twice'
from {{ ref('int_text_class_held') }}
group by accession, context_id, field, constraint_name, held_value, held_source, held_rule_id having count(*) > 1
union all
select 'all', 'all', 'all', 'finding rows differ'
where (select coalesce(sum(held_rows), 0) from {{ ref('int_text_class_finding') }})
      <> (select count(*) from {{ ref('int_text_class_held') }})
