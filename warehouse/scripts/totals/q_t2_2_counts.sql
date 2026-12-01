-- Task T2: int_aggregate per fund by recognised_by, level and fair-value status, with twins; plus the coverage check
-- against int_source_row (every aggregate there has one row here) and the rule 10 count per fund. Read-only.
select 'by fund' as what, a.cik, a.recognised_by, a.level, a.fair_value_status
    , count(*) as contexts
    , count(*) filter (where a.twin_of is not null) as twins
    , count(*) filter (where len(a.term_facts) > 0) as with_term_facts
from int_aggregate a
group by all
union all
select 'source aggregates not here', null, null, null, null, count(*), null, null
from int_source_row s
where s.role = 'aggregate' and not exists (select 1 from int_aggregate a where a.accession = s.accession and a.context_id = s.context_id)
union all
select 'rows here', null, null, null, null, count(*), count(distinct accession || '|' || context_id), null from int_aggregate
order by 1, 2, 3, 4, 5
