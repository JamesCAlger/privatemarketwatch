-- Final fix wave (ruling 50): positions whose issuer kind is fund_vehicle (a printed text names a fund, joint venture or vehicle) or whose
-- category is fund_interest, per fund, by the text that gave the issuer kind (heading or cell) or the category, the published category and
-- its roll-up (asset category, exposure), with positions and fair value in the fund's latest quarter (int_field_corrected).
with latest as (select cik, max(report_date) as q from int_class_position group by cik),
ik as (
    select s.accession, s.context_id, any_value(s.source || ': ' || r.text_printed) as issuer_kind_text
    from int_text_class_source s join int_class_text_rule r on r.rule_id = s.rule_id
    where s.field = 'issuer_kind' group by 1, 2
),
fv as (select accession, context_id, value from int_field_corrected where field = 'fair_value')
select p.cik, coalesce(ik.issuer_kind_text, '(no issuer-kind text)') as issuer_kind_text, p.category, p.issuer_kind,
    p.prod_asset_category, p.prod_exposure_type, count(*) as positions,
    count(*) filter (where p.report_date = l.q) as positions_latest,
    round(sum(fv.value) filter (where p.report_date = l.q) / 1e6, 1) as fair_value_latest_m
from int_class_position p
join latest l on l.cik = p.cik
left join ik on ik.accession = p.accession and ik.context_id = p.context_id
left join fv on fv.accession = p.accession and fv.context_id = p.context_id
where p.issuer_kind = 'fund_vehicle' or p.category = 'fund_interest'
group by all order by p.cik, positions desc
