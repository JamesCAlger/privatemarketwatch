-- Slice 6 S4a build: examples of the spread values the printed-total rule decides: per fund and decision, the latest rows first, with
-- the tags (T, P), the printed rate cells of the row (the text of the ruled rate columns, ' | ' joined), the printed total the read
-- holds, and the published spread (int_observation_field). Read-only.
with d as (
    select t.*, row_number() over (partition by cik, decision order by report_date desc, accession, context_id) as k
    from int_spread_printed_total t where decision <> 'unresolved'
), rc as (
    select distinct cik, table_signature, header_signature from int_text_rate_rule where action = 'rate_column'
), txt as (
    select p.accession, p.context_id, string_agg(c.text, ' | ' order by c.col_start) as rate_text
    from int_page_position p
    join int_text_cell c on c.accession = p.accession and c.row_index = p.row_index
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    semi join d on d.accession = p.accession and d.context_id = p.context_id
    where p.placement_status = 'one_row'
    group by all
), n as (
    select accession, context_id, any_value(value) filter (where field = 'issuer') as issuer
         , any_value(value) filter (where field = 'instrument_text') as instrument
         , any_value(value_num) filter (where field = 'spread') as published_spread
         , any_value(rule_id) filter (where field = 'spread') as spread_rule_id
    from int_observation_field semi join d using (accession, context_id)
    where field in ('issuer', 'instrument_text', 'spread') group by all
)
select d.cik, d.decision, d.report_date, n.issuer, n.instrument, x.rate_text, round(d.t_spread, 4) as t_spread
     , round(d.pik_rate, 4) as pik_rate, round(d.printed_total, 4) as printed_total, round(n.published_spread, 4) as published_spread
     , n.spread_rule_id, d.text_rule_id
from d left join txt x using (accession, context_id) left join n using (accession, context_id)
where d.k <= 3
order by 1, 2, 3 desc
