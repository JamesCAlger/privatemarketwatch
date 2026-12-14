-- Slice 6 S5, owner ruling 2026-12-14 (fill traceability): for each published position whose industry_filled was borrowed from the
-- same issuer (int_industry_read industry_fill_source issuer_same_filing or issuer_other_filing), the donor positions it borrowed
-- from. One row per filled position and donor: (accession, context_id, donor_accession, donor_context_id).
-- A donor is a published position of the same fund in the filing the fill names (fill_from_accession: the position's own filing for a
-- same-filing fill, the other filing for an other-filing fill), whose issuer has the filled position's issuer case-folded (the fill's
-- only match; a similar name is another issuer) and which has a printed industry (industry_text). The fill takes a value only where
-- all such positions carry one industry, so every donor carries the filled value (test int_industry_fill_donor_complete).
--   donor_industry_text  the donor's printed industry
--   donor_rule_id        the rule that gave it (int_industry_read industry_rule_id: the heading rule, or the label-part rule)
-- Reads int_industry_read only (its population is int_row_corrected; nothing of production's values, ids or files). The fill matches the
-- issuer's name until slice 9 builds an issuer id (spec 2.12). A borrowed industry is not a printed one.
with filled as (
    select accession, context_id, cik, report_date, issuer, industry_filled, industry_fill_source, fill_from_accession
    from {{ ref('int_industry_read') }}
    where industry_fill_source in ('issuer_same_filing', 'issuer_other_filing')
)

, printed as (
    select accession, context_id, cik, report_date, lower(issuer) as issuer_key, industry_text, industry_rule_id
    from {{ ref('int_industry_read') }}
    where industry_text is not null and issuer is not null
)

select
    f.accession
    , f.context_id
    , f.cik
    , f.report_date
    , f.issuer
    , f.industry_filled
    , f.industry_fill_source
    , f.fill_from_accession
    , d.accession as donor_accession
    , d.context_id as donor_context_id
    , d.report_date as donor_report_date
    , d.industry_text as donor_industry_text
    , d.industry_rule_id as donor_rule_id
from filled f
join printed d on d.cik = f.cik and d.accession = f.fill_from_accession and d.issuer_key = lower(f.issuer)
