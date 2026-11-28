-- Text slice L task L3 fix round 3: the rows the old-against-new test returns after the dash guard (reason, count, ceiling, one example). Read-only.
select right(cik, 4) || ' ' || reason || ' differs ' || differs || ' ceiling ' || ceiling || ' | ' || substr(example, 1, 90) as r
from "warehouse"."main_dbt_test__audit"."label_split_old_new_cut" order by cik, reason
