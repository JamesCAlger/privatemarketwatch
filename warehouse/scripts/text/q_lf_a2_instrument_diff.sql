-- Text slice L final fix wave (2026-11-28): copied from the final review's query a2_apollo_instr_diff.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
select cik, part, difference_kind, count(*) n,
  count(*) filter (where other_value like '%' || chr(8211) || '%') label_has_endash,
  count(*) filter (where other_value like '%' || chr(65533) || '%') label_has_fffd,
  count(*) filter (where value like '%' || chr(8211) || '%') page_has_endash
from int_text_name_read where is_published and status='differ' group by all order by 1,2,4 desc
