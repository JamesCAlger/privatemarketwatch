-- Text slice L task L4: the instrument texts the label rule cuts at " - " (published BCRED and HPS positions), those that hold
-- no instrument word (candidates for "a name with a dash in it", such as Cadence - Southwick, Inc.). Read-only.
select right(o.cik, 4) as fund, p.text as instrument_text, count(*) as n, min(i.text) as issuer_example
from int_label_outcome o
join int_label_part p on p.accession = o.accession and p.context_id = o.context_id and p.part = 'instrument_text'
join int_label_part i on i.accession = o.accession and i.context_id = o.context_id and i.part = 'issuer'
where o.is_published and o.cik in ('0001803498', '0001838126')
  and not regexp_matches(lower(p.text), '\b(units?|shares?|notes?|class|warrants?|preferred|stock|interests?|loans?|equity|tranche|common|series|debt|lien|bonds?|membership|participation|securities|certificates?|term|revolver|delayed|draw|subordinated|senior|junior|convertible)\b')
group by 1, 2 order by n desc limit 60
