-- Slice 6 S6 (2026-12-14; production FX02 and FX03 ported by owner ruling after S0, pipeline/column_validation.py:438-451): one row
-- per published position and field (fair_value, cost) whose filed unit is not US dollars and whose final value no rule or correction
-- decided. The unit is the unit of the fact the field was read from (int_field_read.unit, as filed in the instance). Not US dollars:
-- production's test (_is_usd_unit_sql, column_validation.py:189-208): the unit in upper case is not empty, not USD, and holds no USD
-- token between non-letters (iso4217:USD is dollars).
-- What the warehouse does with such a value today: a fund rule with selector unit_foreign and action reported_in_usd (wrappers) takes
-- the filed number as dollars; with no such rule the field is unresolved (reason no_rule) and so has no value. Decided, and so NOT
-- here: the final value (int_observation_field) has status class has_value or withdrawn (a rule, a correction or a withdrawal gave
-- it). scripts/slice6/q_s6_foreign_unit.sql counts the decided ones.
-- Group foreign_unit_no_rule (seed check_group). The rows behind int_foreign_unit_finding_draft. Reads the filing's units and the
-- warehouse's own final values only.
with published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, unit as (
    select r.accession, r.context_id, r.cik, r.report_date, r.field, r.unit, upper(trim(coalesce(r.unit, ''))) as tok
    from {{ ref('int_field_read') }} r
    semi join published p on p.accession = r.accession and p.context_id = r.context_id
    where r.field in ('fair_value', 'cost') and r.unit is not null
)

select
    u.accession
    , u.context_id
    , u.cik
    , u.report_date
    , u.field
    , 'foreign_unit_no_rule' as group_id
    , u.unit
    , o.status
    , o.reason
    , v.fair_value
    , u.field || ' unit ' || u.unit || ' ' || o.status || ' (' || coalesce(o.reason, '-') || ') | ' || u.accession || ' ' || u.context_id
        as example
from unit u
join {{ ref('int_observation_field') }} o on o.accession = u.accession and o.context_id = u.context_id and o.field = u.field
left join {{ ref('int_observation') }} v on v.accession = u.accession and v.context_id = u.context_id
where not (u.tok = '' or u.tok = 'USD' or regexp_matches(u.tok, '(^|[^A-Z])USD([^A-Z]|$)'))
  and o.status_class not in ('has_value', 'withdrawn')
