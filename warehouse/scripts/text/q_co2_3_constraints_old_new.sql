-- Ruling 57 (owner 2026-11-30): constraint rows (K1 to K12) whose result changed between the base build (5596b0ff, attached read-only)
-- and the live build, per fund, constraint, old and new result and reason, with the printed instrument text.
attach '../scratch/2026-11-30_owner_rulings/base_5596b0ff.duckdb' as base (read_only);
with cell as (select accession, context_id, any_value(value) as instrument_text from int_text_name_read
              where part = 'instrument_text' and is_published group by all)
select n.cik, n.constraint_name, c.instrument_text
    , coalesce(o.result, '') || ' (' || coalesce(o.reason, '') || ')' as old_result
    , coalesce(n.result, '') || ' (' || coalesce(n.reason, '') || ')' as new_result
    , count(*) as positions
from main.int_text_class_constraint n
join base.main.int_text_class_constraint o using (accession, context_id, constraint_name)
left join cell c using (accession, context_id)
where o.result is distinct from n.result or o.reason is distinct from n.reason
group by all order by 1, 2, 3
