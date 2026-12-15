-- Slice 6 S6 (2026-12-14; plan S6, check "printed number against tagged number"; owner ruling "page against tag"): one row per
-- published position and read field where a printed-rate read and the tag disagree, the published value is not the page number, and
-- neither S6a nor a correction settled the pair. Two bases (group_id):
--   accepted_read  int_text_rate_read (the accepted rules) status differs_from_tag or printed_wins_over_tag, per read field
--                  (spread_cash against the spread tag, pik_spread and pik_rate against the PIK tag, all_in_rate against the all-in tag);
--                  the page number is the read cell value of that field (int_text_rate_read_cell, status read).
--   proposed_read  int_text_check_number_tag verdict differs (the proposed rules of text slice R phase 2, never accepted), on a position
--                  and published field the accepted read does not already list.
-- field: the published field the read field maps to (spread_cash -> spread; pik_spread, pik_rate -> pik_rate; all_in_rate,
-- fixed_rate -> interest_rate; cash_rate -> interest_rate_cash). Settled, and so not here: the published value (int_observation_field)
-- is within var text_number_tolerance of the page number (a correction set it, or S6a applied the page).
-- tag_value, page_value (page_value_2 where two cells disagree), cell_text, header_text (the cell's column), published_value,
-- published_status, read_field. Reads the warehouse's own reads of the filing and its final values only.
{% set tol = var('text_number_tolerance') %}
with published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, acc as (
    select r.accession, r.context_id, r.cik, r.report_date, x.read_field, x.status, x.tag
    from {{ ref('int_text_rate_read') }} r
    semi join published p on p.accession = r.accession and p.context_id = r.context_id
    cross join lateral (values
        ('spread_cash', r.spread_cash_status, r.spread_tag),
        ('pik_spread', r.pik_spread_status, r.pik_rate_tag),
        ('all_in_rate', r.all_in_rate_status, r.all_in_rate_tag),
        ('pik_rate', r.pik_rate_status, r.pik_rate_tag)) x(read_field, status, tag)
    where x.status in ('differs_from_tag', 'printed_wins_over_tag')
)

, acc_cell as (
    select a.accession, a.context_id, a.read_field
        , min(c.value) as page_min, max(c.value) as page_max
        , string_agg(distinct c.cell_text, ' || ') as cell_text
        , min(c.unit_key) as unit_key
    from acc a
    join {{ ref('int_text_rate_read_cell') }} c on c.accession = a.accession and c.context_id = a.context_id and c.status = 'read'
        and (c.field = a.read_field
             or (a.read_field = 'all_in_rate' and (c.field = 'fixed_rate' or (c.field = 'pik_rate' and c.whole_coupon)))
             or (a.read_field = 'pik_spread' and c.field = 'pik_rate' and c.pik_margin is not null))
    group by all
)

, accepted as (
    select 'accepted_read' as group_id, a.accession, a.context_id, a.cik, a.report_date, a.read_field, a.tag
        , c.page_min, c.page_max, c.cell_text, c.unit_key
    from acc a
    left join acc_cell c on c.accession = a.accession and c.context_id = a.context_id and c.read_field = a.read_field
)

, proposed as (
    select 'proposed_read' as group_id, t.accession, t.context_id, t.cik, t.report_date, t.field as read_field, t.tag_value as tag
        , t.value as page_min, t.value as page_max, t.cell_text, t.unit_key
    from {{ ref('int_text_check_number_tag') }} t
    semi join published p on p.accession = t.accession and p.context_id = t.context_id
    where t.verdict = 'differs'
)

, mapped as (
    select d.*
        , case d.read_field when 'spread_cash' then 'spread' when 'spread' then 'spread' when 'pik_spread' then 'pik_rate'
                            when 'pik_rate' then 'pik_rate' when 'cash_rate' then 'interest_rate_cash' else 'interest_rate' end as field
    from (select * from accepted union all select * from proposed) d
)

, pairs as (
    -- a proposed pair on a position and published field the accepted read already lists is that pair, not a second one
    select m.*
    from mapped m
    where m.group_id = 'accepted_read'
       or not exists (select 1 from mapped a where a.group_id = 'accepted_read' and a.accession = m.accession
                      and a.context_id = m.context_id and a.field = m.field)
)

, obs as (
    select accession, context_id, field, value_num, status
    from {{ ref('int_observation_field') }}
    where field in ('spread', 'pik_rate', 'interest_rate', 'interest_rate_cash')
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , p.field
    , p.group_id
    , p.read_field
    , p.tag as tag_value
    , p.page_min as page_value
    , case when p.page_max - p.page_min > {{ tol }} then p.page_max end as page_value_2
    , p.cell_text
    , u.header_text
    , o.value_num as published_value
    , o.status as published_status
    , f.fair_value
    , p.field || ' tag ' || coalesce(cast(round(p.tag, 4) as varchar), '-') || ' page ' || coalesce(cast(round(p.page_min, 4) as varchar), '-')
      || ' "' || coalesce(p.cell_text, '') || '" | ' || p.accession || ' ' || p.context_id as example
from pairs p
left join obs o on o.accession = p.accession and o.context_id = p.context_id and o.field = p.field
left join {{ ref('int_text_column_unit') }} u on u.unit_key = p.unit_key
left join {{ ref('int_observation') }} f on f.accession = p.accession and f.context_id = p.context_id
where not coalesce(abs(o.value_num - p.page_min) <= {{ tol }}, false)
