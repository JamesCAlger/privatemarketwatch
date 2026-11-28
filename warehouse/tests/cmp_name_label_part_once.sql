-- cmp_name takes one text per (position, part, level) of int_label_part (the first by position in the label if a part repeated). Today no part
-- repeats for the parts it reads; a repeat would make that choice matter, so it fails here until it is looked at.
select accession, context_id, part, level, count(*) as texts
from {{ ref('int_label_part') }}
where part in ('issuer', 'instrument_text', 'heading_text', 'rate_text', 'maturity_text')
group by 1, 2, 3, 4
having count(*) > 1
