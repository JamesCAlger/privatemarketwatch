-- Final fix wave (ruling 47): for the C9 rate candidates (R2a, R2b, R3a, R3b and their twins), the normalisation action of the row's PIK
-- rate in int_field_corrected (an existing column), per rule, fund and action, with the PIK value range. Shows whether the action
-- fraction_to_percent marks only the 0.48 group or most rows.
select k.rule, k.cik, f.action, count(distinct k.accession || '|' || k.context_id) as positions, min(f.value) as pik_min, max(f.value) as pik_max,
       count(distinct k.accession || '|' || k.context_id) filter (where f.value < 1) as pik_below_1
from int_class_value_candidate k
join int_field_corrected f on f.accession = k.accession and f.context_id = k.context_id and f.field = 'pik_rate'
where k.rule like 'R2%' or k.rule like 'R3%'
group by all order by 1, 2, 3
