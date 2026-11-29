-- C3: the instrument texts printed under a few headings whose class is not plain from the text (industry-level headings that name funds, vehicles or joint ventures), per fund: heading text, instrument text, positions.
with p as (select cik, accession, context_id from int_row_corrected where is_published),
i as (select accession, context_id, value from int_name_corrected where field = 'instrument_text' and is_published)
select p.cik, h.text heading, coalesce(i.value, '(none)') instrument, count(*) n
from p join int_position_heading h using (accession, context_id) left join i using (accession, context_id)
where regexp_matches(lower(h.text), 'investment funds|joint venture|fund finance|cash and cash')
group by all order by p.cik, heading, n desc
