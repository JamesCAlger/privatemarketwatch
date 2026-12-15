-- Slice 6 S4 design, part A: for the spread_with_pik positions, the printed text of the row in the columns a
-- rate_column rule names (int_text_cell, joined in column order with ' | '), as a shape (numbers as #), per fund and
-- spread_status of int_text_rate_read, with a count, the report dates and one example (text, tag spread, tag PIK,
-- read total). Read-only.
with u as (
    select accession, context_id, cik, report_date
    from main.int_observation_field
    where field = 'spread' and status_class = 'unresolved'
), f as (
    select accession, context_id
         , any_value(value_filed) filter (where field = 'spread') * 100 as t_spread
         , any_value(value) filter (where field = 'pik_rate') as t_pik
         , any_value(value_filed) filter (where field = 'pik_rate') as pik_filed
    from main.int_field_corrected
    where field in ('spread', 'pik_rate')
    group by all
), pop as (
    select u.*, f.t_spread, f.t_pik
    from u join f using (accession, context_id)
    where f.t_spread > 0 and f.pik_filed > 0
), rc as (
    select distinct cik, table_signature, header_signature
    from main.int_text_rate_rule where action = 'rate_column'
), txt as (
    select p.accession, p.context_id
         , string_agg(c.text, ' | ' order by c.col_start) as rate_text
         , string_agg(c.shape, ' | ' order by c.col_start) as rate_shape
    from pop p
    join main.int_page_position pp
        on pp.accession = p.accession and pp.context_id = p.context_id and pp.placement_status = 'one_row'
    join main.int_text_cell c on c.accession = pp.accession and c.row_index = pp.row_index
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    group by all
)
select p.cik, coalesce(t.spread_status, '(no text row)') as spread_status
     , coalesce(x.rate_shape, '(no rate cell)') as rate_shape
     , count(*) as positions, min(p.report_date) as first_date, max(p.report_date) as last_date
     , arg_min(x.rate_text, p.report_date) as example_text
     , arg_min(round(p.t_spread, 4), p.report_date) as ex_t_spread
     , arg_min(round(p.t_pik, 4), p.report_date) as ex_t_pik
     , arg_min(round(t.spread, 4), p.report_date) as ex_read_total
from pop p
left join txt x using (accession, context_id)
left join main.int_text_rate_read t using (accession, context_id)
group by all
order by 1, 2, positions desc
