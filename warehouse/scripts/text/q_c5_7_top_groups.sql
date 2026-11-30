-- C5 (fix round 1): the ten largest groups by positions (positions_after summed) over the cleaned rows, with one example (the key with the most positions)
with g as (
  select kind, field, cik, coalesce(difference_kind, '-') as dk, values_before, values_after, count(*) as keys, sum(positions_after) as positions
  from int_text_class_freshness group by all order by positions desc limit 10),
e as (
  select x.kind, x.field, x.cik, coalesce(x.difference_kind, '-') as dk, x.values_before, x.values_after, arg_max(x.key_text, x.positions_after) as example_key, arg_max(x.report_date, x.positions_after) as example_quarter
  from int_text_class_freshness x group by all)
select g.cik, g.kind, g.field, g.dk, g.keys, g.positions, e.example_quarter, left(e.example_key, 80) as example_key, left(g.values_before, 60) as before, left(g.values_after, 70) as after
from g join e using (kind, field, cik, dk, values_before, values_after) order by g.positions desc
