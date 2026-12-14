-- Text slice C task C9 (2026-11-29): the corrected value of every field of every position, with a class-dependent candidate change
-- (int_class_value_candidate) applied ONLY where its rule key is signed by the owner (seed class_value_rule_signed). One row per
-- (accession, context_id, field) of int_field_corrected.
--   value         the candidate's value_after where its rule is signed; else the corrected value (int_field_corrected.value)
--   value_before  the corrected value
--   rule          the candidate's rule key (null where the position and field have no candidate)
--   reason        candidate_signed, candidate_not_signed, or null (no candidate)
--   applied       true wherever the row has a candidate whose rule key is signed (whether or not the value changes; a candidate is a row only
--                 where it would change the value, so today the two coincide; comment corrected in the final fix wave, minor M10)
-- Sign-off: the seed was empty on 2026-11-29. On 2026-12-14 the owner signed R2a and R2b (docs/HANDOFF.md), so value differs from the
-- corrected value on those rows. Read by int_observation_field (slice 6 S2), the warehouse's own observation table. The comparison
-- models (cmp_amount, cmp_rate, cmp_row_set) still read int_field_corrected, so they do not see a signed rule's value. A rate set here carries no rate kind: a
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
