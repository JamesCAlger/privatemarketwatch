-- Text slice L task L8 fix round 1: how many name corrections are stored differently from the typed value (trailing footnote marks removed,
-- white space collapsed; int_correction_name.value_typed against value_after), how many are only a mark (rejected value_is_only_a_mark), and
-- the partition of the applied corrections by reason. Read-only.
select 'targets at step text that pass the screen' as measure, null as k, count(*)::varchar as n from int_correction_name
union all
select 'stored value differs from typed (not a withdrawal)', null, count(*)::varchar from int_correction_name where not is_withdrawal and value_typed <> value_after
union all
select '  of which applied', null, count(*)::varchar
from int_correction_name n join int_correction_application a on a.correction_id = n.correction_id and a.accession = n.accession and a.context_id = n.context_id
where not n.is_withdrawal and n.value_typed <> n.value_after and a.outcome = 'applied'
union all
select 'withdrawals', null, count(*)::varchar from int_correction_name where is_withdrawal
union all
select 'outcome rejected value_is_only_a_mark', null, count(*)::varchar from int_correction_application where reason = 'value_is_only_a_mark'
union all
select 'applied by field and reason', a.field, coalesce(a.reason, '(none)') || ' ' || count(*)::varchar from int_correction_application a
where a.step = 'text' and a.outcome = 'applied' group by a.field, a.reason
union all
select 'applied by fund, field and reason', a.cik || ' ' || a.field, coalesce(a.reason, '(none)') || ' ' || count(*)::varchar from int_correction_application a
where a.step = 'text' and a.outcome = 'applied' group by a.cik, a.field, a.reason
union all
select 'applied instrument corrections that are a suffix of the filed label (case ignored)', a.cik, count(*)::varchar
from int_correction_application a join int_label l on l.accession = a.accession and l.context_id = a.context_id
where a.step = 'text' and a.outcome = 'applied' and a.field = 'instrument_description' and a.reason is null
  and lower(l.label_filed) like '%' || lower(a.value_after) group by a.cik
order by 1, 2, 3
