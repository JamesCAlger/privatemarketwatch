-- Slice 6 S4a build: the published spread of int_observation_field by fund, status, reason and rule id (the rule id shown only for the
-- reasons the S4a build gives, so the table stays short), with values held. Run before and after the build. Read-only.
select cik, status, status_class, reason
     , case when reason in ('printed_total', 'pik_only_no_margin', 'candidate_signed') then rule_id end as rule_id
     , count(*) as n, count(value) as with_value
from int_observation_field
where field = 'spread'
group by all
order by 1, 2, 4, 5
