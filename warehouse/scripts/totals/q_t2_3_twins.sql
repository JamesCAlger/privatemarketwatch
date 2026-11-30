-- Task T2: twins in int_aggregate per fund and kinds: how many, how many whose members equal the kept twin's (a context
-- filed twice), how many whose fair value is under 1,000,000, and five examples per fund and kinds. Read-only.
with t as (
    select a.cik, array_to_string(a.kinds, '+') as kinds, a.accession, a.report_date, a.context_id, a.twin_of
        , a.fair_value, array_to_string(a.members, ',') as members, array_to_string(k.members, ',') as kept_members
    from int_aggregate a
    join int_aggregate k on k.accession = a.accession and k.context_id = a.twin_of
)
select cik, kinds, count(*) as twins
    , count(*) filter (where members = kept_members) as same_members
    , count(*) filter (where abs(fair_value) < 1000000) as under_1m
    , count(distinct accession) as filings
    , string_agg(context_id || ' -> ' || twin_of || ' ' || cast(report_date as varchar) || ' fv ' || cast(fair_value as varchar)
        || ' [' || members || '] vs [' || kept_members || ']', ' || ' order by report_date desc, context_id) filter (where rn <= 5) as examples
from (select *, row_number() over (partition by cik, kinds order by report_date desc, context_id) as rn from t)
group by 1, 2
order by 1, 2
