-- Slice 6 S4 design, part C: published DRAWN LOANS (asset_category LOAN, fair value above zero, cost zero or above or
-- missing) whose SPREAD is absent (status_class absent, not unresolved), split by what the page prints. First that holds:
--   D1 margin printed and read        int_text_rate_read.spread not null (the read holds a margin; the field is empty)
--   D9 not placed                     the position is not on one printed row
--   D2 reference rate, no margin read a reference rate is read or a code is printed (code_printed), no margin read
--   D3 fixed: all-in, no code         no code printed; an all-in rate is published or read (a fixed-rate loan: no
--                                     spread expected; out of scope for a "missing spread" finding)
--   D4 nothing printed                every ruled rate column of the row is blank (split by non-accrual)
--   D5 other text printed             anything else
-- Per fund and group: positions, latest-date positions and fair value, one example (latest). Read-only.
with o as (
    select o.accession, o.context_id, o.cik, o.report_date, o.fair_value, o.interest_rate, o.nonaccrual_status
         , o.issuer, o.instrument_text
    from main.int_observation o
    join main.int_observation_field s
        on s.accession = o.accession and s.context_id = o.context_id and s.field = 'spread'
    where s.status_class = 'absent' and o.asset_category = 'LOAN' and o.fair_value > 0 and coalesce(o.cost, 0) >= 0
), rc as (
    select distinct cik, table_signature, header_signature from main.int_text_rate_rule where action = 'rate_column'
), pp as (
    select accession, context_id, placement_status, row_index from main.int_page_position
), rowtext as (
    select c.accession, c.row_index, string_agg(c.text, ' | ' order by c.col_start) as rate_text
    from main.int_text_cell c
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    group by all
), last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
), g as (
    select o.*, l.last_date, rt.rate_text
         , case
             when r.spread is not null then 'D1 margin printed and read'
             when coalesce(pp.placement_status, 'no_row') <> 'one_row' then 'D9 not placed'
             when r.reference_rate is not null or coalesce(r.code_printed, false) then 'D2 reference rate, no margin read'
             when o.interest_rate is not null or r.all_in_rate is not null then 'D3 fixed: all-in, no code'
             when rt.rate_text is null or regexp_full_match(trim(rt.rate_text), '(?i)[\s|%\-]*(n\s*/?\s*a\.?)?[\s|%\-]*')
                 then 'D4 nothing printed (' || o.nonaccrual_status || ')'
             else 'D5 other text printed' end as grp
    from o
    join last l on l.cik = o.cik
    left join pp on pp.accession = o.accession and pp.context_id = o.context_id
    left join rowtext rt on rt.accession = pp.accession and rt.row_index = pp.row_index
    left join main.int_text_rate_read r on r.accession = o.accession and r.context_id = o.context_id
)
select cik, grp, count(*) as positions
     , count(*) filter (where report_date = last_date) as latest_positions
     , round(sum(fair_value) filter (where report_date = last_date) / 1e6, 1) as fv_latest_musd
     , arg_max(issuer || ' | ' || coalesce(instrument_text, '') || ' | ' || coalesce(rate_text, '(none)'), report_date || context_id) as example
from g
group by all
order by 1, 2
