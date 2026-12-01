-- Task T2: aggregates recognised by label or sum (rules 4 to 6) that share a non-zero fair value with a tagged aggregate
-- (rule 10) of the same filing: the double recognition of baseline section 4, now both aggregate. Not twins (twin_of is
-- set only between tagged aggregates of the same kinds); listed for T3 and T6. Per fund: label/sum aggregates with such a
-- partner, partners, and examples. Read-only.
with p as (
    select a.cik, a.accession, a.report_date, a.context_id, a.recognised_by, a.label_text, a.fair_value
        , t.context_id as tag_context, array_to_string(t.members, ',') as tag_members
    from int_aggregate a
    join int_aggregate t on t.accession = a.accession and t.role_rule = 10 and t.fair_value = a.fair_value
    where a.role_rule in (4, 5, 6) and a.fair_value <> 0
)
select cik, recognised_by, count(distinct context_id) as label_or_sum_aggregates, count(*) as pairs
    , string_agg(label_text || ' = ' || cast(fair_value as varchar) || ' ~ ' || tag_context || ' [' || tag_members || '] '
        || cast(report_date as varchar), ' || ' order by report_date desc, context_id) filter (where rn <= 4) as examples
from (select *, row_number() over (partition by cik, recognised_by order by report_date desc, context_id) as rn from p)
group by 1, 2
order by 1, 2
