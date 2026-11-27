-- Text slice L task L3: examples of labels failing the rebuild test, with their parts. Read-only.
select t.problem || ' | ' || t.label || ' || ' || (select string_agg(p.part || '[' || p.part_start || ',' || p.part_end || ']=' || p.text, ' ; ' order by p.part_start) from int_label_part p where p.accession = t.accession and p.context_id = t.context_id) as r
from "warehouse"."main_dbt_test__audit"."int_label_part_rebuild" t order by random()
