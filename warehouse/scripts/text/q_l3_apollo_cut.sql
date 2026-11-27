-- Text slice L task L3: Apollo published labels, how the head was cut (level 1 and level 0 present). Read-only.
select 'apollo published ' || count(*) || ' split ' || count(*) filter (where o.outcome = 'split')
  || ' with_level1 ' || count(*) filter (where exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'heading_text' and p.level = 1))
  || ' with_level0 ' || count(*) filter (where exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'heading_text' and p.level = 0))
  || ' level1_only ' || count(*) filter (where o.outcome = 'split' and not exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'heading_text' and p.level = 0))
  || ' rate_text ' || count(*) filter (where exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'rate_text'))
  || ' maturity_text ' || count(*) filter (where exists (select 1 from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'maturity_text')) as r
from int_label_outcome o where o.is_published and o.cik = '0001837532'
