-- C8 owner list docs/c8_class_constraint_failures.csv (written by scripts/text/l8_export_list.py): the failed rows of constraints K1 to K10
-- (int_text_class_constraint, read side, all quarters) grouped by fund, constraint, the printed text that gave the class (the category rule's
-- text and source) and what is on the row. Positions and quarters over all quarters; fair value in the fund's latest quarter (tagged,
-- normalised). One example with its issuer. A flag, not a finding of error: the class or the numbers may be wrong, or both right.
with f as (
    select k.*, rt.source as rule_source, rt.text_printed
        , (select max(k2.report_date) from int_text_class_constraint k2 where k2.cik = k.cik and k2.constraint_name = 'K1') as fund_latest
    from int_text_class_constraint k
    left join int_class_text_rule rt on rt.rule_id = k.category_rule_id
    where k.result = 'fail'
)
, fv as (
    select accession, context_id, max(value) as fair_value from int_field_normalised where field = 'fair_value' and status = 'normalised' group by 1, 2
)
select d.fund_name as fund, f.cik, f.constraint_name as constraint_id, any_value(f.constraint_in_words) as constraint_in_words
    , f.category, coalesce(f.rule_source || ': ' || f.text_printed, f.category_source) as printed_text_that_gave_the_class
    , regexp_replace(regexp_replace(f.facts_present, '(^|[+])no_lien', ''), '^[+]', '') as on_the_row, coalesce(f.reason, '') as reason
    , count(distinct f.accession || '|' || f.context_id) as positions, count(distinct f.report_date) as quarters
    , min(f.report_date) as first_quarter, max(f.report_date) as last_quarter
    , sum(v.fair_value) filter (where f.report_date = f.fund_latest) as fair_value_latest_quarter
    , min(f.accession || '|' || f.context_id) as example
    , min_by(i.value, f.accession || '|' || f.context_id) as example_issuer
    , 'Is the class right, or are the numbers on the row wrong, or are both right? Nothing is changed by this list.' as question
from f
left join fv v on v.accession = f.accession and v.context_id = f.context_id
left join dim_fund d on d.cik = f.cik
left join int_text_name_read i on i.accession = f.accession and i.context_id = f.context_id and i.part = 'issuer'
group by d.fund_name, f.cik, f.constraint_name, f.category, f.rule_source, f.text_printed, f.category_source, f.facts_present, f.reason
order by f.constraint_name, positions desc, f.cik
