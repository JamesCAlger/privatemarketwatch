-- Text slice I task I9 (2026-12-07): the closing summary per fund, all quarters, published positions after corrections.
-- printed = industry_text not null (int_industry_read); filled = industry_filled not null; empty = no industry_filled;
-- checked by route (checked_by: label, member_string, member_rule; only member_string is an independent name test);
-- text_sector = text_gics_sector not null (int_industry_gics); company_sector = company_gics_sector not null
-- (int_industry_company_gics). Read-only.
with r as (
    select cik, accession, context_id, industry_text, industry_filled, grade, checked_by
    from main.int_industry_read
)
, g as (select accession, context_id, text_gics_sector from main.int_industry_gics)
, c as (select accession, context_id, company_gics_sector from main.int_industry_company_gics)
select r.cik
    , count(*) as published
    , count(r.industry_text) as printed
    , count(r.industry_filled) as filled
    , count(*) - count(r.industry_filled) as empty
    , count(*) filter (where r.grade = 'checked') as checked
    , count(*) filter (where r.checked_by = 'label') as checked_label
    , count(*) filter (where r.checked_by = 'member_rule') as checked_member_rule
    , count(*) filter (where r.checked_by = 'member_string') as checked_member_string
    , count(g.text_gics_sector) as text_sector
    , count(c.company_gics_sector) as company_sector
from r
left join g on g.accession = r.accession and g.context_id = r.context_id
left join c on c.accession = r.accession and c.context_id = r.context_id
group by r.cik
order by r.cik
