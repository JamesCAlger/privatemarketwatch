-- Slice 6 S6 (2026-12-14; plan S6, check "fair value over 10 times cost", and production's X06 ported by owner ruling after S0): one
-- row per published position and group, on the final values (int_observation).
--   fair_value_over_cost             cost above 0 and fair value above var check_value_ratio times cost
--   principal_usd_over_fair_value    production X06 (pipeline/column_validation.py:414-427): fair value above 0 and principal in
--                                    dollars above var check_value_ratio times fair value, and NOT an unfunded line: production's
--                                    exemption (_unfunded_position_sql, column_validation.py:211-225) reads the issuer, the instrument
--                                    text and the investment identifier for the words of var check_unfunded_words; here the issuer and
--                                    instrument text of int_observation and the identifier label (int_label.label, the member name of
--                                    the investment identifier axis), lower case. Rows WITHOUT the unfunded-commitment footnote status.
--   principal_usd_over_fair_value_unfunded_status
--                                    the same condition on a position that carries the unfunded-commitment footnote status
--                                    (int_position_status, status_code unfunded). Owner checkpoint 2 (2026-12-15): X06 is split in two
--                                    by that status; this group is disposable, the other fix-only (seed check_group).
-- unfunded_text: true where the text names an unfunded line (kept on the fair_value_over_cost rows for reading; it excuses only X06).
-- unfunded_status: true where the position carries the unfunded-commitment footnote status. THE STATUS IS UNCHECKED: slice F reads it
-- with no check and does not publish it. Here it only SORTS the X06 rows into two groups; it excuses none: every row stays in this
-- detail and in a finding. It does not touch the fair_value_over_cost group.
-- The rows behind int_value_ratio_finding. Reads the warehouse's own final values, the filing's labels and the footnote statuses only.
{% set ratio = var('check_value_ratio') %}
with o as (
    select o.accession, o.context_id, o.cik, o.report_date, o.fair_value, o.cost, o.principal_amount_usd, o.issuer, o.instrument_text
        , lower(coalesce(o.issuer, '') || ' ' || coalesce(o.instrument_text, '') || ' ' || coalesce(l.label, '')) as text
    from {{ ref('int_observation') }} o
    left join {{ ref('int_label') }} l on l.accession = o.accession and l.context_id = o.context_id
)

, unfunded as (
    select distinct accession, context_id
    from {{ ref('int_position_status') }}
    where status_code = 'unfunded'
)

, marked as (
    select o.*
        , list_bool_or(list_transform({{ var('check_unfunded_words') }}::varchar[], w -> contains(o.text, w))) as unfunded_text
        , u.accession is not null as unfunded_status
    from o
    left join unfunded u on u.accession = o.accession and u.context_id = o.context_id
)

, flagged as (
    select m.*, g.group_id
    from marked m
    cross join lateral (values
        ('fair_value_over_cost', m.cost > 0 and m.fair_value > {{ ratio }} * m.cost),
        (case when m.unfunded_status then 'principal_usd_over_fair_value_unfunded_status' else 'principal_usd_over_fair_value' end,
            m.fair_value > 0 and m.principal_amount_usd > {{ ratio }} * m.fair_value and not m.unfunded_text)
    ) g(group_id, holds)
    where coalesce(g.holds, false)
)

select
    accession
    , context_id
    , cik
    , report_date
    , group_id
    , fair_value
    , cost
    , principal_amount_usd
    , unfunded_text
    , unfunded_status
    , case group_id when 'fair_value_over_cost' then fair_value / cost else principal_amount_usd / fair_value end as ratio
    , 'fair value ' || cast(fair_value as varchar) || ' cost ' || coalesce(cast(cost as varchar), '-') || ' principal usd '
      || coalesce(cast(principal_amount_usd as varchar), '-') || ' | ' || coalesce(issuer, '') || ' | ' || coalesce(instrument_text, '')
      || ' | ' || accession || ' ' || context_id as example
from flagged
