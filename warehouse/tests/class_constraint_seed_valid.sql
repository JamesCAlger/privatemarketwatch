-- Text slice C task C8: seed class_constraint refers only to what exists. Ceiling 0, error.
--   family not in list      applies_family is not a family of seed class_category
--   category not in list    applies_category or a category of except_category (semicolon list) is not a value of seed class_category
--   unknown fact            a fact name outside the eight the macro builds (principal, principal_nonzero, no_principal, rate, spread,
--                           reference_rate, shares, no_lien) in facts, unless_facts, pass_note_facts or split_facts
--   applies to no category  a family and a category given that do not belong together (the constraint would never apply)
with k as (select * from {{ ref('class_constraint') }})
, f as (select distinct family from {{ ref('class_category') }})
, facts as (
    select constraint_id, unnest(string_split(facts, ';')) as fact from k
    union all
    select constraint_id, unnest(string_split(unless_facts, ';')) from k where nullif(unless_facts, '') is not null
    union all
    select constraint_id, unnest(string_split(pass_note_facts, ';')) from k where nullif(pass_note_facts, '') is not null
    union all
    select constraint_id, unnest(string_split(split_facts, ';')) from k where nullif(split_facts, '') is not null
)
, excepted as (
    select constraint_id, unnest(string_split(except_category, ';')) as category from k where nullif(except_category, '') is not null
)
select constraint_id, 'family not in list' as problem from k
where nullif(applies_family, '') is not null and applies_family not in (select family from f)
union all
select constraint_id, 'category not in list' from k
where nullif(applies_category, '') is not null and applies_category not in (select value from {{ ref('class_category') }})
union all
select constraint_id, 'excepted category not in list' from excepted
where category not in (select value from {{ ref('class_category') }})
union all
select constraint_id, 'unknown fact ' || fact from facts
where fact not in ('principal', 'principal_nonzero', 'no_principal', 'rate', 'spread', 'reference_rate', 'shares', 'no_lien')
union all
select constraint_id, 'applies to no category' from k
where nullif(applies_family, '') is not null and nullif(applies_category, '') is not null
  and not exists (select 1 from {{ ref('class_category') }} c where c.family = k.applies_family and c.value = k.applies_category)
