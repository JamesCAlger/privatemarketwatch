-- Text slice L final fix wave (2026-11-28): copied from the final review's query f4_reproduced.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
select c.field_row, c.read_source, r.grade, r.status, count(*) n
from int_correction_name c
left join int_text_name_read r on r.accession=c.accession and r.context_id=c.context_id and r.part=c.field_row and r.level is null
where c.outcome_key = 'no_op|reproduced_by_read'
group by all order by 1,5 desc
