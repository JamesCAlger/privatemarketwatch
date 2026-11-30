-- Owner rulings of 2026-11-30, ruling D, MEASURE FIRST (run on base 21c615b6 before any change).
-- Every position published after corrections whose issuer kind is fund_vehicle (int_class_position), per fund, by where the fund vehicle
-- is stated (stated_at: 'section heading' = a heading rule that also states a category, 'industry heading' = a heading rule that states
-- the issuer kind only, 'cell' = the instrument text rule; several joined with '+'; 'none on the page' = label or correction), by
-- issuer_kind_from, category, lien and instrument type; positions over all quarters, and positions and fair value (millions) in the fund's
-- latest quarter (int_field_corrected, field fair_value). would_move: true where ruling D's rule as briefed would set fund_interest
-- (page states the fund vehicle, category equity_unspecified, common_equity or preferred_equity).
with latest as (select cik, max(report_date) as q from int_class_position group by cik),
ik as (
    select s.accession, s.context_id
        , string_agg(distinct case when s.source = 'cell' then 'cell'
                                   when r.category is not null then 'section heading'
                                   else 'industry heading' end, '+' order by 1) as stated_at
    from int_text_class_source s join int_class_text_rule r on r.rule_id = s.rule_id
    where s.field = 'issuer_kind' and s.value = 'fund_vehicle' and s.source in ('cell', 'heading')
    group by 1, 2
),
fv as (select accession, context_id, value from int_field_corrected where field = 'fair_value')
select p.cik, coalesce(ik.stated_at, 'none on the page') as stated_at, p.issuer_kind_from, p.category, coalesce(p.lien, '') as lien
    , coalesce(p.instrument_type, '') as instrument_type
    , (ik.stated_at is not null and p.category in ('equity_unspecified', 'common_equity', 'preferred_equity')) as would_move
    , p.prod_asset_category, p.prod_exposure_type
    , count(*) as positions
    , count(*) filter (where p.report_date = l.q) as positions_latest
    , round(coalesce(sum(fv.value) filter (where p.report_date = l.q), 0) / 1e6, 1) as fair_value_latest_m
from int_class_position p
join latest l on l.cik = p.cik
left join ik on ik.accession = p.accession and ik.context_id = p.context_id
left join fv on fv.accession = p.accession and fv.context_id = p.context_id
where p.issuer_kind = 'fund_vehicle'
group by all
order by p.cik, stated_at, p.category, positions desc
