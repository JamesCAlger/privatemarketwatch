-- Slice 6 S5 (2026-12-15), owner ruling 2026-12-14 (industry on rows under a heading that is not an industry): one row per published
-- position under a non-industry heading (not_industry_kind set) whose industry_filled was borrowed from the same issuer in ANOTHER
-- filing of the fund (int_industry_corrected industry_fill_source issuer_other_filing). The rows behind
-- int_industry_fill_other_filing_finding. A fill from the same filing is not a finding (owner). Only kinds the seed
-- industry_heading_kind_fill lets fill can reach here (commitments today); the condition names no fund and no kind.
--   group_id            not_industry_heading_other_filing (seed check_group, check industry_fill_other_filing)
--   fill_from_accession the filing the value was borrowed from (int_industry_fill_donor lists the donor positions)
--   fair_value          the warehouse's own final fair value of the position (int_observation), for the finding's size
-- A fill on a row with no heading at the level is not here (not the case the owner ruled; it is in the unresolved-value findings).
-- Reads int_industry_corrected and int_observation only.
select
    c.accession
    , c.context_id
    , c.cik
    , c.report_date
    , 'not_industry_heading_other_filing' as group_id
    , c.not_industry_kind
    , c.industry_filled
    , c.fill_from_accession
    , o.fair_value
    , c.not_industry_kind || ' | ' || coalesce(c.heading_text_printed, '') || ' | ' || coalesce(o.issuer, '') || ' => '
      || c.industry_filled || ' from ' || c.fill_from_accession || ' | ' || c.accession || ' ' || c.context_id as example
from {{ ref('int_industry_corrected') }} c
left join {{ ref('int_observation') }} o on o.accession = c.accession and o.context_id = c.context_id
where c.not_industry_kind is not null
  and c.industry_fill_source = 'issuer_other_filing'
