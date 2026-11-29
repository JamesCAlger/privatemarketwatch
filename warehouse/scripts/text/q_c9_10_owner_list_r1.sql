-- C9 owner list docs/c9_r1_principal_on_equity.csv (written by scripts/text/l8_export_list.py): the candidates of rule R1 (sub-rules R1a to
-- R1d; int_class_value_candidate) grouped by fund, sub-rule, category, the printed text that gave the class (the category rule's source and
-- text; 'label' where the class came from the label fallback), class_basis and the cmp_amount cause of the principal today. Positions and
-- quarters over all quarters; fair value (corrected) in the fund's latest quarter; one example with its quarter, issuer, key and the
-- principal before and after. The same query with another rule prefix gives the R2, R3 and R4 lists (q_c9_11 to q_c9_13).
with k as (
    select * from int_class_value_candidate
    where rule like 'R1%' and field in ('principal_amount', 'interest_rate', 'spread')
)
, latest as (select cik, max(report_date) as latest from int_row_corrected where is_published group by cik)
, fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value')
, cmpx as (
    select accession, context_id, field, outcome || coalesce(' / ' || cause || coalesce('|' || cause_detail, ''), '') as cmp_now
    from cmp_amount where basis = 'published'
    union all
    select accession, context_id, field, outcome || coalesce(' / ' || cause || coalesce('|' || cause_detail, ''), '') from cmp_rate where basis = 'published'
)
, x as (
    select k.*, d.fund_name as fund
        , coalesce(rt.source || ': ' || rt.text_printed, cp.category_source) as printed_class_text
        , coalesce(c.cmp_now, 'not compared') as cmp_now
        , v.fair_value, k.report_date = l.latest as is_latest
        , i.value as issuer
    from k
    join latest l on l.cik = k.cik
    left join int_class_position cp on cp.accession = k.accession and cp.context_id = k.context_id
    left join int_class_text_rule rt on rt.rule_id = k.category_rule_id
    left join cmpx c on c.accession = k.accession and c.context_id = k.context_id and c.field = k.field
    left join fv v on v.accession = k.accession and v.context_id = k.context_id
    left join dim_fund d on d.cik = k.cik
    left join int_name_corrected i on i.accession = k.accession and i.context_id = k.context_id and i.field = 'issuer'
)
select fund, cik, rule as sub_rule, category, printed_class_text, class_basis, field, cmp_now as cmp_outcome_and_cause_now
    , count(*) as positions, count(distinct report_date) as quarters, min(report_date) as first_quarter, max(report_date) as last_quarter
    , sum(fair_value) filter (where is_latest) as fair_value_latest_quarter
    , arg_min(coalesce(cast(value_before as varchar), 'empty') || ' -> ' || coalesce(cast(value_after as varchar), 'empty'),
              report_date::varchar || accession || context_id) as example_before_after
    , min(report_date::varchar || ' ' || coalesce(issuer, '') || ' (' || accession || '|' || context_id || ')') as example
from x
group by all
order by sub_rule, positions desc, cik, printed_class_text
