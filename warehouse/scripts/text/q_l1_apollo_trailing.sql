-- Text slice L task L1, 2026-11-27: the labels of one fund family ending in a space and 1-2 digits where the label has
-- no pipe, by last 40 characters. Apollo and any fund with fewer than 30 such labels. Read-only.
with l as (
    select distinct s.cik, f.identifier_label as label
    from int_context_feature f join stg_filed_filing s using (accession)
    where f.identifier_label is not null
)
select cik, right(label, 38) as tail, count(*) as n
from l where regexp_matches(label, '\s\d{1,2}$') and cik in ('0001837532')
group by 1, 2 order by 1, 3 desc, 2
