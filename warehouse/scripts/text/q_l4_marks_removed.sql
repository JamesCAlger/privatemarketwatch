-- Text slice L task L4: footnote marks the seed pattern removed from the issuer and instrument cells of published positions'
-- own printed rows (the cells int_page_name_cell reads), by fund and mark shape (digits shown as N). Read-only.
with rc as (
    select n.cik, n.accession, n.row_index, r.issuer_column, r.instrument_column
    from int_page_name_cell n join int_page_name_rule r on r.rule_id = n.rule_id
)
, c as (
    select rc.cik, cc.text from int_page_cell_column cc
    join rc on rc.accession = cc.accession and rc.row_index = cc.row_index
    where cc.shape <> 'footnote_mark' and cc.header_signature in (rc.issuer_column, rc.instrument_column)
)
, m as (select cik, text, unnest(regexp_extract_all(text, '\(\s*\d{1,3}\s*\)')) as mark from c)
select right(cik, 4) as fund, regexp_replace(mark, '\d', 'N', 'g') as shape, count(*) as marks, count(distinct text) as cells
from m group by 1, 2 order by 1, marks desc
