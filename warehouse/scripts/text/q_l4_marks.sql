-- Text slice L task L4: bracket shapes inside the issuer and instrument cells of the tables a label_source rule reads (all
-- quarters, cells of the rule's issuer and instrument columns that are not wholly a footnote mark). Per fund and shape:
-- how many cells. Shapes: digit_mark (removed by the seed pattern), letter_mark ('(a)', one or two letters), word_paren
-- (a bracket with a longer text: '(dba X)', '(fka X)', '(Benefytt Technologies, Inc.)'), other. Read-only.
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
, b as (
    select cik, text, unnest(regexp_extract_all(text, '\([^()]*\)')) as br from c
)
select right(cik, 4) as fund
    , case when regexp_full_match(br, '\(\s*\d{1,3}\s*\)') then 'digit_mark'
           when regexp_full_match(br, '\(\s*[A-Za-z]{1,2}\s*\)') then 'letter_mark'
           when regexp_matches(br, '(?i)^\(\s*(dba|fka|f/k/a|d/b/a)\b') then 'dba_fka'
           when regexp_matches(br, '^\(\s*\d') then 'digit_other'
           else 'word_paren' end as shape
    , count(*) as brackets, count(distinct br) as distinct_shapes, min(br) as example
from b group by 1, 2 order by 1, 2
