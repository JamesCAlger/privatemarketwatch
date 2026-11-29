-- Text slice L task L4 (parked minor of L3, ruling 16b): published labels whose core (int_label_read) holds two or more
-- white-space characters in a row, which a mid-label affiliation cut can leave. int_page_name_cell collapses white space on
-- both sides before comparing, so this does not change a page value; counted for the record. Read-only.
select right(r.cik, 4) as fund, count(*) as published_labels
    , count(*) filter (where regexp_matches(r.core, '\s{2,}')) as core_with_double_space
    , count(*) filter (where regexp_matches(r.core, '\s{2,}') and l.affiliation_start is not null) as with_affiliation_cut
    , min(r.core) filter (where regexp_matches(r.core, '\s{2,}') and l.affiliation_start is not null) as example
from int_label_read r join int_label l using (accession, context_id)
where exists (select 1 from int_page_position p where p.accession = r.accession and p.context_id = r.context_id and p.is_published)
group by 1 order by 1
