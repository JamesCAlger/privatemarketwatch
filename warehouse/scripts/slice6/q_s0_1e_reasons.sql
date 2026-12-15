-- Slice 6 S0 item 1e: the published positions with a text_not_read value under (a) the spec's reason order as
-- written (spec 2.3; reasons 3 to 5 approximated from the printed-rate read: something printed = rate_present_not_read)
-- and (b) what the printed-rate read already holds for the row. fv_latest = fair value on the fund's latest date.
with p as (
    select f.accession, f.context_id, f.cik, f.report_date
         , bool_or(f.field = 'interest_rate') as rate_unread
         , count(*) as n_values
    from main.int_field_corrected f
    join main.int_row_corrected r using (accession, context_id)
    where r.is_published and f.status = 'unresolved' and f.reason = 'text_not_read'
    group by all
), last as (select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all)
, v as (
    select accession, context_id
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'cost') as cost
    from main.int_field_corrected group by all
), c as (
    select accession, context_id, any_value(value) filter (where field = 'asset_category') as asset_category
    from main.int_class_corrected group by all
), x as (
    select p.*, v.fair_value, l.last_date
         , case when c.asset_category like 'EQUITY%' then '1 equity_no_rate'
                when v.fair_value <= 0 or v.cost < 0 then '2 undrawn_no_rate'
                when t.all_in_rate_status = 'read_no_tag' or t.reference_rate_status = 'read_no_tag'
                     or t.spread_status not in ('not_printed') then '5 rate_present_not_read'
                else '6 unexplained (3 and 4 not testable yet)' end as spec_reason
         , case when p.rate_unread and t.all_in_rate_status = 'read_no_tag' then 'a all-in rate printed and read'
                when p.rate_unread and t.spread_status = 'pik_leg_only' then 'b reference rate and PIK margin read'
                when not p.rate_unread and t.spread_status in ('sum_of_legs', 'cash_leg_only') then 'c spread legs read'
                when t.reference_rate_status = 'read_no_tag' then 'd reference rate read, no margin read'
                when t.accession is null then 'f no printed-rate row'
                else 'e nothing printed on the row' end as text_holds
    from p
    join last l using (cik)
    left join v using (accession, context_id)
    left join c using (accession, context_id)
    left join main.int_text_rate_read t using (accession, context_id)
)
select cik, case when rate_unread then 'pik_tag_only' else 'spread_with_pik' end as population
     , spec_reason, text_holds
     , count(*) as positions, sum(n_values) as n_values
     , count(*) filter (where report_date = last_date) as positions_latest
     , round(sum(fair_value) filter (where report_date = last_date) / 1e6, 1) as fv_latest_musd
     , round(sum(fair_value) / 1e6, 1) as fv_all_musd
from x group by all order by 1, 2, 3, 4
