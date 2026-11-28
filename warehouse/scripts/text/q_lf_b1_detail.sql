-- Text slice L final fix wave (2026-11-28): copied from the final review's query b1_detail.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
with rc as (select distinct cik, accession, context_id from int_row_corrected where role = 'position' and is_published),
pp as (select distinct accession, context_id from int_page_position where is_published),
gap as (select rc.* from rc anti join pp on rc.accession = pp.accession and rc.context_id = pp.context_id)
select g.cik, n.source_read, n.status, n.rule_id_read, n.reason, count(*) n, min(n.value) ex_value, min(c.result) cmp_result_min, max(c.result) cmp_result_max
from gap g left join int_name_corrected n on n.accession=g.accession and n.context_id=g.context_id and n.field='issuer'
left join cmp_name c on c.accession=g.accession and c.context_id=g.context_id and c.field='issuer'
group by all order by 1
