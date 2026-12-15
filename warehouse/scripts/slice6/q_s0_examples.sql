-- Slice 6 S0: example rows for the owner. (1) Ares equity rows with a PIK tag only and a printed rate; (2) a row with
-- a spread tag and a PIK tag whose printed legs are read; latest date of each fund.
with ex as (
    select f.accession, f.context_id, f.cik, f.report_date
         , bool_or(f.field = 'interest_rate') as rate_unread
    from main.int_field_corrected f join main.int_row_corrected r using (accession, context_id)
    where r.is_published and f.status = 'unresolved' and f.reason = 'text_not_read' and f.report_date >= date '2026-06-30'
    group by all
), v as (
    select accession, context_id
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'pik_rate') as pik_tag
         , any_value(value) filter (where field = 'spread') as spread_field
         , any_value(status) filter (where field = 'spread') as spread_status_field
    from main.int_field_corrected group by all
), c as (select accession, context_id, any_value(value) filter (where field = 'asset_category') as cat from main.int_class_corrected group by all)
, cells as (select accession, context_id, string_agg(distinct cell_text, ' | ') as printed from main.int_text_rate_read_cell group by all)
select e.cik, e.report_date, case when e.rate_unread then 'pik_tag_only' else 'spread_with_pik' end as pop, c.cat
     , left(x.identifier_label, 70) as label, round(v.fair_value / 1e6, 1) as fv_m, v.pik_tag, v.spread_field
     , t.all_in_rate as text_all_in, t.reference_rate as text_ref, t.spread as text_spread, t.pik_spread as text_pik_spread, t.spread_status
     , cells.printed
from ex e
join v using (accession, context_id) join c using (accession, context_id)
join main.int_context_feature x using (accession, context_id)
left join main.int_text_rate_read t using (accession, context_id)
left join cells using (accession, context_id)
qualify row_number() over (partition by e.cik, e.rate_unread, c.cat like 'EQUITY%', coalesce(t.spread_status, '') order by v.fair_value desc) = 1
order by 1, 3, fv_m desc
