-- Text slice L final fix wave (2026-11-28): copied from the final review's query b3_double_space.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
-- Ruling 16(b): doubled white space inside a core, and whether any published value carries one
with c as (
  select r.cik, r.accession, r.context_id, o.is_published, l.affiliation_text is not null as has_aff, l.marker_text is not null as has_marker,
    regexp_matches(r.core, '\S\s{2,}\S') as core_dbl, regexp_matches(l.label, '\S\s{2,}\S') as label_dbl
  from int_label_read r join int_label l using (accession, context_id) join int_label_outcome o using (accession, context_id)
)
select cik, is_published, has_aff, has_marker, label_dbl, count(*) filter (where core_dbl) core_double, count(*) n
from c where core_dbl group by all order by 1,2
