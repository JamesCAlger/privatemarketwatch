-- Text slice L task L3: parts per fund and part name, published positions only (labels whose context has a published printed row). Read-only.
select right(o.cik, 4) || ' ' || p.part || coalesce(' L' || p.level, '') || ' ' || count(*) as r
from int_label_part p join int_label_outcome o using (accession, context_id)
where o.is_published
group by o.cik, p.part, p.level order by o.cik, p.part, p.level
