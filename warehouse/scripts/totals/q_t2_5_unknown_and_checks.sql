-- Task T2: (1) aggregates of level unknown per fund and label kind with examples; (2) twin chains (a twin whose kept twin
-- is itself a twin; expected 0); (3) twins whose fair values differ (expected 0); (4) rule 4 labels and their level;
-- (5) term facts other than cost on aggregates, per fund and recognised_by. Read-only.
select '1 unknown' as what, a.cik, a.label_kind as detail, count(*) as n
    , string_agg(distinct a.label_text, ' || ') as examples
from int_aggregate a where a.level = 'unknown' group by all
union all
select '2 twin chains', a.cik, null, count(*), null
from int_aggregate a join int_aggregate k on k.accession = a.accession and k.context_id = a.twin_of
where k.twin_of is not null group by all
union all
select '3 twins differing value', a.cik, null, count(*), null
from int_aggregate a join int_aggregate k on k.accession = a.accession and k.context_id = a.twin_of
where a.fair_value is distinct from k.fair_value group by all
union all
select '4 rule 4', a.cik, a.level, count(*), string_agg(a.label_text || ' = ' || cast(a.fair_value as varchar), ' || ')
from int_aggregate a where a.role_rule = 4 group by all
union all
select '5 term facts', a.cik, a.recognised_by || ' ' || array_to_string(list_filter(a.term_facts, x -> x <> 'cost'), ','), count(*), null
from int_aggregate a where len(list_filter(a.term_facts, x -> x <> 'cost')) > 0 group by all
order by 1, 2, 3
