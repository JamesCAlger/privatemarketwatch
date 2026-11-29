-- Text slice C task C1: the three hard name constraints on real data, per result. N1 and N3 from int_text_name_constraint, N2 from
-- int_name_corrected_constraint (the published basis after corrections). Expected: N1 0 fail of about 177,000; N2 0 of 63,785;
-- N3 0 fail, 1 not applicable.
select 'int_text_name_constraint' as model, constraint_name, result, count(*) as n
from int_text_name_constraint
where constraint_name in ('N1_label_rebuild', 'N3_page_part_source')
group by all
union all
select 'int_name_corrected_constraint', constraint_name, result, count(*)
from int_name_corrected_constraint
where constraint_name = 'N2_issuer_present_corrected'
group by all
order by 1, 2, 3
