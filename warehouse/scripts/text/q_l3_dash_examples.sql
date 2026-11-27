-- Text slice L task L3: examples of BCRED and HPS published labels with ' - ': cut or not, with the parts. Read-only.
select right(o.cik, 4) || ' ' || l.label || ' || ' || coalesce((select string_agg(p.part || '=' || p.text, ' ; ' order by p.part_start) from int_label_part p where p.accession = o.accession and p.context_id = o.context_id), '') as r
from int_label_outcome o join int_label l using (accession, context_id)
where o.is_published and o.cik in ('0001803498', '0001838126') and strpos(l.label, ' - ') > 0
order by random()
