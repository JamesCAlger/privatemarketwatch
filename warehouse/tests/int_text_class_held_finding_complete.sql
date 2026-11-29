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
-- fix round 1 (review M4, rulings 16, 18, 19):
--   lien gate not held          a not_compared lien row with a lien from the cell or the lead heading and no lien_without_debt row
--   conflict not held           a conflicts element with no heading_conflict row (count of elements against count of rows)
--   superseded not listed       a superseded element with no superseded_section_heading row (likewise)
--   blocked label not held      a read row whose label value the guard blocked with no label_contradicts_page row
--   one fact held twice         a label_differs row whose value equals a cell_differs_from_heading value of the same position and field
union all
select r.accession, r.context_id, r.field, 'lien gate not held'
from {{ ref('int_text_class_read') }} r
anti join {{ ref('int_text_class_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.field = r.field and h.constraint_name = 'lien_without_debt'
where r.field = 'lien' and r.status = 'not_compared' and (r.heading_value is not null or r.cell_value is not null)
union all
select r.accession, r.context_id, r.field, 'conflict not held'
from {{ ref('int_text_class_read') }} r
where len(coalesce(r.conflicts, [])) <> (select count(*) from {{ ref('int_text_class_held') }} h
    where h.accession = r.accession and h.context_id = r.context_id and h.field = r.field and h.constraint_name = 'heading_conflict')
union all
select r.accession, r.context_id, r.field, 'superseded not listed'
from {{ ref('int_text_class_read') }} r
where len(coalesce(r.superseded, [])) <> (select count(*) from {{ ref('int_text_class_held') }} h
    where h.accession = r.accession and h.context_id = r.context_id and h.field = r.field
      and h.constraint_name = 'superseded_section_heading')
union all
select r.accession, r.context_id, r.field, 'blocked label not held'
from {{ ref('int_text_class_read') }} r
anti join {{ ref('int_text_class_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.field = r.field and h.constraint_name = 'label_contradicts_page'
where r.label_blocked
union all
select l.accession, l.context_id, l.field, 'one fact held twice'
from {{ ref('int_text_class_held') }} l
join {{ ref('int_text_class_held') }} c
    on c.accession = l.accession and c.context_id = l.context_id and c.field = l.field
       and c.constraint_name = 'cell_differs_from_heading' and c.held_value = l.held_value
where l.constraint_name = 'label_differs'
union all
select accession, context_id, field, 'held twice'
from {{ ref('int_text_class_held') }}
group by accession, context_id, field, constraint_name, held_value, held_source, held_rule_id having count(*) > 1
union all
select 'all', 'all', 'all', 'finding rows differ'
where (select coalesce(sum(held_rows), 0) from {{ ref('int_text_class_finding') }})
      <> (select count(*) from {{ ref('int_text_class_held') }})
