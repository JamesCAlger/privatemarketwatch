-- Text slice C task C9: seed class_value_rule is well formed. Error, ceiling 0. Fails on: two rows for one rule key and field; a rule key
-- with two precedences or two rule names; a family or category (applies or except) that is not in class_category.
with r as (select * from {{ ref('class_value_rule') }})

, dup as (
    select 'duplicate rule key and field' as problem, rule_key, field as detail
    from r group by rule_key, field having count(*) > 1
)

, prec as (
    select 'rule key with two precedences or names' as problem, rule_key, null as detail
    from r group by rule_key having count(distinct precedence) > 1 or count(distinct rule) > 1
)

, fam as (
    select 'unknown family' as problem, rule_key, x as detail
    from (select rule_key, unnest(string_split(applies_family, ';')) as x from r where nullif(applies_family, '') is not null)
    where x not in (select family from {{ ref('class_category') }})
)

, cat as (
    select 'unknown category' as problem, rule_key, x as detail
    from (
        select rule_key, unnest(string_split(applies_category, ';')) as x from r where nullif(applies_category, '') is not null
        union all
        select rule_key, unnest(string_split(except_category, ';')) as x from r where nullif(except_category, '') is not null
    )
    where x not in (select value from {{ ref('class_category') }})
)

select * from dup
union all select * from prec
union all select * from fam
union all select * from cat
