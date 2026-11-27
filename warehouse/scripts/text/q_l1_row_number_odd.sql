-- Text slice L task L1, 2026-11-27: distinct labels that end in 1-2 digits after something other than a space (cut of
-- the affiliation segment as in q_l1_row_number_shapes.sql), by the last 14 characters. Read-only.
with l as (
    select distinct s.cik, f.identifier_label as label
    from int_context_feature f join stg_filed_filing s using (accession)
    where f.identifier_label is not null
)
, c as (
    select cik, label
        , regexp_replace(label, '(?i)\s*\|\s*((non-|no-)?controlled[ /-]*(non-|no-)?affiliat(ed|es)( (issuer|user))?|(non-|no-)?affiliated (issuer|user)).*$', '') as pre
    from l
)
select cik, right(pre, 14) as t14, count(*) as labels, any_value(substr(pre, greatest(length(pre) - 33, 1), 20)) as lead_in
from c
where regexp_matches(pre, '[^0-9 ]\d{1,2}$')
group by 1, 2 order by 1, 3 desc, 2
