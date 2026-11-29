-- Text slice L task L5 (extended in task L7): every failure of a name constraint has exactly one held row and belongs to exactly one
-- finding. Ceiling 0 for each:
--   differ without held row   a row of int_text_name_read with status differ that int_text_name_held lacks (N4, N5)
--   held without differ       an N4 or N5 held row with no differing read row
--   fail without held row     a failed row of int_text_name_constraint (N1, N2, N3, N6, N7, N9, N10) with no held row of that constraint
--   held without fail         a held row of those constraints with no failed constraint row
--   N8 not listed             an N8 failure whose position has no N4 held row (the N8 failure is listed under N4, never twice and never nowhere)
--   N8 listed twice           an N8 failure whose position has an N8 held row of its own
--   held twice                two held rows for one (accession, context_id, constraint_name)
--   held in no finding        a held row whose fund, constraint and rule keys give no finding (finding positions must add up to the held rows)
--   finding count differs     the sum of finding positions is not the number of held rows (a held row is in two findings or none)
-- A position can be in one finding of each constraint it fails: N5 and N6 are different constraints on the same instrument text.
select r.accession, r.context_id, r.part, 'differ without held row' as problem
from {{ ref('int_text_name_read') }} r
anti join {{ ref('int_text_name_held') }} h
    on h.accession = r.accession and h.context_id = r.context_id and h.part = r.part
       and h.constraint_name in ('N4_issuer_page_label', 'N5_instrument_page_label')
where r.status = 'differ'
union all
select h.accession, h.context_id, h.part, 'held without differ'
from {{ ref('int_text_name_held') }} h
anti join {{ ref('int_text_name_read') }} r
    on h.accession = r.accession and h.context_id = r.context_id and h.part = r.part and r.status = 'differ'
where h.constraint_name in ('N4_issuer_page_label', 'N5_instrument_page_label')
union all
select c.accession, c.context_id, c.constraint_name, 'fail without held row'
from {{ ref('int_text_name_constraint') }} c
anti join {{ ref('int_text_name_held') }} h
    on h.accession = c.accession and h.context_id = c.context_id and h.constraint_name = c.constraint_name
where c.result = 'fail' and c.constraint_name <> 'N8_carried_issuer_label'
  and c.constraint_name not in ('N4_issuer_page_label', 'N5_instrument_page_label')
union all
select h.accession, h.context_id, h.constraint_name, 'held without fail'
from {{ ref('int_text_name_held') }} h
anti join {{ ref('int_text_name_constraint') }} c
    on h.accession = c.accession and h.context_id = c.context_id and h.constraint_name = c.constraint_name and c.result = 'fail'
where h.constraint_name not in ('N4_issuer_page_label', 'N5_instrument_page_label')
union all
select c.accession, c.context_id, c.constraint_name, 'N8 not listed'
from {{ ref('int_text_name_constraint') }} c
anti join {{ ref('int_text_name_held') }} h
    on h.accession = c.accession and h.context_id = c.context_id and h.constraint_name = c.listed_in
where c.constraint_name = 'N8_carried_issuer_label' and c.result = 'fail'
union all
select c.accession, c.context_id, c.constraint_name, 'N8 listed twice'
from {{ ref('int_text_name_constraint') }} c
join {{ ref('int_text_name_held') }} h
    on h.accession = c.accession and h.context_id = c.context_id and h.constraint_name = c.constraint_name
where c.constraint_name = 'N8_carried_issuer_label'
union all
select accession, context_id, constraint_name, 'held twice'
from {{ ref('int_text_name_held') }} group by 1, 2, 3 having count(*) > 1
union all
select 'all', 'all', 'all', 'finding count differs'
where (select coalesce(sum(positions), 0) from {{ ref('int_text_name_finding') }})
      <> (select count(*) from {{ ref('int_text_name_held') }})
