-- Text slice L task L4: label-cut instrument texts of BCRED and HPS that hold none of the twelve core instrument words
-- (class, units, common, preferred, notes, subordinated, interests, shares, stock, series, equity, warrants). Read-only.
select p.text as instr, count(*) as n
from int_label_outcome o
join int_label_part p on p.accession = o.accession and p.context_id = o.context_id and p.part = 'instrument_text'
where o.is_published and o.cik in ('0001803498', '0001838126')
  and not regexp_matches(lower(p.text), '\b(class|units?|common|preferred|notes?|subordinated|interests?|shares?|stock|series|equity|warrants?)\b')
group by 1 order by n desc
