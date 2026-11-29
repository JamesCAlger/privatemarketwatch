-- Text slice L task L1, 2026-11-27: which pipe segments of a label name an affiliation, per fund. Every context with a
-- label (all filings, not only published positions). Read-only.
with l as (
    select f.accession, f.context_id, s.cik, f.identifier_label as label
    from int_context_feature f join stg_filed_filing s using (accession)
    where f.identifier_label is not null
)
, seg as (
    select cik, label, unnest(string_split(label, '|')) as seg from l where label like '%|%'
)
select cik, substr(trim(seg),1,19) as s1, substr(trim(seg),20,19) as s2, substr(trim(seg),39,19) as s3, count(*) as labels
from seg
where regexp_matches(seg, '(?i)(affiliat|controlled)')
group by 1, 2, 3, 4 order by 1, 5 desc
