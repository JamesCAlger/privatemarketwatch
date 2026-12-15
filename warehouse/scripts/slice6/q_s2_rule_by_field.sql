-- Slice 6 S2 follow-up (2026-12-14, rule ids carried through): per field of int_observation_field, the distinct rule ids its values
-- name and the share of valued rows (value not empty) that name a rule or a correction. distinct_rule_ids counts single ids: a list
-- joined with ';' (footnote rules, the rules behind a filled industry) is split first; distinct_rule_texts counts the texts as stored.
-- Read-only.
with valued as (
    select field, source_model, rule_id, correction_id
    from int_observation_field
    where value is not null
)

, ids as (
    select field, unnest(string_split(rule_id, ';')) as one_rule_id
    from valued
    where rule_id is not null
)

, per_field as (
    select
        field
        , any_value(source_model) as source_model
        , count(*) as valued_rows
        , count(*) filter (where rule_id is not null) as with_rule
        , count(*) filter (where correction_id is not null) as with_correction
        , count(*) filter (where rule_id is not null or correction_id is not null) as with_rule_or_correction
        , count(distinct rule_id) as distinct_rule_texts
    from valued
    group by field
)

select
    p.field
    , p.source_model
    , p.valued_rows
    , p.with_rule
    , p.with_correction
    , p.with_rule_or_correction
    , round(100.0 * p.with_rule_or_correction / p.valued_rows, 3) as pct_named
    , (select count(distinct i.one_rule_id) from ids i where i.field = p.field) as distinct_rule_ids
    , p.distinct_rule_texts
from per_field p
order by p.source_model, p.field
