-- C9 R2 and R3: every published PIK-only row with the reading withheld (interest_rate unresolved, reason text_not_read, a PIK rate above
-- zero) by fund, class family, whether a reference rate is printed (int_text_rate_read), and the C9 rule key it is a candidate of
-- ('none' = no candidate). Shows which withheld rows no rule reaches.
with pos as (select accession, context_id from int_row_corrected where is_published),
w as (
  select f.accession, f.context_id, f.cik from int_field_corrected f semi join pos using (accession, context_id)
  where f.field = 'interest_rate' and f.status = 'unresolved' and f.reason = 'text_not_read'
),
pk as (select accession, context_id, value from int_field_corrected where field = 'pik_rate'),
fam as (select p.accession, p.context_id, c.family from int_class_position p join class_category c on c.value = p.category),
k as (select accession, context_id, string_agg(distinct rule, '+' order by rule) as rules from int_class_value_candidate where rule similar to 'R[23].*' group by all)
select w.cik, coalesce(fam.family, '(none)') as fam, t.reference_rate is not null as reference_printed, coalesce(k.rules, 'none') as rules
  , count(*) filter (where coalesce(pk.value, 0) > 0) as pik_only_rows, count(*) filter (where coalesce(pk.value, 0) <= 0) as no_pik_value
from w left join pk using (accession, context_id) left join fam using (accession, context_id)
left join int_text_rate_read t using (accession, context_id) left join k using (accession, context_id)
group by all order by 1, 2, 3, 4
