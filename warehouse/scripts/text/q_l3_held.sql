-- Text slice L task L3: the contexts int_label holds a trailing number for, with their parts and whether a name part keeps the number. Read-only.
select l.report_date || ' held=' || l.row_number_held || ' | ' || l.label || ' || ' || (select string_agg(p.part || '=' || p.text, ' ; ' order by p.part_start) from int_label_part p where p.accession = l.accession and p.context_id = l.context_id) as r
from int_label l where l.row_number_held is not null order by l.report_date, l.label
