-- Slice 6 S1 prep: the class-dependent value candidates by rule and field, and how many sit on a position that has a
-- text_not_read value today (the baseline's codes a to f).
with nr as (
    select distinct f.accession, f.context_id
    from main.int_field_corrected f join main.int_row_corrected r using (accession, context_id)
    where r.is_published and f.status = 'unresolved' and f.reason = 'text_not_read'
)
select c.rule, c.field, count(*) as candidates, count(*) filter (where nr.accession is not null) as on_not_read_position
     , count(distinct c.cik) as funds
from main.int_class_value_candidate c left join nr using (accession, context_id)
group by all order by 1, 2
