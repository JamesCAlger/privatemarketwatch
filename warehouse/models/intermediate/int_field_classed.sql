-- Text slice C task C9 (2026-11-29): the corrected value of every field of every position, with a class-dependent candidate change
-- (int_class_value_candidate) applied ONLY where its rule key is signed by the owner (seed class_value_rule_signed). One row per
-- (accession, context_id, field) of int_field_corrected.
--   value         the candidate's value_after where its rule is signed; else the corrected value (int_field_corrected.value)
--   value_before  the corrected value
--   rule          the candidate's rule key (null where the position and field have no candidate)
--   reason        candidate_signed, candidate_not_signed, or null (no candidate)
--   applied       true wherever the row has a candidate whose rule key is signed (whether or not the value changes; a candidate is a row only
--                 where it would change the value, so today the two coincide; comment corrected in the final fix wave, minor M10)
-- The sign-off seed is empty (2026-11-29), so applied is false on every row and value equals the corrected value everywhere (tests in
-- _text_class.yml). Nothing reads this model yet: when the owner signs a rule, the readers of int_field_corrected (cmp_amount, cmp_rate,
-- cmp_row_set; no mart reads this layer's values yet, slice 6) would have to read it instead. A rate set here carries no rate kind: a
-- consumer that takes a signed R2a or R3 interest_rate must take its kind as all_in.
with candidate as (
    select accession, context_id, field, rule, value_after
    from {{ ref('int_class_value_candidate') }}
)

, signed as (
    select distinct rule_key from {{ ref('class_value_rule_signed') }} where rule_key is not null
)

select
    f.accession
    , f.context_id
    , f.field
    , f.cik
    , f.report_date
    , case when s.rule_key is not null then c.value_after else f.value end as value
    , f.value as value_before
    , c.rule
    , case when c.rule is null then null when s.rule_key is not null then 'candidate_signed' else 'candidate_not_signed' end as reason
    , s.rule_key is not null as applied
from {{ ref('int_field_corrected') }} f
left join candidate c on c.accession = f.accession and c.context_id = f.context_id and c.field = f.field
left join signed s on s.rule_key = c.rule
