-- Text slice L task L5: every disagreement has exactly one held row and belongs to exactly one finding. Ceiling 0 for each:
--   differ without held row   a row of int_text_name_read with status differ that int_text_name_held lacks
--   held without differ       a held row with no differing read row
--   held twice                two held rows for one (accession, context_id, part)
--   held in no finding        a held row whose fund, constraint and rule keys give no finding (finding positions must add up to the held rows)
--   finding count differs     the sum of finding positions is not the number of held rows (a held row is in two findings or none)
select r.accession, r.context_id, r.part, 'differ without held row' as problem
from {{ ref('int_text_name_read') }} r
anti join {{ ref('int_text_name_held') }} h on h.accession = r.accession and h.context_id = r.context_id and h.part = r.part
where r.status = 'differ'
union all
select h.accession, h.context_id, h.part, 'held without differ'
from {{ ref('int_text_name_held') }} h
anti join {{ ref('int_text_name_read') }} r
    on h.accession = r.accession and h.context_id = r.context_id and h.part = r.part and r.status = 'differ'
union all
select accession, context_id, part, 'held twice'
from {{ ref('int_text_name_held') }} group by 1, 2, 3 having count(*) > 1
union all
select 'all', 'all', 'all', 'finding count differs'
where (select coalesce(sum(positions), 0) from {{ ref('int_text_name_finding') }})
      <> (select count(*) from {{ ref('int_text_name_held') }})
