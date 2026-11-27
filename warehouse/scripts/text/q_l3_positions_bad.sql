-- Text slice L task L3: parts failing tests/int_label_part_positions.sql, by problem and fund; then examples. Read-only.
select right(o.cik, 4) || ' ' || t.problem || ' ' || t.part || ' ' || count(*) as r
from "warehouse"."main_dbt_test__audit"."int_label_part_positions" t
join int_label_outcome o using (accession, context_id) group by o.cik, t.problem, t.part order by 1
