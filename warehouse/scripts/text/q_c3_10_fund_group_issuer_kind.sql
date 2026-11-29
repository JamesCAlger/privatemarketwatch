-- C3 fix round 1 (item 2): the "equity against FUND" difference re-measured with the issuer kind the page now states (ruling 11).
-- Positions where an instrument-text rule of category common_equity, equity_unspecified or preferred_equity applies and production
-- holds asset_category FUND. For each: does any class_text rule on the position's texts (instrument or heading) carry issuer_kind
-- fund_vehicle; production's exposure_type; our rolled asset_category and exposure_type with the issuer kind company (before) and with
-- the page's issuer kind (after). The roll-up seed is unchanged: equity in a fund vehicle rolls up to EQUITY_COMMON / EQUITY_PREFERRED
-- either way, and to exposure FUND only with a fund-vehicle issuer. Per fund. The heading key is a copy of macro page_heading_key.
with pos as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
r as (select * from int_class_text_rule),
txt as (
    select p.cik, p.accession, p.context_id, p.report_date, 'instrument_text' as source, lower(n.value) as text_key
    from pos p join int_name_corrected n on n.accession = p.accession and n.context_id = p.context_id
    where n.field = 'instrument_text' and n.is_published and n.value is not null and trim(n.value) <> ''
    union
    select p.cik, p.accession, p.context_id, p.report_date, 'heading',
           regexp_replace(regexp_replace(regexp_replace(lower(coalesce(h.text, '')), '\(?\s*continued\s*\)?', '', 'g'),
                          '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g')
    from pos p join int_position_heading h on h.accession = p.accession and h.context_id = p.context_id
),
m as (
    select r.rule_id, r.source, r.category, r.lien, r.instrument_type, r.issuer_kind, t.cik, t.accession, t.context_id
    from r join txt t on t.cik = r.cik and t.source = r.source and t.text_key = r.text_key
        and (r.valid_from is null or t.report_date >= r.valid_from) and (r.valid_to is null or t.report_date <= r.valid_to)
),
page_issuer as (select distinct accession, context_id from m where issuer_kind = 'fund_vehicle'),
f as (
    select cik, accession_number as accession, src_context_id as context_id, asset_category_as_read as cat,
           coalesce(nullif(trim(exposure_type), ''), '(empty)') as exposure
    from fact_observation where is_published
),
eq as (
    select m.*, f.exposure, pi.accession is not null as page_fund_vehicle
    from m join f on f.cik = m.cik and f.accession = m.accession and f.context_id = m.context_id
    left join page_issuer pi on pi.accession = m.accession and pi.context_id = m.context_id
    where m.source = 'instrument_text' and m.category in ('common_equity', 'equity_unspecified', 'preferred_equity') and f.cat = 'FUND'
),
rolled as (
    select eq.*, c.prod_asset_category as cat_before, c.prod_exposure_type as exposure_before,
           a.prod_asset_category as cat_after, a.prod_exposure_type as exposure_after
    from eq
    join int_class_rollup_resolved c on c.category = eq.category and c.lien = coalesce(eq.lien, '(empty)')
        and c.read_instrument_type = coalesce(eq.instrument_type, '(empty)') and c.issuer_kind = 'company'
    join int_class_rollup_resolved a on a.category = eq.category and a.lien = coalesce(eq.lien, '(empty)')
        and a.read_instrument_type = coalesce(eq.instrument_type, '(empty)')
        and a.issuer_kind = case when eq.page_fund_vehicle then 'fund_vehicle' else 'company' end
)
select cik, count(*) as positions_prod_fund,
       count(*) filter (where page_fund_vehicle) as page_states_fund_vehicle,
       count(*) filter (where cat_before = 'FUND') as asset_category_agree_before,
       count(*) filter (where cat_after = 'FUND') as asset_category_agree_after,
       count(*) filter (where exposure_before = exposure) as exposure_agree_before,
       count(*) filter (where exposure_after = exposure) as exposure_agree_after,
       string_agg(distinct exposure, '/') as prod_exposure_values
from rolled group by cik order by cik
