-- C3 owner sheet (docs/c3_class_vocabulary.csv, written by scripts/text/l8_export_list.py). One line per class_text rule.
-- Fix round 1 (review I1, M5): counted by POSITION, with production's ties shown.
--
-- positions: published positions (after corrections, all quarters) whose text matches the rule's key while the rule is in force
--   (a heading counts a position once). fair_value_latest: their fair value in the fund's latest quarter (int_field_corrected).
-- prod_*_top: production's most common value on those positions (fact_observation, published rows; empty counted as '(empty)';
--   positions with no production row left out); on a tie the tied values joined by '/' and tie_* true. prod_*_n: distinct values
--   there, '(empty)' included.
-- Per position, our line's fields are rolled up through int_class_rollup_resolved with the issuer kind THE PAGE gives that position:
--   fund_vehicle where the line's category is fund_interest, or where any class_text rule in force on any of the position's texts
--   (its instrument text or a heading above it) carries issuer_kind fund_vehicle (ruling 11); company otherwise. A field is compared
--   only where our line states it (asset_category where the line has a category; lien_position where it states a lien;
--   instrument_type where it states a type) and the roll-up gives a value (not undecided). A position is compared where it has a
--   production row and at least one field is compared.
-- positions_agree / positions_differ: compared positions where every compared field equals production's value on THAT position /
--   where one differs. positions_differ_company_default: the same with the issuer kind always company unless the category is
--   fund_interest (the reading before ruling 11), for the before-and-after measure.
-- differs_from_production: yes (positions_differ > 0), no (compared, none differ), not_compared (no compared position: no
--   category, lien or type, states_no_class, no production row, or no roll-up). difference: the most common difference on the line's
--   differing positions ("asset_category EQUITY_COMMON vs FUND").
-- The heading key below is a COPY of macro page_heading_key (this file runs outside dbt and cannot call a macro); test
-- class_text_rule_key_matches_printed checks the rules' keys with the macro itself, and the coverage counts match.
-- Agreement with production is consistency, not correctness. Sorted by fund, then positions descending.
with pos as (
    select cik, accession, context_id, report_date from int_row_corrected where is_published
),
lq as (select cik, max(report_date) as lq from pos group by cik),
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
    select r.rule_id, t.cik, t.accession, t.context_id, t.report_date
    from r
    join txt t on t.cik = r.cik and t.source = r.source and t.text_key = r.text_key
        and (r.valid_from is null or t.report_date >= r.valid_from) and (r.valid_to is null or t.report_date <= r.valid_to)
),
page_issuer as (
    select distinct m.accession, m.context_id
    from m join r on r.rule_id = m.rule_id
    where r.issuer_kind = 'fund_vehicle'
),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value'),
f as (
    select cik, accession_number as accession, src_context_id as context_id,
           coalesce(nullif(trim(asset_category_as_read), ''), '(empty)') as cat,
           coalesce(nullif(trim(lien_position_as_read), ''), '(empty)') as lien,
           coalesce(nullif(trim(instrument_type_as_read), ''), '(empty)') as typ
    from fact_observation where is_published
),
roll as (
    select category, lien, read_instrument_type, issuer_kind,
           case when prod_asset_category_status = 'value' then prod_asset_category end as roll_cat,
           case when prod_lien_position_status = 'value' then prod_lien_position end as roll_lien,
           case when prod_instrument_type_status = 'value' then prod_instrument_type end as roll_typ
    from int_class_rollup_resolved where rollup_status in ('complete', 'undecided')
),
pp as (
    select m.rule_id, m.accession, m.context_id, m.report_date, (m.report_date = lq.lq) as is_latest, fv.fair_value,
           f.accession is not null as has_prod, f.cat, f.lien, f.typ,
           x.roll_cat, x.roll_lien, x.roll_typ, y.roll_cat as roll_cat_c, y.roll_lien as roll_lien_c, y.roll_typ as roll_typ_c,
           r.category is not null and x.roll_cat is not null as c1,
           r.lien is not null and x.roll_lien is not null as c2,
           r.instrument_type is not null and x.roll_typ is not null as c3,
           r.category is not null and y.roll_cat is not null as c1c,
           r.lien is not null and y.roll_lien is not null as c2c,
           r.instrument_type is not null and y.roll_typ is not null as c3c
    from m
    join r on r.rule_id = m.rule_id
    join lq on lq.cik = m.cik
    left join fv on fv.accession = m.accession and fv.context_id = m.context_id
    left join f on f.cik = m.cik and f.accession = m.accession and f.context_id = m.context_id
    left join page_issuer pi on pi.accession = m.accession and pi.context_id = m.context_id
    left join roll x on x.category = r.category and x.lien = coalesce(r.lien, '(empty)')
        and x.read_instrument_type = coalesce(r.instrument_type, '(empty)')
        and x.issuer_kind = case when r.category = 'fund_interest' or pi.accession is not null then 'fund_vehicle' else 'company' end
    left join roll y on y.category = r.category and y.lien = coalesce(r.lien, '(empty)')
        and y.read_instrument_type = coalesce(r.instrument_type, '(empty)')
        and y.issuer_kind = case when r.category = 'fund_interest' then 'fund_vehicle' else 'company' end
),
pd as (
    select *,
           has_prod and (c1 or c2 or c3) as compared,
           has_prod and ((c1 and roll_cat <> cat) or (c2 and roll_lien <> lien) or (c3 and roll_typ <> typ)) as differs,
           has_prod and (c1c or c2c or c3c) as compared_c,
           has_prod and ((c1c and roll_cat_c <> cat) or (c2c and roll_lien_c <> lien) or (c3c and roll_typ_c <> typ)) as differs_c,
           concat_ws('; ',
               case when c1 and roll_cat <> cat then 'asset_category ' || roll_cat || ' vs ' || cat end,
               case when c2 and roll_lien <> lien then 'lien ' || roll_lien || ' vs ' || lien end,
               case when c3 and roll_typ <> typ then 'type ' || roll_typ || ' vs ' || typ end) as diff_text
    from pp
),
agg as (
    select rule_id, count(*) as positions, sum(fair_value) filter (where is_latest) as fair_value_latest,
           min(report_date) as first_quarter, max(report_date) as last_quarter,
           count(*) filter (where has_prod) as positions_with_prod,
           count(*) filter (where compared and not differs) as positions_agree,
           count(*) filter (where differs) as positions_differ,
           count(*) filter (where differs_c) as positions_differ_company_default,
           mode(diff_text order by diff_text) filter (where differs) as difference,
           any_value(roll_cat) as rollup_asset_category, any_value(roll_lien) as rollup_lien_position,
           any_value(roll_typ) as rollup_instrument_type
    from pd group by rule_id
),
vals as (
    select rule_id, 'cat' as fld, cat as v, count(*) as n from pp where has_prod group by all
    union all select rule_id, 'lien', lien, count(*) from pp where has_prod group by all
    union all select rule_id, 'typ', typ, count(*) from pp where has_prod group by all
),
tops as (
    select rule_id, fld, string_agg(v, '/' order by v) filter (where n = mx) as top, count(*) filter (where n = mx) > 1 as tie,
           count(*) as dn
    from (select *, max(n) over (partition by rule_id, fld) as mx from vals) group by rule_id, fld
)
select coalesce(d.fund_name, r.cik) as fund, r.cik, r.source, r.text_printed, r.text_key,
       coalesce(agg.positions, 0) as positions, agg.fair_value_latest, agg.first_quarter, agg.last_quarter,
       r.category, r.lien, r.instrument_type, r.issuer_kind, array_to_string(r.under_category, '|') as under_category,
       case when r.states_no_class then 'true' else 'false' end as states_no_class,
       t1.top as prod_asset_category_top, coalesce(t1.dn, 0) as prod_asset_category_n,
       t2.top as prod_lien_top, coalesce(t2.dn, 0) as prod_lien_n,
       t3.top as prod_type_top, coalesce(t3.dn, 0) as prod_type_n,
       case when coalesce(t1.tie, false) or coalesce(t2.tie, false) or coalesce(t3.tie, false) then 'true' else 'false' end as tie,
       coalesce(agg.positions_with_prod, 0) as positions_with_prod,
       agg.rollup_asset_category, agg.rollup_lien_position, agg.rollup_instrument_type,
       coalesce(agg.positions_agree, 0) as positions_agree, coalesce(agg.positions_differ, 0) as positions_differ,
       coalesce(agg.positions_differ_company_default, 0) as positions_differ_company_default,
       case when coalesce(agg.positions_differ, 0) > 0 then 'yes'
            when coalesce(agg.positions_agree, 0) > 0 then 'no'
            else 'not_compared' end as differs_from_production,
       agg.difference,
       case when r.unsure_other is not null then 'true' else 'false' end as unsure, r.unsure_other, r.note, r.rule_id
from r
left join dim_fund d on d.cik = r.cik
left join agg using (rule_id)
left join tops t1 on t1.rule_id = r.rule_id and t1.fld = 'cat'
left join tops t2 on t2.rule_id = r.rule_id and t2.fld = 'lien'
left join tops t3 on t3.rule_id = r.rule_id and t3.fld = 'typ'
order by fund, positions desc, r.source, r.text_key
