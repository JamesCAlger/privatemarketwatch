-- C9: candidates per rule key and fund: positions over all quarters, positions and fair value in the fund's latest quarter (the latest
-- report date with a published position), candidate rows, and positions per class_basis. Fair value is the corrected fair value.
with pos as (select accession, context_id, cik, report_date from int_row_corrected where is_published),
latest as (select cik, max(report_date) as latest from pos group by cik),
fv as (select accession, context_id, value as fair_value from int_field_corrected where field = 'fair_value'),
c as (
  select distinct k.rule, k.cik, k.accession, k.context_id, k.report_date, k.class_basis, fv.fair_value, k.report_date = l.latest as is_latest
  from int_class_value_candidate k join latest l using (cik) left join fv using (accession, context_id)
)
select rule, cik, count(*) as positions, count(*) filter (where is_latest) as positions_latest
  , round(sum(fair_value) filter (where is_latest) / 1e6, 2) as fv_latest_musd
  , count(*) filter (where class_basis = 'label_only') as label_only
  , count(*) filter (where class_basis = 'unsure_rule') as unsure_rule
  , (select count(*) from int_class_value_candidate k2 where k2.rule = c.rule and k2.cik = c.cik) as candidate_rows
from c group by rule, cik
union all
select rule, 'all', count(*), count(*) filter (where is_latest), round(sum(fair_value) filter (where is_latest) / 1e6, 2)
  , count(*) filter (where class_basis = 'label_only'), count(*) filter (where class_basis = 'unsure_rule')
  , (select count(*) from int_class_value_candidate k2 where k2.rule = c.rule)
from c group by rule
order by rule, cik
