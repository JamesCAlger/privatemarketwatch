-- Text slice C task C8: seed class_constraint refers only to what exists. Ceiling 0, error.
--   family not in list      applies_family is not a family of seed class_category
--   category not in list    applies_category or except_category is not a value of seed class_category
--   unknown fact            a fact name outside the six the macro builds (principal, rate, spread, reference_rate, shares, no_lien)
--   constraint family empty a family or category given that no category of the list has (the constraint would never apply)
with k as (select * from {{ ref('class_constraint') }})
, f as (select distinct family from {{ ref('class_category') }})
, facts as (
    select constraint_id, unnest(string_split(facts, ';')) as fact from k
    union all
    select constraint_id, unnest(string_split(unless_facts, ';')) from k where nullif(unless_facts, '') is not null
)
select constraint_id, 'family not in list' as problem from k
where nullif(applies_family, '') is not null and applies_family not in (select family from f)
union all
select constraint_id, 'category not in list' from k
where (nullif(applies_category, '') is not null and applies_category not in (select value from {{ ref('class_category') }}))
   or (nullif(except_category, '') is not null and except_category not in (select value from {{ ref('class_category') }}))
union all
select constraint_id, 'unknown fact ' || fact from facts
where fact not in ('principal', 'rate', 'spread', 'reference_rate', 'shares', 'no_lien')
union all
select constraint_id, 'applies to no category' from k
where nullif(applies_family, '') is not null and nullif(applies_category, '') is not null
  and not exists (select 1 from {{ ref('class_category') }} c where c.family = k.applies_family and c.value = k.applies_category)
