-- Owner rulings of 2026-11-30: freshness rows (int_text_class_freshness) gone or new, base snapshot (21c615b6) against the live build.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with o as (select cik, report_date, kind, field, key_text, values_before, values_after, key_is_unique from base.main.int_text_class_freshness),
n as (select cik, report_date, kind, field, key_text, values_before, values_after, key_is_unique from main.int_text_class_freshness)
select 'gone' as move, * from (select * from o except select * from n)
union all
select 'new', * from (select * from n except select * from o)
order by cik, kind, key_text, move
