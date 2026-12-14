-- Slice 6 S4 design, part C: the groups of q_s4_c_rate_groups.sql (same facts and order; keep the two in step), shown
-- per fund, group and printed shape of the row's rate text (numbers as #), with counts and one example (latest date).
-- missing. Out of scope: equity, fund, cash, other classes; loans with fair value at or below zero or a negative
-- cost (undrawn commitments). Facts:
--   allin_col      the row's table has a column a rate_column rule says holds an all-in rate (column_holds all_in_rate)
--   rate_col       the row's table has any ruled rate column
--   rate_hdr       the row's table has a column whose header names a rate, spread, coupon, margin or interest
--   allin_text     the row's text in its all-in column(s); blank = no cell, or only N/A, dashes, '%'
--   rate_text      the row's text in all its ruled rate columns
-- Groups, first that holds:
--   C1 all-in printed and read          int_text_rate_read.all_in_rate not null (the read holds it; the field is empty)
--   C1b all-in printed, not read        allin_text not blank, read holds no all-in
--   C2a spread, all-in column blank     spread has a value; the table has an all-in column; this row's cell is blank
--   C2b spread, no all-in column        spread has a value; no all-in column in the table (ruled or by header)
--   C2c spread, all-in header not ruled spread has a value; no ruled all-in column, a header names an interest rate/coupon
--   C3a no spread, nothing printed      no spread value; a ruled rate column; all its cells on the row blank
--   C3b no spread, something printed    no spread value; text in the rate columns (what is it: see q_s4_c_rate_examples)
--   C3c no spread, no rate column       no spread value; no ruled rate column in the table
--   C4 spread unresolved                 the spread is itself unresolved (part B covers it)
--   C9 not placed                       the position is not on one printed row
-- Per fund and group: positions, latest-date positions and fair value (each fund's own latest date). Read-only.
with o as (
    select o.accession, o.context_id, o.cik, o.report_date, o.fair_value, o.spread, s.status_class as spread_class
    from main.int_observation o
    join main.int_observation_field f
        on f.accession = o.accession and f.context_id = o.context_id and f.field = 'interest_rate'
    join main.int_observation_field s
        on s.accession = o.accession and s.context_id = o.context_id and s.field = 'spread'
    where f.status_class = 'absent' and o.asset_category = 'LOAN' and o.fair_value > 0 and coalesce(o.cost, 0) >= 0
), pp as (
    select accession, context_id, placement_status, table_index, row_index from main.int_page_position
), rc as (
    select distinct cik, table_signature, header_signature, column_holds from main.int_text_rate_rule where action = 'rate_column'
), tbl as (
    select pc.accession, pc.table_index
         , bool_or(rc.column_holds = 'all_in_rate') as allin_col
         , bool_or(rc.cik is not null) as rate_col
         , bool_or(rc.cik is null and regexp_matches(lower(coalesce(pc.header_text, '') || ' ' || coalesce(pc.sub_header_text, '')),
                   'interest rate|coupon|all-in|all in')) as allin_hdr_unruled
         , bool_or(regexp_matches(lower(coalesce(pc.header_text, '') || ' ' || coalesce(pc.sub_header_text, '')),
                   'rate|spread|coupon|margin|interest|sofr|libor')) as rate_hdr
    from main.int_page_column pc
    left join main.int_page_schedule s on s.accession = pc.accession and s.table_index = pc.table_index
    left join rc on rc.cik = pc.cik and rc.table_signature = s.table_signature and rc.header_signature = pc.header_signature
    group by all
), rowtext as (
    select c.accession, c.row_index
         , string_agg(c.text, ' | ' order by c.col_start) as rate_text
         , string_agg(c.text, ' | ' order by c.col_start) filter (where rc.column_holds = 'all_in_rate') as allin_text
    from main.int_text_cell c
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    group by all
), last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
), x as (
    select o.*, l.last_date
         , coalesce(pp.placement_status, 'no_row') as placement
         , coalesce(t.allin_col, false) as allin_col, coalesce(t.rate_col, false) as rate_col
         , coalesce(t.allin_hdr_unruled, false) as allin_hdr_unruled, coalesce(t.rate_hdr, false) as rate_hdr
         , rt.rate_text, rt.allin_text, r.all_in_rate
         , rt.allin_text is null or regexp_full_match(trim(rt.allin_text), '(?i)[\s|%\-]*(n\s*/?\s*a\.?)?[\s|%\-]*') as allin_blank
         , rt.rate_text is null or regexp_full_match(trim(rt.rate_text), '(?i)[\s|%\-]*(n\s*/?\s*a\.?)?[\s|%\-]*') as rate_blank
    from o
    join last l on l.cik = o.cik
    left join pp on pp.accession = o.accession and pp.context_id = o.context_id
    left join tbl t on t.accession = pp.accession and t.table_index = pp.table_index
    left join rowtext rt on rt.accession = pp.accession and rt.row_index = pp.row_index
    left join main.int_text_rate_read r on r.accession = o.accession and r.context_id = o.context_id
), g as (
    select *
         , case
             when all_in_rate is not null then 'C1 all-in printed and read'
             when placement <> 'one_row' then 'C9 not placed'
             when not allin_blank then 'C1b all-in printed, not read'
             when spread_class = 'unresolved' then 'C4 spread unresolved (part B)'
             when spread is not null and allin_col then 'C2a spread, all-in column blank'
             when spread is not null and allin_hdr_unruled then 'C2c spread, all-in header not ruled'
             when spread is not null then 'C2b spread, no all-in column'
             when rate_col and rate_blank then 'C3a no spread, nothing printed'
             when rate_col then 'C3b no spread, something printed'
             else 'C3c no spread, no rate column' end as grp
    from x
)
, ex as (
    select g.*, ob.issuer, ob.instrument_text
         , regexp_replace(coalesce(g.rate_text, '(none)'), '[0-9]+(\.[0-9]+)?', '#', 'g') as shape
    from g join main.int_observation ob using (accession, context_id)
)
select cik, grp, shape, count(*) as positions
     , count(*) filter (where report_date = last_date) as latest_positions
     , arg_max(report_date || ' | ' || coalesce(issuer, '') || ' | ' || coalesce(instrument_text, ''), report_date || context_id) as ex_label
     , arg_max(coalesce(rate_text, '(none)'), report_date || context_id) as ex_rate_text
     , arg_max(coalesce(round(spread, 4)::varchar, '-'), report_date || context_id) as ex_spread
from ex
group by cik, grp, shape
qualify row_number() over (partition by cik, grp order by count(*) desc) <= 4
order by 1, 2, positions desc
