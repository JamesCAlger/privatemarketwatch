-- Text slice C task C9: seed class_value_rule is well formed. Error, ceiling 0. Fails on: two rows for one rule key and field; a rule key
-- with two precedences or two rule names; a family or category (applies or except) that is not in class_category; a page row without its
-- _unsure_basis twin, or an unsure row that is no twin (fix round 1).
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

, twin as (
    -- fix round 1 (ruling 32): every page row has an unsure twin (key || '_unsure_basis') with the same field, effect, scope, condition and
    -- precedence, and every unsure row is such a twin
    select 'page row without its unsure twin' as problem, p.rule_key, p.field as detail
    from r p
    where p.basis = 'page' and not exists (
        select 1 from r u where u.basis = 'unsure' and u.rule_key = p.rule_key || '_unsure_basis' and u.field = p.field
          and u.rule = p.rule and u.effect = p.effect and u.condition = p.condition and u.precedence = p.precedence
          and coalesce(u.applies_family, '') = coalesce(p.applies_family, '') and coalesce(u.applies_category, '') = coalesce(p.applies_category, '')
          and coalesce(u.except_category, '') = coalesce(p.except_category, ''))
    union all
    select 'unsure row that is no twin' as problem, u.rule_key, u.field
    from r u
    where u.basis = 'unsure' and not exists (
        select 1 from r p where p.basis = 'page' and u.rule_key = p.rule_key || '_unsure_basis' and u.field = p.field)
)

select * from dup
union all select * from twin
union all select * from prec
union all select * from fam
union all select * from cat
