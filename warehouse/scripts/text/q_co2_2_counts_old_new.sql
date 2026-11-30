-- Ruling 57 (owner 2026-11-30): what moved between the base build (5596b0ff, attached read-only) and the live build, per fund: held rows
-- and findings by constraint; constraint results by constraint (rows whose result changed, old -> new); C9 position-and-key pairs that
-- entered or left a key (with class basis and candidate rows); cmp_class rows by field, result and cause; freshness rows.
attach '../scratch/2026-11-30_owner_rulings/base_5596b0ff.duckdb' as base (read_only);
with held as (
    select 'held rows' as what, cik, constraint_name as k, '' as move, count(*) as n_old, 0 as n_new from base.main.int_text_class_held group by all
    union all select 'held rows', cik, constraint_name, '', 0, count(*) from main.int_text_class_held group by all
    union all select 'findings', cik, constraint_name, '', count(*), 0 from base.main.int_text_class_finding group by all
    union all select 'findings', cik, constraint_name, '', 0, count(*) from main.int_text_class_finding group by all
    union all select 'constraint findings', cik, constraint_name, '', count(*), 0 from base.main.int_text_class_constraint_finding group by all
    union all select 'constraint findings', cik, constraint_name, '', 0, count(*) from main.int_text_class_constraint_finding group by all
    union all select 'freshness rows', cik, kind, '', count(*), 0 from base.main.int_text_class_freshness group by all
    union all select 'freshness rows', cik, kind, '', 0, count(*) from main.int_text_class_freshness group by all
    union all select 'cmp_class', cik, field || ' ' || result || ' ' || coalesce(cause, ''), '', count(*), 0 from base.main.cmp_class group by all
    union all select 'cmp_class', cik, field || ' ' || result || ' ' || coalesce(cause, ''), '', 0, count(*) from main.cmp_class group by all
    union all select 'c9 candidate rows', cik, rule, '', count(*), 0 from base.main.int_class_value_candidate group by all
    union all select 'c9 candidate rows', cik, rule, '', 0, count(*) from main.int_class_value_candidate group by all
),
k as (
    select 'constraint result' as what, n.cik, n.constraint_name as k, o.result || ' -> ' || n.result || ' (' || n.reason || ')' as move
        , count(*) as n_old, count(*) as n_new
    from main.int_text_class_constraint n join base.main.int_text_class_constraint o using (accession, context_id, constraint_name)
    where o.result is distinct from n.result group by all
),
co as (select distinct cik, rule, accession, context_id, class_basis from base.main.int_class_value_candidate),
cn as (select distinct cik, rule, accession, context_id, class_basis from main.int_class_value_candidate),
c as (
    select 'c9 pairs' as what, cik, rule as k, 'left (' || class_basis || ')' as move, count(*) as n_old, 0 as n_new
    from (select * from co except select * from cn) group by all
    union all
    select 'c9 pairs', cik, rule, 'entered (' || class_basis || ')', 0, count(*) from (select * from cn except select * from co) group by all
)
select what, cik, k, move, sum(n_old) as old, sum(n_new) as new from held group by all having sum(n_old) <> sum(n_new)
union all select * from k
union all select * from c
order by 1, 2, 3, 4
