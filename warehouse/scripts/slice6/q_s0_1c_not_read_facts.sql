-- Slice 6 S0 item 1c: published positions with a text_not_read value, by fund and by the facts the spec's six
-- rate reasons need (spec 2.3), plus what the printed-rate read (int_text_rate_read) holds for the row.
with p as (
    select f.accession, f.context_id, f.cik, f.report_date
         , bool_or(f.field = 'interest_rate') as rate_unread
         , bool_or(f.field = 'spread') as spread_unread
    from main.int_field_corrected f
    join main.int_row_corrected r using (accession, context_id)
    where r.is_published and f.status = 'unresolved' and f.reason = 'text_not_read'
    group by all
), v as (
    select accession, context_id
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'cost') as cost
         , any_value(value) filter (where field = 'pik_rate') as pik_rate
    from main.int_field_corrected group by all
), c as (
    select accession, context_id, any_value(value) filter (where field = 'asset_category') as asset_category
    from main.int_class_corrected group by all
)
select p.cik
     , case when p.rate_unread then 'pik_tag_only' else 'spread_with_pik' end as population
     , coalesce(c.asset_category, '(none)') as asset_category
     , (v.fair_value <= 0 or v.cost < 0) as undrawn
     , coalesce(t.rate_type, '(none)') as text_rate_type
     , coalesce(t.all_in_rate_status, '(no text row)') as text_all_in
     , coalesce(t.reference_rate_status, '(no text row)') as text_reference
     , coalesce(t.spread_status, '(no text row)') as text_spread
     , count(*) as positions
     , round(sum(v.fair_value) / 1e6, 1) as fair_value_musd
from p
left join v using (accession, context_id)
left join c using (accession, context_id)
left join main.int_text_rate_read t using (accession, context_id)
group by all
order by 1, 2, positions desc
