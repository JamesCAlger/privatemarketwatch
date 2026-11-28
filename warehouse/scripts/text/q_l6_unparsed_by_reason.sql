-- Text slice L task L6: the labels no label_split rule reads, by fund, unparsed reason and whether the position is published (positions and distinct
-- cores). The worklist takes the published ones (235 on 2026-11-28: 35 + 1 + 5 + 189 + 5). Read-only.
select o.cik, o.unparsed_reason, o.is_published, count(*) as positions, count(distinct r.core) as distinct_cores
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.outcome = 'unparsed'
group by all order by 1, 2, 3;
