-- Owner rulings of 2026-11-30: constraints K1 to K12 and the C9 candidates, old -> new per position (base snapshot at 21c615b6 against the
-- live build). Constraint rows whose result or category changed, per fund, constraint, old and new result and category; C9
-- position-and-rule-key pairs that entered or left a key, per fund and key, with the class basis; constraint findings that are new or gone.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with ko as (select * from base.main.int_text_class_constraint), kn as (select * from main.int_text_class_constraint),
k as (
    select coalesce(kn.cik, ko.cik) as cik, coalesce(kn.constraint_name, ko.constraint_name) as k
        , coalesce(ko.result, '(none)') || ' -> ' || coalesce(kn.result, '(none)') as result
        , coalesce(ko.category, '') || ' -> ' || coalesce(kn.category, '') as category, count(*) as n
    from kn full join ko using (accession, context_id, constraint_name)
    where ko.result is distinct from kn.result or ko.category is distinct from kn.category
       or ko.category_rule_key is distinct from kn.category_rule_key
    group by all
),
co as (select distinct cik, rule, accession, context_id, class_basis from base.main.int_class_value_candidate),
cn as (select distinct cik, rule, accession, context_id, class_basis from main.int_class_value_candidate),
c as (
    select cik, rule, 'left' as move, class_basis, count(*) as n from (select * from co except select * from cn) group by all
    union all
    select cik, rule, 'entered', class_basis, count(*) from (select * from cn except select * from co) group by all
),
fo as (select cik, constraint_name, positions, finding_id from base.main.int_text_class_constraint_finding),
fn as (select cik, constraint_name, positions, finding_id from main.int_text_class_constraint_finding),
f as (
    select cik, constraint_name, 'gone' as move, count(*) as findings, sum(positions) as positions
    from fo anti join fn using (finding_id) group by all
    union all
    select cik, constraint_name, 'new', count(*), sum(positions) from fn anti join fo using (finding_id) group by all
)
select 'constraint' as what, cik, k as key, result as move, category as detail, n from k
union all select 'c9', cik, rule, move, class_basis, n from c
union all select 'constraint finding', cik, constraint_name, move, 'positions ' || positions, findings from f
order by 1, 2, 3, 4
