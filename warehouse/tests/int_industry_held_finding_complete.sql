-- Text slice I task I2: every disagreement is a held row and every held row is in exactly one finding. Ceiling 0, error:
--   label differ not held          a read row with label_check differ and no label_differs_from_heading held row
--   corrected page differ not held a read row with corrected_page_check differ and no corrected_page_differs_from_page row
--   held twice                     two held rows with the same position and constraint
--   finding rows differ            the sum of finding held_rows is not the number of held rows
select r.accession, r.context_id, 'label differ not held' as problem
from {{ ref('int_industry_read') }} r
anti join {{ ref('int_industry_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.constraint_name = 'label_differs_from_heading'
where r.label_check = 'differ'
union all
select r.accession, r.context_id, 'corrected page differ not held'
from {{ ref('int_industry_read') }} r
anti join {{ ref('int_industry_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.constraint_name = 'corrected_page_differs_from_page'
where r.corrected_page_check = 'differ'
union all
select accession, context_id, 'held twice'
from {{ ref('int_industry_held') }}
group by accession, context_id, constraint_name having count(*) > 1
union all
select 'all', 'all', 'finding rows differ'
where (select coalesce(sum(held_rows), 0) from {{ ref('int_industry_finding') }})
      <> (select count(*) from {{ ref('int_industry_held') }})
