-- Slice 6 S0 item 1d: published LOAN positions whose all-in rate is absent (no fact, not unresolved), by fund and by
-- what the printed-rate read holds. These are not findings today; the spec's "no rate" reasons describe them.
with a as (
    select f.accession, f.context_id, f.cik, f.report_date
    from main.int_field_corrected f
    join main.int_row_corrected r using (accession, context_id)
    where r.is_published and f.field = 'interest_rate' and f.status = 'absent'
), v as (
    select accession, context_id
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'cost') as cost
         , any_value(value) filter (where field = 'spread') as spread
    from main.int_field_corrected group by all
), c as (
    select accession, context_id, any_value(value) filter (where field = 'asset_category') as asset_category
    from main.int_class_corrected group by all
)
select a.cik
     , c.asset_category
     , (v.fair_value <= 0 or v.cost < 0) as undrawn
     , v.spread is not null as spread_given
     , coalesce(t.all_in_rate_status, '(no text row)') as text_all_in
     , count(*) as positions
     , count(*) filter (where a.report_date = date '2026-09-30') as positions_latest
     , round(sum(v.fair_value) filter (where a.report_date = date '2026-09-30') / 1e6, 1) as fv_latest_musd
from a
left join v using (accession, context_id)
left join c using (accession, context_id)
left join main.int_text_rate_read t using (accession, context_id)
group by all
order by 1, 2, positions desc
