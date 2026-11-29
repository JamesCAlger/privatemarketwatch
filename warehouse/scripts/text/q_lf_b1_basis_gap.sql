-- Text slice L final fix wave (2026-11-28): copied from the final review's query b1_basis_gap.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
with rc as (select distinct cik, accession, context_id from int_row_corrected where role = 'position' and is_published),
pp as (select distinct cik, accession, context_id from int_page_position where is_published),
gap as (
  select coalesce(rc.cik, pp.cik) as cik, coalesce(rc.accession, pp.accession) as accession, coalesce(rc.context_id, pp.context_id) as context_id,
    case when pp.context_id is null then 'rc_only' when rc.context_id is null then 'pp_only' end as side
  from rc full join pp on rc.accession = pp.accession and rc.context_id = pp.context_id
  where rc.context_id is null or pp.context_id is null
)
select g.cik, g.side, count(*) n,
  count(*) filter (where exists (select 1 from int_text_name_read r where r.accession=g.accession and r.context_id=g.context_id and r.part='issuer' and r.value is not null)) as has_issuer_read,
  count(*) filter (where exists (select 1 from int_text_name_read r where r.accession=g.accession and r.context_id=g.context_id and r.part='issuer' and r.is_published)) as read_says_published,
  count(*) filter (where exists (select 1 from int_name_corrected n where n.accession=g.accession and n.context_id=g.context_id and n.field='issuer' and n.value is not null)) as has_corrected_issuer,
  count(*) filter (where exists (select 1 from int_label l where l.accession=g.accession and l.context_id=g.context_id)) as has_label,
  count(*) filter (where exists (select 1 from int_page_position p where p.accession=g.accession and p.context_id=g.context_id)) as in_page_position_any,
  count(*) filter (where exists (select 1 from cmp_row_set c where c.accession=g.accession and c.context_id=g.context_id and c.basis='published' and c.side='both')) as in_cmp_both
from gap g group by 1,2 order by 1,2
