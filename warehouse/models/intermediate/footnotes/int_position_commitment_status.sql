-- Footnote statuses slice (2026-12-17; spec section 2): one row per published position (int_row_corrected is_published).
-- commitment_status is a category of the ROW, not a measure of the loan:
--   undrawn       nothing is drawn on this row
--   partly_drawn  the filing marks the row as partly unfunded and the row shows a drawn amount; the undrawn amount may be outside the row: in the fund's commitments table, or on a separate undrawn row of the same facility
--                 (inferred from a marker with cost and fair value above zero). A marker left on a loan that is now fully drawn also reads
--                 as partly_drawn.
--   unclear       marked as unfunded or partly unfunded; the filing does not show how much
--   null          no marker (status no_marker). NOT the same as fully drawn.
-- basis: macro commitment_status_basis. is_stated: the filing's words or heading say it; false where it is inferred or not shown.
-- Cost and fair value are the final ones (int_field_classed), as int_observation holds them.
-- The heading rule reads int_position_heading with var commitment_heading_pattern, NOT int_commitment_line: that is a check model, and
-- published data must not be built from a check model. The pattern is applied here and there; the var stays its one definition.
with position as (
    select accession, context_id, cik, report_date from {{ ref('int_row_corrected') }} where is_published
)

, amount as (
    select accession, context_id
        , max(value) filter (where field = 'cost') as cost
        , max(value) filter (where field = 'fair_value') as fair_value
    from {{ ref('int_field_classed') }}
    where field in ('cost', 'fair_value')
    group by 1, 2
)

, marker as (
    select accession, context_id
        , bool_or(status_code = 'undrawn') as says_undrawn
        , array_to_string(list_sort(list_distinct(flatten(list(rule_ids)))), ';') as rule_id
        , case when bool_and(grade = 'checked') then 'checked' else 'untested' end as grade
    from {{ ref('int_position_status') }}
    where status_code in ('undrawn', 'unfunded')
    group by 1, 2
)

, heading as (
    select distinct accession, context_id from {{ ref('int_position_heading') }}
    where regexp_matches(lower(text), '{{ var("commitment_heading_pattern") }}')
)

, joined as (
    select
        p.accession, p.context_id, p.cik, p.report_date
        , a.cost, a.fair_value
        , coalesce(m.says_undrawn, false) as says_undrawn
        , m.context_id is not null as is_marked
        , h.context_id is not null as under_heading
        , m.rule_id as marker_rule_id
        , m.grade as marker_grade
    from position p
    left join amount a on a.accession = p.accession and a.context_id = p.context_id
    left join marker m on m.accession = p.accession and m.context_id = p.context_id
    left join heading h on h.accession = p.accession and h.context_id = p.context_id
)

, based as (
    select *, {{ commitment_status_basis('says_undrawn', 'under_heading', 'is_marked', 'cost', 'fair_value') }} as basis
    from joined
)

select
    accession
    , context_id
    , cik
    , report_date
    , {{ commitment_status_value('basis') }} as commitment_status
    , coalesce({{ commitment_status_value('basis') }}, 'no_marker') as status
    , basis
    , basis in ('note_says_undrawn', 'commitment_heading') as is_stated
    , case when basis = 'commitment_heading' then 'gd_commitment_heading' when basis is not null then marker_rule_id end as rule_id
    , case when basis = 'commitment_heading' then 'untested' when basis is not null then marker_grade end as grade
from based
