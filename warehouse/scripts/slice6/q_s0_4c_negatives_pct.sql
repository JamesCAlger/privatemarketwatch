-- Slice 6 S0 item 4c: negative values split by whether the row looks like an unfunded commitment, and the sum of
-- pct of net assets per fund and date (published positions with a value).
with v as (
    select f.accession, f.context_id, f.cik, f.report_date
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'cost') as cost
         , any_value(value) filter (where field = 'principal_amount') as principal
         , any_value(value) filter (where field = 'pct_of_net_assets') as pct
    from main.int_field_corrected f
    join main.int_row_corrected r using (accession, context_id)
    where r.is_published group by all
)
select 'negatives' as part, cik
     , case when fair_value < 0 and cost < 0 then 'both negative'
            when fair_value < 0 and coalesce(cost, 0) = 0 then 'fv negative, cost zero or none'
            when fair_value < 0 then 'fv negative, cost positive'
            when cost < 0 and coalesce(fair_value, 0) = 0 then 'cost negative, fv zero'
            else 'cost negative, fv positive' end as k
     , coalesce(principal, 0) = 0 as no_principal
     , count(*) as n, round(sum(fair_value) / 1e6, 2) as fv_musd, null as lo, null as hi
from v where fair_value < 0 or cost < 0 group by all
union all
select 'pct sum', cik, 'fund-dates', null, count(*), null, round(min(s), 1), round(max(s), 1)
from (select cik, report_date, sum(pct) as s from v where pct is not null group by all) group by all
order by 1, 2, 5 desc
