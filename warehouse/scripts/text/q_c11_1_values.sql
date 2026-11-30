-- C11: the values int_class_corrected holds per field (how the roll-up's undecided and empty are held), with the roll-up status
select c.field, c.value, p.rollup_status, count(*) n
from int_class_corrected c
join int_class_position p on p.accession = c.accession and p.context_id = c.context_id
group by all
order by 1, 4 desc
