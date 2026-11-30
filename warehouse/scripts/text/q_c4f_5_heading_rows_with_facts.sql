-- C4 fix round 1 (review F1, for the page slice): printed rows whose text is a class heading the fund's class_text rules name, but that
-- int_page_heading does not take because the row carries tagged facts (row_fact_count > 0; a heading row needs 0). Per filing: rows,
-- and the texts. A measurement only; nothing is fixed here.
with k as (
    select c.accession, c.row_index, c.row_fact_count, c.text, s.cik, lower(regexp_replace(regexp_replace(regexp_replace(lower(coalesce(c.text, '')), '\(?\s*continued\s*\)?', '', 'g'), '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g')) as key
    from int_page_cell c
    join (select distinct accession, cik from int_page_schedule) s on s.accession = c.accession
    where c.row_fact_count > 0 and c.text is not null
)
select k.cik, k.accession, count(distinct k.row_index) as rows_with_facts, string_agg(distinct k.text, ' | ') as texts
    , min(k.row_index) as first_row
from k
join int_class_text_rule r on r.cik = k.cik and r.source = 'heading' and r.text_key = k.key and (r.category is not null or r.lien is not null or r.instrument_type is not null)
group by 1, 2 order by 1, 2
