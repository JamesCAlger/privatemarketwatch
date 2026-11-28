-- Text slice L task L6: the shape families (macro label_family, dbt var name_family_separators) of the published labels read as no_fit: per fund and
-- family the distinct cores and the positions, with one example. The proposable units of the name worklist are these groups. Read-only.
select o.cik, regexp_replace(regexp_replace(r.core, '[^,;|&/]+', 'W', 'g'), '(?:[,;|&/]W){2,}', ',W+', 'g') as family
    , count(distinct r.core) as distinct_cores, count(*) as positions, any_value(substr(r.core, 1, 80)) as example
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.outcome = 'unparsed' and o.is_published and o.unparsed_reason = 'no_fit'
group by all order by 1, 3 desc;
