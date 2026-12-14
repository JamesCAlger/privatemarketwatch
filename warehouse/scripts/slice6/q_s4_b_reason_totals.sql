-- Slice 6 S4 design, part B: totals per proposed reason over ALL unresolved values of int_observation_field. Rate
-- fields take the reason of q_s4_b_reasons.sql (same facts and order; keep the two in step); every other field keeps
-- the reason its source gives. Per reason: values, distinct positions, positions per fund, latest-date positions and
-- fair value (each fund's own latest date, counted once per position).
--   pop            spread_with_pik (spread > 0 and PIK > 0, corrected values), pik_tag_only (no spread, PIK > 0), other
--   cand           an unsigned class value candidate (int_class_value_candidate, key not in class_value_rule_signed) on
--                  the same position and field
--   r2b            the signed R2b rule set the spread (int_field_classed applied, rule R2b)
--   coupon         the fund declares pik_only_is_coupon on the report date
--   placed         int_page_position placement_status one_row
--   header_status  int_page_table header_status of the row's table
--   rate_col_tbl   the row's table has a column a rate_column rule names (int_page_column + int_page_schedule)
--   rate_hdr_tbl   the row's table has a column whose header text names a rate, spread, coupon, margin or interest
--   rate_text      the row's text in the ruled rate columns (int_text_cell), ' | ' joined
--   blank_cells    rate_text is null, or only 'N/A', dashes or '%' signs
--   no_role        a number in the row's rate cells has no reading rule (int_text_rate_read_cell status no_role_rule)
--   t.*            int_text_rate_read (the printed-rate read)
-- M (printed total margin) = t.spread where spread_status = sum_of_legs. T = spread tag, P = PIK rate. Tol 0.011.
-- Output: per field, rank, reason, fund: values, positions on the fund's latest date, fair value there (USD m).
-- Read-only.
with obs as (
    select accession, context_id, cik, report_date
         , any_value(status_class) filter (where field = 'interest_rate') as ir_class
         , any_value(reason) filter (where field = 'interest_rate') as ir_reason
         , any_value(status_class) filter (where field = 'interest_rate_cash') as cash_class
         , any_value(reason) filter (where field = 'interest_rate_cash') as cash_reason
         , any_value(status_class) filter (where field = 'spread') as sp_class
         , any_value(reason) filter (where field = 'spread') as sp_reason
         , any_value(value_num) filter (where field = 'fair_value') as fv
         , any_value(value_num) filter (where field = 'pik_rate') as p
         , any_value(value) filter (where field = 'asset_category') as asset_category
    from main.int_observation_field
    where field in ('interest_rate', 'interest_rate_cash', 'spread', 'fair_value', 'pik_rate', 'asset_category')
    group by all
), unres as (
    select accession, context_id, cik, report_date, fv, p, asset_category, 'interest_rate' as field, ir_reason as reason
    from obs where ir_class = 'unresolved'
    union all
    select accession, context_id, cik, report_date, fv, p, asset_category, 'interest_rate_cash', cash_reason
    from obs where cash_class = 'unresolved'
    union all
    select accession, context_id, cik, report_date, fv, p, asset_category, 'spread', sp_reason
    from obs where sp_class = 'unresolved'
), tag as (
    select accession, context_id
         , any_value(coalesce(value_normalised, value_filed * 100)) filter (where field = 'spread') as t_spread
    from main.int_field_corrected where field = 'spread' group by all
), cand as (
    select c.accession, c.context_id, c.field, string_agg(distinct c.rule, ';' order by c.rule) as cand_rule
    from main.int_class_value_candidate c
    where c.rule not in (select rule_key from main.class_value_rule_signed where rule_key is not null)
    group by all
), cand_pos as (
    select accession, context_id, string_agg(distinct cand_rule, ';' order by cand_rule) as cand_rule_any
    from cand group by all
), applied as (
    select accession, context_id
         , bool_or(applied and rule = 'R2b') as r2b
         , bool_or(applied and rule = 'R2a') as r2a
    from main.int_field_classed where field in ('spread', 'interest_rate') group by all
), coupon as (
    select distinct cik from main.stg_reading_rule where action = 'pik_only_is_coupon'
), pp as (
    select accession, context_id, placement_status, table_index, row_index from main.int_page_position
), tbl_hdr as (
    select accession, table_index, header_status from main.int_page_table
), rc as (
    select distinct cik, table_signature, header_signature from main.int_text_rate_rule where action = 'rate_column'
), tbl_rate as (
    select pc.accession, pc.table_index
         , bool_or(rc.cik is not null) as rate_col_tbl
         , bool_or(regexp_matches(lower(coalesce(pc.header_text, '') || ' ' || coalesce(pc.sub_header_text, '')),
                                  'rate|spread|coupon|margin|interest|sofr|libor')) as rate_hdr_tbl
    from main.int_page_column pc
    left join main.int_page_schedule s on s.accession = pc.accession and s.table_index = pc.table_index
    left join rc on rc.cik = pc.cik and rc.table_signature = s.table_signature and rc.header_signature = pc.header_signature
    group by all
), row_text as (
    select c.accession, c.row_index, string_agg(c.text, ' | ' order by c.col_start) as rate_text
    from main.int_text_cell c
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    group by all
), no_role as (
    select distinct accession, context_id from main.int_text_rate_read_cell where status = 'no_role_rule'
), last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
), f as (
    select u.*, tg.t_spread
         , case when tg.t_spread > 0 and u.p > 0 then 'spread_with_pik'
                when tg.t_spread is null and u.p > 0 then 'pik_tag_only' else 'other' end as pop
         , c.cand_rule, cp.cand_rule_any
         , coalesce(a.r2b, false) as r2b, coalesce(a.r2a, false) as r2a
         , u.cik in (select cik from coupon) as coupon
         , coalesce(pp.placement_status, 'no_row') as placement
         , th.header_status
         , coalesce(tr.rate_col_tbl, false) as rate_col_tbl, coalesce(tr.rate_hdr_tbl, false) as rate_hdr_tbl
         , rt.rate_text
         , rt.rate_text is null or regexp_full_match(trim(rt.rate_text), '(?i)[\s|%\-]*(n\s*/?\s*a\.?)?[\s|%\-]*') as blank_cells
         , nr.accession is not null as no_role
         , t.reference_rate, t.reference_rate_status, t.spread as m, t.spread_status, t.all_in_rate, t.all_in_rate_status
         , t.pik_spread, t.pik_rate as t_pik_rate, t.accession is not null as has_read
         , l.last_date
    from unres u
    left join tag tg using (accession, context_id)
    left join cand c on c.accession = u.accession and c.context_id = u.context_id and c.field = u.field
    left join cand_pos cp on cp.accession = u.accession and cp.context_id = u.context_id
    left join applied a on a.accession = u.accession and a.context_id = u.context_id
    left join pp on pp.accession = u.accession and pp.context_id = u.context_id
    left join tbl_hdr th on th.accession = pp.accession and th.table_index = pp.table_index
    left join tbl_rate tr on tr.accession = pp.accession and tr.table_index = pp.table_index
    left join row_text rt on rt.accession = pp.accession and rt.row_index = pp.row_index
    left join no_role nr on nr.accession = u.accession and nr.context_id = u.context_id
    left join main.int_text_rate_read t on t.accession = u.accession and t.context_id = u.context_id
    join last l on l.cik = u.cik
), r as (
    select *
         , case
             when reason <> 'text_not_read' then '00 ' || reason
             -- owner: an existing candidate rule waits for a signature (rate and cash leg)
             when field in ('interest_rate', 'interest_rate_cash') and cand_rule is not null then '10 owner_rule_pending'
             -- spread on a PIK-only row read as a coupon: the page prints no reference rate, so there is no margin
             when field = 'spread' and pop = 'pik_tag_only' and coupon and reference_rate_status = 'not_printed'
                 then '20 coupon_no_spread'
             -- part A
             when field = 'spread' and pop = 'spread_with_pik' and m is not null and p > m + 0.011
                 then '33 pik_above_printed_total'
             when field = 'spread' and pop = 'spread_with_pik' and spread_status = 'constraint_cash_margin_negative'
                 then '33 pik_above_printed_total'
             when field = 'spread' and pop = 'spread_with_pik' and spread_status = 'sum_of_legs'
                  and (abs(m - (t_spread + p)) <= 0.011 or abs(m - t_spread) <= 0.011)
                 then '30 spread_total_rule'
             when field = 'spread' and pop = 'spread_with_pik' and spread_status = 'sum_of_legs'
                 then '34 printed_total_differs'
             -- a printed number in a rate column with no reading rule
             when no_role then '40 printed_number_no_rule'
             -- margin reading signed (R2b): all-in = reference rate level + margin; the page prints no all-in rate
             when field in ('interest_rate', 'interest_rate_cash') and r2b and all_in_rate is null
                 then '50 margin_reading_no_all_in'
             -- the printed-rate read holds an input that no rule uses
             when field in ('interest_rate', 'interest_rate_cash') and all_in_rate is not null then '60 read_input_unused: all-in rate'
             when field = 'spread' and m is not null then '60 read_input_unused: margin'
             when reference_rate is not null and pik_spread is not null then '60 read_input_unused: reference rate and PIK margin'
             when reference_rate is not null then '61 reference_rate_only'
             when placement <> 'one_row' then '80 not_placed'
             when rate_col_tbl and blank_cells then '70 nothing_printed_in_rate_column'
             when not rate_col_tbl and rate_hdr_tbl then '72 rate_header_no_rule'
             when not rate_col_tbl and header_status in ('one_line', 'two_lines') then '71 no_rate_column'
             else '99 unexplained' end as reason_new
    from f
)
, other as (
    select f.accession, f.context_id, f.cik, f.report_date, f.field
         , '00 ' || f.status || coalesce(':' || f.reason, '') as reason_new
    from main.int_observation_field f
    where f.status_class = 'unresolved'
      and f.field not in ('interest_rate', 'interest_rate_cash', 'interest_rate_kind', 'spread')
), allv0 as (
    select accession, context_id, cik, report_date, field, reason_new from r
    union all
    select accession, context_id, cik, report_date, 'interest_rate_kind', reason_new from r where field = 'interest_rate'
    union all
    select * from other
), allv as (
    select accession, context_id, cik, report_date, field
         , case when reason_new like '60 %' or reason_new like '61 %' then '60 read_input_unused' else reason_new end as reason_new
    from allv0
), pos as (
    select reason_new, accession, context_id, any_value(cik) as cik, any_value(report_date) as report_date
         , count(*) as n_values
    from allv group by all
), l as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
)
select p.reason_new, sum(p.n_values) as n_values, count(*) as positions
     , count(*) filter (where p.cik = '0001287750') as p_1287750
     , count(*) filter (where p.cik = '0001803498') as p_1803498
     , count(*) filter (where p.cik = '0001812554') as p_1812554
     , count(*) filter (where p.cik = '0001837532') as p_1837532
     , count(*) filter (where p.cik = '0001838126') as p_1838126
     , count(*) filter (where p.report_date = l.last_date) as latest_positions
     , round(sum(o.fair_value) filter (where p.report_date = l.last_date) / 1e6, 1) as fv_latest_musd
from pos p
join l on l.cik = p.cik
join main.int_observation o on o.accession = p.accession and o.context_id = p.context_id
group by all
order by 1
