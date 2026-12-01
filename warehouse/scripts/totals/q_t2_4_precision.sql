-- Task T2 (controller ruling R4): the aggregates whose fair-value facts carry two numbers. Per fund, status, level and
-- the decimals of the value taken and of the other: how many, and examples. Conflicts (equal precision) listed too.
-- Read-only.
select a.cik, a.fair_value_status, a.level, a.fair_value_decimals
    , count(*) as contexts
    , count(distinct a.accession) as filings
    , min(abs(a.fair_value - a.fair_value_other)) as min_abs_difference
    , max(abs(a.fair_value - a.fair_value_other)) as max_abs_difference
    , string_agg(a.context_id || ' ' || cast(a.report_date as varchar) || ' ' || cast(a.fair_value as varchar) || ' (other '
        || coalesce(cast(a.fair_value_other as varchar), '-') || ')', ' || ' order by a.report_date desc, a.context_id) as rows
from int_aggregate a
where a.fair_value_status <> 'single'
group by all
order by 1, 2, 3, 4
