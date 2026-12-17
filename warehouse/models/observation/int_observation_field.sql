-- Slice 6 S2 (2026-12-14; spec 2.1, plan S2): every published value in one shape. One row per published position (int_row_corrected
-- is_published) and field of macro observation_fields: a complete grid, a position with no row in a field's source model gets a row
-- with status no_source_row and no value.
--
-- A union, with no logic of its own: each source's final value, status, reason, rule id, correction id and grade, as the source holds
-- them. Where a source has no such column the column is null here (no grade on the amounts and rates, no status, rule or grade on the
-- class). Rule ids carried through (owner ruling 2026-12-14): every source now names the rule of its value where one gave it; a
-- value with no rule is pinned in var observation_value_without_rule_pin with the reason. What is taken from where:
--   int_field_classed (fields of int_field_corrected)  value = int_field_classed.value (owner-signed class rules applied, R2a and R2b
--                       today; and, slice 6 S4a, the spread reading rules); status, reason, rule_id, correction_id, value_date from
--                       int_field_corrected on the same key. Where int_field_classed.applied: rule_id int_field_classed.rule (the
--                       class rule key or the fund's reading rule id), correction_id null, status normalised (absent where the rule
--                       empties the field: the spread of a PIK-only coupon row with no printed reference rate; the all-in rate and cash
--                       leg of an R2b row with no printed all-in rate, slice 6 2026-12-15). The reason is
--                       int_field_classed.published_reason where it holds one (candidate_signed, printed_total, pik_only_no_margin, or
--                       the spread total rule's reason for a spread it leaves unresolved), else int_field_corrected's.
--   interest_rate_kind  int_field_corrected.rate_kind of the interest_rate row; 'all_in' where a rule of int_field_classed applied
--                       to that row (int_field_classed header: a consumer taking a signed R2a or R3 interest_rate takes its kind as
--                       all_in; slice 6 S6a: the page-over-tag rule sets an all-in rate). No value where the rule that applied left
--                       the rate empty (slice 6, 2026-12-15: int_rate_margin_reading_absent, status absent). Status, reason, rule id
--                       as the interest_rate row here.
--   principal_amount_currency, cost_currency, principal_fx_rate  int_field_corrected.currency of the principal_amount and cost rows and
--                       fx_rate of the principal_amount_usd row, with that row's status, reason, rule and correction. No other field
--                       of a published row holds a currency or a rate (test int_observation_field_sources_covered).
--   maturity_precision  int_maturity_precision.precision; reason = its source (correction, printed_page, tag); rule_id and correction_id
--                       of the maturity_date row it is decided from.
--   issuer, instrument_text  int_name_corrected: value, status, reason, correction_id, grade = value_grade; rule_id = the rule of the
--                       published value: rule_id_read where status is read or no_page_row; page_rule_id or label_rule_id where status
--                       is page_row_after_corrections and the reason says the page or the label gave it; null where a correction set it.
--   the six class fields  int_class_corrected: value ('(empty)' kept as the source writes it), reason, correction_id, rule_id (the
--                       class_rollup rule of the value; null where a correction states it).
--   industry_text, industry_filled  int_industry_corrected: value, status, reason = not_industry_kind, grade; rule_id =
--                       industry_rule_id or industry_filled_rule_id (a fill names the rules of the copied text); correction_id only where
--                       the correction states the value (outcome applied or reproduced), not where it is held or absent.
--                       Slice 6 S5 (2026-12-15, owner ruling 2026-12-14): industry_filled on a row under a non-industry heading
--                       (status not_industry or label_not_industry) whose value was borrowed from the same issuer (industry_fill_source
--                       issuer_same_filing or issuer_other_filing) has status filled_from_issuer (has_value); industry_text keeps the
--                       heading's status. A row under a heading whose kind may not be filled has no industry_filled; its reason
--                       (not_industry_kind) names the bucket (seed industry_heading_kind_fill). A fill on a row with no heading at the
--                       level keeps status no_heading_at_level (not ruled; docs/s5_industry_fill_built.md).
--   gics_sector, gics_industry_group, gics_sub_industry  int_industry_gics: text_gics_*, status gics_status, rule_id, grade.
--   nonaccrual_status   int_position_nonaccrual: value and status = nonaccrual_status (its closed list), reason = unknown_reason or
--                       accruing_basis, grade, rule_id (the footnote rules joined with ';'; the named default gd_nonaccrual_accruing
--                       for accruing; null for unknown).
--   non_qualifying      int_position_status status_code non_qualifying (seed footnote_status is_published): value 'true', rule_id the
--                       rule ids joined with ';', grade. Only the published statuses are carried.
--   commitment_status   int_position_commitment_status (footnote statuses slice, 2026-12-17): value undrawn, partly_drawn or unclear, null
--                       for no marker; status = its status (no_marker where null), reason = basis, rule_id, grade. Blank is not fully drawn.
-- status_class        the seed observation_status class of the source's status: has_value, absent, unresolved, withdrawn. A source
--                       with no status column (status null): has_value where a value is present, else absent.
-- value is the text form of the value as the source holds it (a number or date cast to text); value_num the number; value_date the date.
-- Nothing here reads production's values, ids or files (pytest test_text_models_no_production.py).
-- (Join filters sit in CTEs, not in a join's ON clause.)
{%- set fields = observation_fields() %}

with position as (
    select accession, context_id, cik, report_date from {{ ref('int_row_corrected') }} where is_published
)

, field_list as (
    select * from (values
    {%- for f in fields %}
        ('{{ f.field }}', '{{ f.source_model }}', {{ loop.index }}){{ ',' if not loop.last }}
    {%- endfor %}
    ) t(field, source_model, field_order)
)

, corrected as (
    select f.*
    from {{ ref('int_field_corrected') }} f
    semi join position p on p.accession = f.accession and p.context_id = f.context_id
)

, classed as (
    select c.accession, c.context_id, c.field, c.value, c.rule, c.published_reason, c.applied
    from {{ ref('int_field_classed') }} c
    semi join position p on p.accession = c.accession and p.context_id = c.context_id
)

, value_field as (
    select
        f.accession
        , f.context_id
        , f.field
        , c.value as value_num
        , f.value_date
        , case when c.applied and c.value is null then 'absent' when c.applied then 'normalised' else f.status end as status
        , coalesce(c.published_reason, f.reason) as reason
        , case when c.applied then c.rule else f.rule_id end as rule_id
        , case when c.applied then null else f.correction_id end as correction_id
        , c.applied
        , f.rate_kind
        , f.currency
        , f.fx_rate
    from corrected f
    join classed c on c.accession = f.accession and c.context_id = f.context_id and c.field = f.field
)

, source_row as (
    select
        accession, context_id, field
        , case when field = 'maturity_date' then cast(value_date as varchar) else cast(value_num as varchar) end as value
        , value_num, value_date, status, reason, rule_id, correction_id, null::varchar as grade
    from value_field
    union all
    select
        accession, context_id, 'interest_rate_kind'
        -- owner ruling 2026-12-14: the placeholder text 'unresolved' is not a value; the row's status says why none is held
        -- slice 6, 2026-12-15: a rule that empties the rate (int_rate_margin_reading_absent) gives the kind no value either
        , case when applied and value_num is not null then 'all_in' when applied then null else nullif(rate_kind, 'unresolved') end
        , null::double, null::date, status, reason, rule_id, correction_id, null::varchar
    from value_field
    where field = 'interest_rate'
    union all
    select
        accession, context_id, field || '_currency', currency, null::double, null::date, status, reason, rule_id, correction_id
        , null::varchar
    from value_field
    where field in ('principal_amount', 'cost')
    union all
    select
        accession, context_id, 'principal_fx_rate', cast(fx_rate as varchar), fx_rate, null::date, status, reason, rule_id
        , correction_id, null::varchar
    from value_field
    where field = 'principal_amount_usd'
    union all
    select
        accession, context_id, 'maturity_precision', precision, null::double, null::date, null::varchar, source, rule_id
        , correction_id, null::varchar
    from {{ ref('int_maturity_precision') }}
    union all
    select
        accession, context_id, field, value, null::double, null::date, status, reason
        , case
            when status in ('read', 'no_page_row') then rule_id_read
            when status = 'page_row_after_corrections' and reason = 'after_corrections_page' then page_rule_id
            when status = 'page_row_after_corrections' and reason = 'after_corrections_label_read' then label_rule_id
          end
        , correction_id, value_grade
    from {{ ref('int_name_corrected') }}
    union all
    select
        accession, context_id, field, value, null::double, null::date, null::varchar, reason, rule_id, correction_id
        , null::varchar
    from {{ ref('int_class_corrected') }}
    union all
    select
        i.accession, i.context_id, t.field, case t.field when 'industry_text' then i.industry_text else i.industry_filled end
        , null::double, null::date
        -- slice 6 S5 (owner ruling 2026-12-14): a value borrowed from the same issuer under a heading that is not an industry reads as
        -- a fill, not as not_industry; industry_text keeps the heading's status
        , case
            when t.field = 'industry_filled' and i.industry_fill_source in ('issuer_same_filing', 'issuer_other_filing')
                 and i.status in ('not_industry', 'label_not_industry') then 'filled_from_issuer'
            else i.status
          end
        , i.not_industry_kind
        , case t.field when 'industry_text' then i.industry_rule_id else i.industry_filled_rule_id end
        , case when i.correction_outcome in ('applied', 'reproduced') then i.correction_id end, i.grade
    from {{ ref('int_industry_corrected') }} i
    cross join (values ('industry_text'), ('industry_filled')) t(field)
    union all
    select
        g.accession, g.context_id, t.field
        , case t.field
            when 'gics_sector' then g.text_gics_sector
            when 'gics_industry_group' then g.text_gics_industry_group
            else g.text_gics_sub_industry
          end
        , null::double, null::date, g.gics_status, null::varchar, g.rule_id, null::varchar, g.grade
    from {{ ref('int_industry_gics') }} g
    cross join (values ('gics_sector'), ('gics_industry_group'), ('gics_sub_industry')) t(field)
    union all
    select
        -- owner ruling 2026-12-14: 'unknown' is a status, not a value
        accession, context_id, 'nonaccrual_status', nullif(nonaccrual_status, 'unknown'), null::double, null::date, nonaccrual_status
        , coalesce(unknown_reason, accruing_basis), rule_id, null::varchar, grade
    from {{ ref('int_position_nonaccrual') }}
    union all
    select
        accession, context_id, status_code, 'true', null::double, null::date, null::varchar, null::varchar
        , array_to_string(list_sort(rule_ids), ';'), null::varchar, grade
    from {{ ref('int_position_status') }}
    where status_code = 'non_qualifying'
    union all
    select
        accession, context_id, 'commitment_status', commitment_status, null::double, null::date, status, basis, rule_id
        , null::varchar, grade
    from {{ ref('int_position_commitment_status') }}
)

, status_class as (
    select source_model, status, status_class from {{ ref('observation_status') }}
)

, status_class_no_row as (
    select source_model, status_class from status_class where status = 'no_source_row'
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , fl.field
    , s.value
    , s.value_num
    , s.value_date
    , case when s.field is null then 'no_source_row' else s.status end as status
    , s.reason
    , s.rule_id
    , s.correction_id
    , s.grade
    , fl.source_model
    , case
        when s.field is null then sc_none.status_class
        when s.status is null and s.value is null then 'absent'
        when s.status is null then 'has_value'
        else sc.status_class
      end as status_class
from position p
cross join field_list fl
left join source_row s on s.accession = p.accession and s.context_id = p.context_id and s.field = fl.field
left join status_class sc on sc.source_model = fl.source_model and sc.status = s.status
left join status_class_no_row sc_none on sc_none.source_model = fl.source_model
