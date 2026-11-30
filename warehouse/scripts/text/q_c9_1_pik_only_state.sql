-- C9 R2: the state of the PIK-only rows in the corrected layer (published positions), by fund, field, action, status and reason,
-- and the class family the class read gives them; plus whether the text read gives an all-in rate or a reference rate on them.
with pos as (select accession, context_id, cik from int_row_corrected where is_published),
f as (
  select c.accession, c.context_id, c.cik, c.field, c.action, c.status, c.reason, c.value
  from int_field_corrected c semi join pos using (accession, context_id)
  where c.field in ('interest_rate', 'spread') and c.reason = 'text_not_read'
)
select f.cik, f.field, f.action, f.status, f.reason, coalesce(cc.family, '(none)') as fam
  , count(*) n
  , count(*) filter (where t.all_in_rate is not null) text_all_in
  , count(*) filter (where t.reference_rate is not null) text_ref
  , count(*) filter (where pk.value is not null) has_pik
from f
left join int_class_position cp using (accession, context_id)
left join class_category cc on cc.value = cp.category
left join int_text_rate_read t using (accession, context_id)
left join (select accession, context_id, value from int_field_corrected where field = 'pik_rate') pk using (accession, context_id)
group by all order by 1, 2, 3, 6
