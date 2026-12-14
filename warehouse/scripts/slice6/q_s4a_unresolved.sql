-- Slice 6 S4a build: the spread_with_pik positions the printed-total rule leaves unresolved, per fund, reason and the read's
-- spread_status, with one example of the printed rate cells (latest row). Read-only.
with u as (select * from int_spread_printed_total where decision = 'unresolved')
, rc as (
    select distinct cik, table_signature, header_signature from int_text_rate_rule where action = 'rate_column'
), txt as (
    select p.accession, p.context_id, string_agg(c.text, ' | ' order by c.col_start) as rate_text
    from int_page_position p
    join int_text_cell c on c.accession = p.accession and c.row_index = p.row_index
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    semi join u on u.accession = p.accession and u.context_id = p.context_id
    where p.placement_status = 'one_row'
    group by all
)
select u.cik, u.reason, coalesce(u.spread_status, '(no read row)') as spread_status, count(*) as positions
     , arg_max(x.rate_text, u.report_date) as example_rate_text
     , arg_max(round(u.t_spread, 4) || ' / ' || round(u.pik_rate, 4) || ' / ' || coalesce(cast(round(u.printed_total, 4) as varchar), '-'), u.report_date) as example_t_p_m
from u left join txt x using (accession, context_id)
group by all
order by 1, 2, 3
