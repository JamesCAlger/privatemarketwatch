-- Slice 6 S4p: the published values whose reason is values_differ (two tagged values of one concept on one position disagree; the
-- read leaves the field unresolved): the position, the read rows of the rate fields (int_field_read: values filed), the printed-rate
-- read (all-in, spread, PIK) and the printed rate cells of the row. Read-only.
with v as (
    select distinct accession, context_id, cik, report_date from int_observation_field where reason = 'values_differ'
), rc as (
    select distinct cik, table_signature, header_signature from int_text_rate_rule where action = 'rate_column'
), txt as (
    select p.accession, p.context_id, string_agg(c.text || ' [' || coalesce(c.unit_key, '') || ']', ' | ' order by c.col_start) as rate_text
    from int_page_position p
    join int_text_cell c on c.accession = p.accession and c.row_index = p.row_index
    join rc on rc.cik = c.cik and rc.table_signature = c.table_signature and rc.header_signature = c.header_signature
    semi join v on v.accession = p.accession and v.context_id = p.context_id
    where p.placement_status = 'one_row'
    group by all
), o as (
    select accession, context_id, string_agg(field || '=' || coalesce(value, '-') || ' (' || status || ', ' || coalesce(reason, '-') || ')', '; ' order by field) as published
    from int_observation_field semi join v using (accession, context_id)
    where field in ('interest_rate', 'interest_rate_cash', 'interest_rate_kind', 'pik_rate', 'spread') group by all
)
select v.cik, v.report_date, o.published, x.rate_text, r.all_in_rate, r.all_in_rate_status, r.all_in_rate_tag, r.spread, r.spread_status
     , r.pik_rate, r.pik_rate_status, v.accession, v.context_id
from v left join o using (accession, context_id) left join txt x using (accession, context_id)
left join int_text_rate_read r using (accession, context_id)
