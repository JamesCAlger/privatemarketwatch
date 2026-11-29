-- Text slice L task L3: examples of parts failing the positions test. Read-only.
select t.problem || ' | ' || t.part || ' [' || t.part_start || ',' || t.part_end || '] text=' || t.text || ' || label=' || l.label as r
from "warehouse"."main_dbt_test__audit"."int_label_part_positions" t
join int_label l using (accession, context_id) order by random()
