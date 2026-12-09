-- Text slice F, before the plan (2026-12-09): footnotes per fund, distinct texts, texts that mention each of five statuses by a keyword
-- (rough: a keyword is not a reading), tagged values linked to a footnote, and production non-accrual flags on published rows. Read only.
with acc as (select distinct accession_number as accession, cik from stg_holdings),
f as (
    select a.cik, n.accession, n.footnote_id, n.text_sha256, lower(n.text) as t
    from stg_filed_footnote n join acc a using (accession)
)
select cik, count(distinct accession) as filings, count(*) as footnotes, count(distinct text_sha256) as distinct_texts,
       round(count(*) * 1.0 / count(distinct accession), 0) as per_filing,
       count(distinct text_sha256) filter (where regexp_matches(t, 'non-?\s?accrual')) as t_nonaccrual,
       count(distinct text_sha256) filter (where regexp_matches(t, 'restricted')) as t_restricted,
       count(distinct text_sha256) filter (where regexp_matches(t, 'qualifying')) as t_qualifying,
       count(distinct text_sha256) filter (where regexp_matches(t, 'pik|payment[- ]in[- ]kind|paid[- ]in[- ]kind')) as t_pik,
       count(distinct text_sha256) filter (where regexp_matches(t, 'unfunded|undrawn|delayed draw')) as t_unfunded,
       count(distinct text_sha256) filter (where not regexp_matches(t, 'non-?\s?accrual|restricted|qualifying|pik|payment[- ]in[- ]kind|paid[- ]in[- ]kind|unfunded|undrawn|delayed draw')) as t_other
from f group by 1 order by 1;
select a.cik, count(distinct ff.accession) as filings, count(*) as fact_links, count(distinct ff.fact_id) as facts_with_footnote
from stg_filed_fact_footnote ff join (select distinct accession_number as accession, cik from stg_holdings) a using (accession)
group by 1 order by 1;
select cik, count(*) as published_rows,
       count(*) filter (where nonaccrual_status = 'nonaccrual') as prod_nonaccrual,
       count(*) filter (where cast(nonaccrual_footnote as varchar) in ('true', '1')) as by_footnote,
       count(*) filter (where cast(nonaccrual_dimension as varchar) in ('true', '1')) as by_dimension,
       count(distinct nonaccrual_status) as statuses, string_agg(distinct nonaccrual_status, ',') as status_values
from fact_observation where is_published
  and cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
group by 1 order by 1
