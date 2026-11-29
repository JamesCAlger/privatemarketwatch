-- C9: is any class-dependent change already applied upstream? (a) published rate rows whose action is a PIK-only reading
-- (pik_only_is_coupon / pik_only_is_margin) with a value, by fund, field, status, reason and whether a correction set it, with the class
-- family; (b) published equity, fund or structured positions whose principal is empty while a principal fact is filed (value_filed not
-- null), by family, action and reason.
with pos as (select accession, context_id, cik from int_row_corrected where is_published),
fam as (select p.accession, p.context_id, c.family from int_class_position p join class_category c on c.value = p.category)
select 'a_pik_only_reading_published' as part, f.cik, f.field, f.action, f.status, f.reason, f.correction_id is not null as by_correction
  , coalesce(fam.family, '(none)') as fam, count(*) as n_rows
from int_field_corrected f semi join pos using (accession, context_id) left join fam using (accession, context_id)
where f.action in ('pik_only_is_coupon', 'pik_only_is_margin') and f.value is not null
group by all
union all
select 'b_principal_empty_with_filed_fact', f.cik, f.field, f.action, f.status, f.reason, f.correction_id is not null
  , fam.family, count(*)
from int_field_corrected f semi join pos using (accession, context_id) join fam using (accession, context_id)
where f.field in ('principal_amount') and f.value is null and f.value_filed is not null and fam.family in ('equity', 'fund', 'structured')
group by all
order by 1, 2, 3
