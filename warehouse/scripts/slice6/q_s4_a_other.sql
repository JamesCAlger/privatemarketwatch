-- Slice 6 S4 design, part A: the published positions with an unresolved spread that are neither spread_with_pik nor
-- pik_tag_only by their filed tags (q_s4_a_population.sql 'other'): their filed and corrected spread and PIK rows.
-- Read-only.
with u as (
    select accession, context_id, cik, report_date
    from main.int_observation_field
    where field = 'spread' and status_class = 'unresolved'
), f as (
    select accession, context_id
         , any_value(value_filed) filter (where field = 'spread') as spread_filed
         , any_value(value_filed) filter (where field = 'pik_rate') as pik_filed
    from main.int_field_corrected where field in ('spread', 'pik_rate') group by all
)
select u.cik, u.report_date, u.context_id, c.field, c.value_filed, c.value_normalised, c.value, c.status, c.reason
     , c.action, c.rule_id, c.correction_id
from u join f using (accession, context_id)
join main.int_field_corrected c using (accession, context_id)
where not coalesce((f.spread_filed > 0 and f.pik_filed > 0) or (f.spread_filed is null and f.pik_filed > 0), false)
  and c.field in ('spread', 'pik_rate', 'interest_rate')
order by 1, 2, 3, 4
