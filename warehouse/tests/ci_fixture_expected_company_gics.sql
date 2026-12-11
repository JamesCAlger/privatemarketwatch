-- CI fixture only (warehouse/ci/README.md; enabled by --vars ci_fixture: true). Text slice I task I5b: the company path on the
-- fixture's small company cache (ci/fixture/output/company_gics_cache.csv). Fund 1: Pavo Corporation hits 'pavo' (Application
-- Software, same sector as its text Technology: not listed as differing); Quill Corp (2 positions) hits 'quill' (Health Care
-- Services) under the text Technology (Information Technology): both listed in int_industry_gics_differ; Rowan Holdings hits
-- 'rowan', a cache value 'Other' (not_gics); Sable Health hits 'sable health', a row copied from a printed industry (source
-- extracted_industry), under the unmapped text Healthcare, so not listed. The cache key 'quill, the other' (a longer key that
-- begins with 'quill') matches nothing. Every other position is no_cache_entry (the fixture ceilings: fund 1 21, fund 2 1,
-- fund 3 3). Returns every expectation that does not hold and every hit, not_gics or differing row with no expectation.
{{ config(enabled=var('ci_fixture', false)) }}
with expected as (
    select * from (values
          ('Pavo Corporation', 'hit', 'Information Technology', 'llm', 1)
        , ('Quill Corp', 'hit', 'Health Care', 'llm', 2)
        , ('Rowan Holdings', 'not_gics', null, 'llm', 1)
        , ('Sable Health', 'hit', 'Health Care', 'extracted_industry', 1)
    ) t(issuer, company_status, company_gics_sector, company_gics_source, positions)
)

, actual as (
    select issuer, company_status, company_gics_sector, company_gics_source, count(*) as positions
    from {{ ref('int_industry_company_gics') }}
    where company_status <> 'no_cache_entry'
    group by all
)

, differ as (
    select issuer, text_gics_sector, company_gics_sector, count(*) as positions
    from {{ ref('int_industry_gics_differ') }}
    group by all
)

select coalesce(e.issuer, a.issuer) as issuer, 'company row differs or missing' as problem
from expected e
full join actual a on a.issuer = e.issuer
where e.issuer is null or a.issuer is null
   or a.company_status is distinct from e.company_status or a.company_gics_sector is distinct from e.company_gics_sector
   or a.company_gics_source is distinct from e.company_gics_source or a.positions <> e.positions
union all
select coalesce(issuer, '(none)'), 'differ listing is not Quill Corp alone (2 positions, Information Technology against Health Care)'
from (select * from differ union all select null, null, null, 0 where not exists (select 1 from differ)) d
where d.issuer is distinct from 'Quill Corp' or d.text_gics_sector is distinct from 'Information Technology'
   or d.company_gics_sector is distinct from 'Health Care' or d.positions <> 2
