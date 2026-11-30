-- Final fix wave (ruling 47): C9 candidates whose value after is below 1 (a rate that looks unscaled), per rule, fund, field and value; and the
-- published PIK rate below 1 on Blue Owl-type rows of any rule. The review spoke of 23 positions at 0.48.
select rule, cik, field, value_after, count(distinct accession || '|' || context_id) as positions, min(report_date) as first_q, max(report_date) as last_q
from int_class_value_candidate
where try_cast(value_after as double) < 1 and try_cast(value_after as double) > 0
group by all order by 1, 2, 3, 4
