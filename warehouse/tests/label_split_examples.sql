-- Text slice L task L2: a label_split rule is well formed after loading. Per rule: every listed example agrees with
-- the pattern as DuckDB reads it (the loader checks Python re; RE2 is the engine that runs), a must-match example has
-- its first part non-empty (DuckDB reads the named groups), the rule has examples on both sides and a valid_from, and
-- no two rules of one fund and format overlap in time (an open end is unbounded). Ceiling 0.
with r as (
    select rule_id, cik, valid_from, valid_to, json_extract_string(parameter, '$.pattern') as pattern
        , json_extract_string(parameter, '$.format') as fmt
    from {{ ref('stg_reading_rule') }} where action = 'label_split'
)
select r.rule_id, r.cik, e.label, 'pattern disagrees with the example' as problem
from {{ ref('stg_rule_label_example') }} e join r on r.rule_id = e.rule_id
where regexp_full_match(e.label, r.pattern) is distinct from e.expected_match
union all
select r.rule_id, r.cik, e.label, 'first part empty in DuckDB'
from {{ ref('stg_rule_label_example') }} e join r on r.rule_id = e.rule_id
where e.expected_match and coalesce(nullif(trim(regexp_extract(e.label, r.pattern, 1)), ''), '') = ''
union all
select r.rule_id, r.cik, null, 'no example on one side'
from r where not exists (select 1 from {{ ref('stg_rule_label_example') }} e where e.rule_id = r.rule_id and e.expected_match)
   or not exists (select 1 from {{ ref('stg_rule_label_example') }} e where e.rule_id = r.rule_id and not e.expected_match)
union all
select r.rule_id, r.cik, null, 'no valid_from' from r where r.valid_from is null
union all
select a.rule_id, a.cik, null, 'overlaps ' || b.rule_id
from r a join r b on b.cik = a.cik and b.fmt = a.fmt and a.rule_id < b.rule_id
    and coalesce(a.valid_from, date '0001-01-01') <= coalesce(b.valid_to, date '9999-12-31')
    and coalesce(b.valid_from, date '0001-01-01') <= coalesce(a.valid_to, date '9999-12-31')
