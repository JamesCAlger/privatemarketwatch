-- C9: per rule (R1, R2, R3, R4) the ten largest groups by (fund, printed text that gave the class), positions over all quarters, the
-- sub-rules in the group, fair value in the fund's latest quarter (millions), and one real example (quarter, issuer, key, value before ->
-- after). Main field rows only (principal_amount, interest_rate, spread).
with k as (
    select *, left(rule, 2) as rule_group from int_class_value_candidate where field in ('principal_amount', 'interest_rate', 'spread')
)
, latest as (select cik, max(report_date) as latest from int_row_corrected where is_published group by cik)
, fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value')
, x as (
    select k.*, d.fund_name as fund, coalesce(rt.source || ': ' || rt.text_printed, cp.category_source) as printed_class_text
        , v.fair_value, k.report_date = l.latest as is_latest, i.value as issuer
    from k
    join latest l on l.cik = k.cik
    left join int_class_position cp on cp.accession = k.accession and cp.context_id = k.context_id
    left join int_class_text_rule rt on rt.rule_id = k.category_rule_id
    left join fv v on v.accession = k.accession and v.context_id = k.context_id
    left join dim_fund d on d.cik = k.cik
    left join int_name_corrected i on i.accession = k.accession and i.context_id = k.context_id and i.field = 'issuer'
)
, g as (
    select rule_group, fund, printed_class_text, string_agg(distinct rule, '+' order by rule) as sub_rules, count(*) as positions
        , round(coalesce(sum(fair_value) filter (where is_latest), 0) / 1e6, 1) as fv_latest_musd
        , arg_min(report_date::varchar || ' ' || coalesce(issuer, '') || ' (' || accession || '|' || context_id || ') '
                  || coalesce(cast(value_before as varchar), 'empty') || ' -> ' || coalesce(cast(value_after as varchar), 'empty'),
                  report_date::varchar || accession || context_id) as example
    from x group by all
)
select * from g qualify row_number() over (partition by rule_group order by positions desc, fund, printed_class_text) <= 10
order by rule_group, positions desc
