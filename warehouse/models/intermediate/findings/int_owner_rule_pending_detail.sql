-- Slice 6 S10a, the part with rows behind it (2026-12-14; plan S10a "Findings"): the published values an UNSIGNED class rule would
-- change. One row per (accession, context_id, field, rule_key): every candidate of int_class_value_candidate whose rule key is not in
-- class_value_rule_signed. The rows behind int_owner_rule_pending_finding. A row leaves when its key is signed (the rule then applies
-- in int_field_classed) or when the candidate stops matching.
--
--   rule_key, field, effect, value_before, value_after, class_basis, category   as the candidate holds them
--   rule_definition    md5 of the key's rows of seed class_value_rule (field, effect, family, category, except, condition, precedence,
--                      basis), so a change of what the rule does is seen by the ledger; the prose columns are left out
--   fair_value         the position's published fair value (int_observation), for the finding's size
-- Today the keys are R1a to R1d, R1d_unsure_basis and R4 (principal: the value has a value today, the rule would empty it; these are
-- not unresolved values) and R2a_unsure_basis, R3a, R3b (interest_rate and its cash leg: unresolved today, reason text_not_read). The
-- rate rows are ALSO assigned reason owner_rule_pending (rank 10) in int_unresolved_reason; that reason is not in the ledger as an
-- unresolved-value finding (seed unresolved_reason, in_ledger false): this model carries those rows, so no position is counted twice.
-- Reads the candidates, the two class rule seeds and int_observation: no production file, value or id.
with signed as (
    select rule_key from {{ ref('class_value_rule_signed') }} where rule_key is not null
)

, definition as (
    select
        rule_key
        , md5(string_agg(
            concat_ws('|', field, effect, coalesce(applies_family, ''), coalesce(applies_category, ''), coalesce(except_category, '')
                      , condition, cast(precedence as varchar), basis)
            , ';' order by field, effect)) as rule_definition
    from {{ ref('class_value_rule') }}
    group by rule_key
)

, candidate as (
    select c.*
    from {{ ref('int_class_value_candidate') }} c
    anti join signed s on s.rule_key = c.rule
)

select
    c.accession
    , c.context_id
    , c.cik
    , c.report_date
    , c.rule as rule_key
    , c.field
    , c.effect
    , c.value_before
    , c.value_after
    , c.class_basis
    , c.category
    , d.rule_definition
    , o.fair_value
from candidate c
join {{ ref('int_observation') }} o on o.accession = c.accession and o.context_id = c.context_id
left join definition d on d.rule_key = c.rule
