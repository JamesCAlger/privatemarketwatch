-- Slice 6 S6a (2026-12-14): the positions the page-against-tag reading rule is meant to reach, before it is built. Rate fields of
-- int_observation_field for every published position whose accepted printed-rate read is printed_wins_over_tag (all-in) or whose
-- interest rate reason is values_differ; with the read's all-in rate, its rule and status, the corrected rows' action and rule.
-- Read-only.
with t as (
    select r.accession, r.context_id from int_text_rate_read r
    semi join (select accession, context_id from int_row_corrected where is_published) p using (accession, context_id)
    where r.all_in_rate_status = 'printed_wins_over_tag'
    union
    select accession, context_id from int_observation_field where field = 'interest_rate' and reason = 'values_differ'
)
select o.cik, o.report_date, o.context_id, o.field, o.value, o.status, o.reason, o.rule_id
     , f.action, f.rule_id as corrected_rule, f.value_filed
     , r.all_in_rate, r.all_in_rate_status, r.all_in_rate_rule_id, r.all_in_rate_grade, r.all_in_rate_tag, r.pik_rate as read_pik
     , r.pik_rate_status
from int_observation_field o
semi join t using (accession, context_id)
left join int_field_corrected f on f.accession = o.accession and f.context_id = o.context_id and f.field = o.field
left join int_text_rate_read r on r.accession = o.accession and r.context_id = o.context_id
where o.field in ('interest_rate', 'interest_rate_cash', 'interest_rate_kind', 'pik_rate')
order by o.cik, o.context_id, o.field
