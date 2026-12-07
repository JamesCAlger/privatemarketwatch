-- Text slice I task I5b (2026-12-07): positions whose two sector readings differ. One row per position where the text path's
-- sector (int_industry_gics.text_gics_sector: the fund's industry text through its industry_gics rule) and the company path's
-- sector (int_industry_company_gics.company_gics_sector: production's company cache by issuer name) are both present and are
-- not the same. A measurement, not a finding: the two answer different questions (what the fund calls the industry; what
-- production's classifier calls the company). Nothing here goes to a held or finding model or to the ledger. Where
-- company_gics_source is extracted_industry the cache row was copied from a printed industry, so a difference there is
-- between two readings of fund text, not between the fund and the company.
select
    g.accession
    , g.context_id
    , g.cik
    , g.report_date
    , c.issuer
    , g.industry_filled
    , g.text_gics_sector
    , g.text_gics_industry_group
    , g.text_gics_sub_industry
    , c.company_gics_sector
    , c.company_gics_industry_group
    , c.company_gics_sub_industry
    , c.company_gics_source
    , c.company_gics_confidence
from {{ ref('int_industry_gics') }} g
join {{ ref('int_industry_company_gics') }} c on c.accession = g.accession and c.context_id = g.context_id
where g.text_gics_sector is not null
  and c.company_gics_sector is not null
  and g.text_gics_sector <> c.company_gics_sector
