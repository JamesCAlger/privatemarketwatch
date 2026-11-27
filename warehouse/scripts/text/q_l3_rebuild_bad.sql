-- Text slice L task L3: labels failing tests/int_label_part_rebuild.sql by fund and problem; then run int_label_part_rebuild first. Read-only.
select right(o.cik, 4) || ' ' || t.problem || ' ' || o.outcome || ' ' || count(*) as r
from "warehouse"."main_dbt_test__audit"."int_label_part_rebuild" t
join int_label_outcome o using (accession, context_id) group by o.cik, t.problem, o.outcome order by 1
