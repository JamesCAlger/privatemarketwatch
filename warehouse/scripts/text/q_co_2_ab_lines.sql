-- Owner rulings of 2026-11-30, rulings A and B, MEASURE FIRST: every class_text rule whose category is debt_unspecified and whose type is
-- revolver or delayed_draw, or whose printed text names a revolver, revolving commitment or delayed draw (or "(DD)"), with its positions
-- (int_class_text_coverage) and the published positions whose category, lien or type rule is that rule (int_text_class_read, read side).
with r as (
    select rule_id, cik, source, text_key, text_printed, category, lien, instrument_type, issuer_kind
    from int_class_text_rule
    where (category = 'debt_unspecified' and instrument_type in ('revolver', 'delayed_draw'))
       or lower(text_printed) like '%revolv%' or lower(text_printed) like '%delayed draw%' or lower(text_printed) like '%(dd)%'
),
cov as (select cik, source, text_key, sum(positions) as positions from int_class_text_coverage group by all),
pub as (
    select rule_id, count(distinct accession || '|' || context_id) as published_positions_using_rule
    from (
        select heading_rule_id as rule_id, accession, context_id from int_text_class_read where is_published and heading_rule_id is not null
        union all
        select cell_rule_id, accession, context_id from int_text_class_read where is_published and cell_rule_id is not null
    ) group by 1
)
select r.cik, r.source, r.text_printed, r.category, coalesce(r.lien, '') as lien, coalesce(r.instrument_type, '') as instrument_type
    , r.rule_id, cov.positions as coverage_positions, pub.published_positions_using_rule
from r
left join cov on cov.cik = r.cik and cov.source = r.source and cov.text_key = r.text_key
left join pub on pub.rule_id = r.rule_id
order by r.category, r.cik, r.source, r.text_printed
