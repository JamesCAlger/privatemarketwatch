-- C5: the ten largest groups by positions (positions_after summed) per kind and field, with one example each
with g as (
  select kind, field, cik, values_before, values_after, count(*) as keys, sum(positions_after) as positions, min_by(key_text, positions_after) as ex_key, min(report_date) as ex_q
  from int_text_class_freshness group by all)
select * from g order by positions desc limit 10
