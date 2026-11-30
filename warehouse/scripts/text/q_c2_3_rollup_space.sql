-- Text slice C task C2: size of the combination space the roll-up tests run over and how the rules resolve it. Reads
-- the built seeds and int_class_rollup. Combinations: 14 categories x 9 liens (8 + none) x 12 types (11 + none) x 2
-- issuer kinds. Per target field: allowed combinations resolved to a value, to undecided, or not at all (0 expected).
with cat as (select value as category, takes_lien from class_category)
, lien as (select value as lien from class_lien union all select '(empty)')
, typ as (select value as instrument_type from class_type union all select '(empty)')
, kind as (select * from (values ('company'), ('fund_vehicle')) as k(issuer_kind))
, combo as (
    select cat.category, lien.lien, typ.instrument_type, kind.issuer_kind,
           (lien.lien = '(empty)' or cat.takes_lien) and (cat.category <> 'fund_interest' or kind.issuer_kind = 'fund_vehicle') as is_allowed
    from cat cross join lien cross join typ cross join kind
)
, m as (
    select c.category, c.lien, c.instrument_type, c.issuer_kind, c.is_allowed, r.target_field, r.target_status, r.specificity,
           max(r.specificity) over (partition by c.category, c.lien, c.instrument_type, c.issuer_kind, r.target_field) as best
    from combo c join int_class_rollup r
      on (r.category = '*' or r.category = c.category) and (r.lien = '*' or r.lien = c.lien)
     and (r.instrument_type = '*' or r.instrument_type = c.instrument_type) and (r.issuer_kind = '*' or r.issuer_kind = c.issuer_kind)
)
select 'combinations' as what, null as target_field, count(*) as n from combo
union all select 'allowed', null, count(*) from combo where is_allowed
union all select 'rules', null, count(*) from int_class_rollup
union all
select 'allowed resolved ' || target_status, target_field, count(*)
from m where is_allowed and specificity = best group by all
order by 1, 2
