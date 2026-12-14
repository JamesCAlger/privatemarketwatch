-- Slice 6 S6 (2026-12-14): the rate bound check. Per fund and rate field: final values, values outside 0 to 40 (the check), the
-- maximum and minimum, and spreads above 15 (production's bound, C115 and fmt_basis_spread; an owner question), with those spread rows.
-- Read-only.
select 'per field' as part, cik, field, count(*) as values
     , count(*) filter (where value_num < 0 or value_num > 40) as outside_0_40
     , count(*) filter (where field = 'spread' and value_num > 15) as spread_above_15
     , round(min(value_num), 4) as min_value, round(max(value_num), 4) as max_value
     , null as report_date, null as context_id
from int_observation_field
where field in ('interest_rate', 'interest_rate_cash', 'pik_rate', 'spread') and status_class = 'has_value'
group by all
union all
select 'spread above 15', o.cik, o.field, null, null, null, null, round(o.value_num, 4), cast(o.report_date as varchar)
     , o.context_id || ' | ' || coalesce(n.issuer, '') || ' | ' || coalesce(n.instrument_text, '') || ' | ' || coalesce(o.reason, '')
from int_observation_field o
join int_observation n using (accession, context_id)
where o.field = 'spread' and o.status_class = 'has_value' and o.value_num > 15
order by 1, 2, 3
