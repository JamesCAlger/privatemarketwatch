-- Text slice L task L3: published labels that hold ' - ' and how many the rule cuts there (an instrument_text part), per fund. Read-only.
select right(o.cik, 4) || ' labels ' || count(*) || ' with_dash ' || count(*) filter (where strpos(l.label, ' - ') > 0)
    || ' cut_at_dash ' || count(*) filter (where strpos(l.label, ' - ') > 0 and exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'instrument_text'))
    || ' dash_not_cut ' || count(*) filter (where strpos(l.label, ' - ') > 0 and not exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'instrument_text')) as r
from int_label_outcome o join int_label l using (accession, context_id)
where o.is_published group by o.cik order by o.cik
