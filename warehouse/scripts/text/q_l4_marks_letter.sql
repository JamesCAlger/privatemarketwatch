-- Text slice L task L4: the letter-mark and digit_other bracket shapes (q_l4_marks.sql) with a whole cell as an example.
-- Read-only.
with t as (
    select s.accession, s.table_index, s.cik, r.issuer_column, r.instrument_column
    from int_page_schedule s join int_page_name_rule r
      on r.cik = s.cik and r.table_signature = s.table_signature
     and s.report_date >= r.valid_from and (r.valid_to is null or s.report_date <= r.valid_to)
)
, c as (
    select t.cik, cc.text from int_page_cell_column cc join t using (accession, table_index)
    where cc.shape <> 'footnote_mark' and cc.header_signature in (t.issuer_column, t.instrument_column)
)
, b as (select cik, text, unnest(regexp_extract_all(text, '\([^()]*\)')) as br from c)
select right(cik, 4) as fund, br, count(*) as n, min(text) as example_cell
from b
where regexp_full_match(br, '\(\s*[A-Za-z]{1,2}\s*\)') or (regexp_matches(br, '^\(\s*\d') and not regexp_full_match(br, '\(\s*\d{1,3}\s*\)'))
group by 1, 2 order by 1, n desc
