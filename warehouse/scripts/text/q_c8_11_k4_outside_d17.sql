-- K4 failures that are not among the 166 D17 unit-count principals (cmp_amount published principal_amount owner_review), by fund and category.
with g1 as (select distinct accession, context_id from cmp_amount where basis = 'published' and field = 'principal_amount' and cause = 'owner_review')
select k.cik, k.category, count(*) n, count(*) filter (where g1.accession is not null) in_d17
from int_text_class_constraint k left join g1 on g1.accession = k.accession and g1.context_id = k.context_id
where k.constraint_name = 'K4' and k.result = 'fail'
group by all having count(*) filter (where g1.accession is null) > 0 order by 1, 2
