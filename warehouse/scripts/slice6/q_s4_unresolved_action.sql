-- Slice 6 S4 design: the unresolved rate values of int_observation_field, by the action int_field_corrected names
-- for them (the action decides which printed input is waited for, seed action_field.unread_input), per fund.
-- Positions with a pending class value candidate (int_class_value_candidate, any rule key) are counted apart.
-- Read-only.
with u as (
    select o.accession, o.context_id, o.cik, o.field, o.reason
    from main.int_observation_field o
    where o.status_class = 'unresolved' and o.field in ('interest_rate', 'interest_rate_cash', 'spread')
), a as (
    select accession, context_id, field, action, rule_id from main.int_field_corrected
    where field in ('interest_rate', 'interest_rate_cash', 'spread')
), cand as (
    select accession, context_id, field, string_agg(distinct rule, ';' order by rule) as cand_rules
    from main.int_class_value_candidate group by all
)
select u.field, u.reason, a.action, u.cik, coalesce(c.cand_rules, '-') as candidate_rules, count(*) as n_values
from u
left join a using (accession, context_id, field)
left join cand c using (accession, context_id, field)
group by all
order by 1, 2, 3, 4, 5
