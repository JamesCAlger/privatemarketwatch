-- Slice 6 S4 (2026-12-14; spec 2.3 item 1, design note docs/s4_reasons_design.md B.2): the facts the reasons and the absent-rate
-- groups test, one row per published position (int_observation). Computed on every build from the warehouse's own tables only: the
-- observation table, the corrected tags, the page layer, the printed-rate read, the fund's reading rules and the pending owner rules.
-- Nothing here reads production's values, ids or files. It decides no value: int_unresolved_reason and int_absent_rate_group read it.
--
--   fair_value, cost, asset_category, nonaccrual_status, spread_value, interest_rate_value   from int_observation (published values)
--   is_loan            asset_category = LOAN
--   is_drawn           fair value above zero and cost zero or above (or no cost): an undrawn commitment lends nothing
--   t_spread           the spread tag in percent after corrections (value_normalised, else value_filed x 100; int_field_corrected)
--   pik_rate           the published PIK rate
--   population         spread_with_pik (t_spread > 0 and pik_rate > 0), pik_tag_only (no spread tag, pik_rate > 0), other
--   pending_rule_interest_rate, pending_rule_interest_rate_cash   the unsigned class rule keys (int_owner_rule_pending_detail) that
--                      would set this field, ';' joined; null where none
--   r2b_applied        the signed R2b rule set the published spread (int_observation_field spread rule_id R2b)
--   coupon_reading     the fund declares pik_only_is_coupon on the report date (stg_reading_rule)
--   placement_status, placed   int_page_position; placed = one_row (the position sits on exactly one printed row)
--   header_status      int_page_table header_status of the row's table
--   rate_column_present    the row's table has a column a rate_column rule (int_text_rate_rule) names
--   allin_column_present   the row's table has a ruled rate column that holds an all-in rate (column_holds all_in_rate)
--   rate_header_present    the row's table has a column whose header names a rate, spread, coupon, margin, interest, SOFR or LIBOR
--   allin_header_unruled   the row's table has a column no rate_column rule names whose header names an interest rate, coupon or all-in
--   rate_text, allin_text  the row's text in its ruled rate columns, and in its ruled all-in columns (int_text_cell), ' | ' joined
--   rate_cell_blank, allin_cell_blank   that text is null, or only 'N/A', dashes, '%' signs and separators
--   number_without_rule    a number in the row's rate cells has no reading rule (int_text_rate_read_cell status no_role_rule)
--   reference_rate, reference_rate_status, code_printed, printed_spread, printed_spread_status, all_in_rate_read, pik_spread_read
--                      what the printed-rate read holds (int_text_rate_read); printed_spread is the margin read on the page
-- The facts are what our own readers saw: a header the page layer misses makes "no rate column" hold wrongly (design note, limit).
with obs as (
    select
        accession, context_id, cik, report_date, fair_value, cost, asset_category, nonaccrual_status
        , spread as spread_value, interest_rate as interest_rate_value, pik_rate
    from {{ ref('int_observation') }}
)

, tag as (
    select accession, context_id, any_value(coalesce(value_normalised, value_filed * 100)) as t_spread
    from {{ ref('int_field_corrected') }}
    where field = 'spread'
    group by all
)

, pending as (
    select
        accession
        , context_id
        , string_agg(distinct rule_key, ';' order by rule_key) filter (where field = 'interest_rate') as pending_rule_interest_rate
        , string_agg(distinct rule_key, ';' order by rule_key) filter (where field = 'interest_rate_cash')
            as pending_rule_interest_rate_cash
    from {{ ref('int_owner_rule_pending_detail') }}
    group by all
)

, r2b as (
    select accession, context_id
    from {{ ref('int_observation_field') }}
    where field = 'spread' and rule_id = 'R2b' and status_class = 'has_value'
)

, coupon as (
    select cik, valid_from, valid_to from {{ ref('stg_reading_rule') }} where action = 'pik_only_is_coupon'
)

, coupon_pos as (
    select distinct o.accession, o.context_id
    from obs o
    join coupon g
        on g.cik = o.cik
        and (g.valid_from is null or g.valid_from <= o.report_date) and (g.valid_to is null or g.valid_to >= o.report_date)
)

, pp as (
    select accession, context_id, placement_status, table_index, row_index from {{ ref('int_page_position') }}
)

, tbl_hdr as (
    select accession, table_index, header_status from {{ ref('int_page_table') }}
)

, rc as (
    select distinct cik, table_signature, header_signature, column_holds
    from {{ ref('int_text_rate_rule') }}
    where action = 'rate_column'
)

, col as (
    select
        pc.accession
        , pc.table_index
        , rc.cik is not null as ruled
        , rc.column_holds
        , lower(coalesce(pc.header_text, '') || ' ' || coalesce(pc.sub_header_text, '')) as header
    from {{ ref('int_page_column') }} pc
    left join {{ ref('int_page_schedule') }} s on s.accession = pc.accession and s.table_index = pc.table_index
    left join rc on rc.cik = pc.cik and rc.table_signature = s.table_signature and rc.header_signature = pc.header_signature
)

, tbl_rate as (
    select
        accession
        , table_index
        , bool_or(ruled) as rate_column_present
        , bool_or(coalesce(column_holds = 'all_in_rate', false)) as allin_column_present
        , bool_or(regexp_matches(header, 'rate|spread|coupon|margin|interest|sofr|libor')) as rate_header_present
        , bool_or(not ruled and regexp_matches(header, 'interest rate|coupon|all-in|all in')) as allin_header_unruled
    from col
    group by all
)

, row_text as (
    select
        c.accession
        , c.row_index
        , string_agg(c.text, ' | ' order by c.col_start) as rate_text
        , string_agg(c.text, ' | ' order by c.col_start) filter (where rc.column_holds = 'all_in_rate') as allin_text
    from {{ ref('int_text_cell') }} c
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    group by all
)

, no_role as (
    select distinct accession, context_id from {{ ref('int_text_rate_read_cell') }} where status = 'no_role_rule'
)

, rate_read as (
    select
        accession, context_id, reference_rate, reference_rate_status, code_printed, spread as printed_spread
        , spread_status as printed_spread_status, all_in_rate as all_in_rate_read, pik_spread as pik_spread_read
    from {{ ref('int_text_rate_read') }}
)

select
    o.accession
    , o.context_id
    , o.cik
    , o.report_date
    , o.fair_value
    , o.cost
    , o.asset_category
    , o.nonaccrual_status
    , o.spread_value
    , o.interest_rate_value
    , coalesce(o.asset_category = 'LOAN', false) as is_loan
    , coalesce(o.fair_value > 0 and coalesce(o.cost, 0) >= 0, false) as is_drawn
    , tg.t_spread
    , o.pik_rate
    , case
        when tg.t_spread > 0 and o.pik_rate > 0 then 'spread_with_pik'
        when tg.t_spread is null and o.pik_rate > 0 then 'pik_tag_only'
        else 'other'
      end as population
    , pe.pending_rule_interest_rate
    , pe.pending_rule_interest_rate_cash
    , r2b.accession is not null as r2b_applied
    , cp.accession is not null as coupon_reading
    , coalesce(pp.placement_status, 'no_row') as placement_status
    , coalesce(pp.placement_status = 'one_row', false) as placed
    , th.header_status
    , coalesce(tr.rate_column_present, false) as rate_column_present
    , coalesce(tr.allin_column_present, false) as allin_column_present
    , coalesce(tr.rate_header_present, false) as rate_header_present
    , coalesce(tr.allin_header_unruled, false) as allin_header_unruled
    , rt.rate_text
    , rt.allin_text
    , rt.rate_text is null or regexp_full_match(trim(rt.rate_text), '(?i)[\s|%\-]*(n\s*/?\s*a\.?)?[\s|%\-]*') as rate_cell_blank
    , rt.allin_text is null or regexp_full_match(trim(rt.allin_text), '(?i)[\s|%\-]*(n\s*/?\s*a\.?)?[\s|%\-]*') as allin_cell_blank
    , nr.accession is not null as number_without_rule
    , rr.reference_rate
    , rr.reference_rate_status
    , coalesce(rr.code_printed, false) as code_printed
    , rr.printed_spread
    , rr.printed_spread_status
    , rr.all_in_rate_read
    , rr.pik_spread_read
from obs o
left join tag tg on tg.accession = o.accession and tg.context_id = o.context_id
left join pending pe on pe.accession = o.accession and pe.context_id = o.context_id
left join r2b on r2b.accession = o.accession and r2b.context_id = o.context_id
left join coupon_pos cp on cp.accession = o.accession and cp.context_id = o.context_id
left join pp on pp.accession = o.accession and pp.context_id = o.context_id
left join tbl_hdr th on th.accession = pp.accession and th.table_index = pp.table_index
left join tbl_rate tr on tr.accession = pp.accession and tr.table_index = pp.table_index
left join row_text rt on rt.accession = pp.accession and rt.row_index = pp.row_index
left join no_role nr on nr.accession = o.accession and nr.context_id = o.context_id
left join rate_read rr on rr.accession = o.accession and rr.context_id = o.context_id
