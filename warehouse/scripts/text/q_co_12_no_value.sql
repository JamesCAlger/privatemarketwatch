-- Owner rulings of 2026-11-30: read positions with no value per field and fund (the count behind var class_no_value_max), base snapshot
-- (21c615b6) against the live build.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with o as (select field, cik, count(*) as n from base.main.int_text_class_read
           where is_published and status = 'no_value' and field in ('category', 'lien', 'instrument_type') group by all),
n as (select field, cik, count(*) as n from main.int_text_class_read
      where is_published and status = 'no_value' and field in ('category', 'lien', 'instrument_type') group by all)
select coalesce(n.field, o.field) as field, coalesce(n.cik, o.cik) as cik, o.n as old, n.n as new
from n full join o using (field, cik) order by 1, 2
