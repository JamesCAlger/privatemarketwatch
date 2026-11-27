-- Text slice L task L1, 2026-11-27: published positions whose label ends in a space and 1-2 digits (affiliation segment
-- cut off), and whether the printed issuer cell of the same row (column 0, bracketed footnote marks removed) ends in the
-- same digits: then the number is part of the printed name, not a row number. Own cell only (a carried issuer is not
-- looked up, so Ares and Apollo are partly counted as "no cell"). Read-only.
with p as (
    select pp.cik, pp.report_date, pp.accession, pp.context_id, pp.table_index, pp.row_index
        , regexp_replace(cf.identifier_label, '(?i)\s*\|\s*((non-|no-)?controlled[ /-]*(non-|no-)?affiliat(ed|es)( (issuer|user))?|(non-|no-)?affiliated (issuer|user)).*$', '') as pre
    from int_page_position pp join int_context_feature cf using (accession, context_id)
    where pp.is_published
)
, n as (
    select *, regexp_extract(pre, '\s(\d{1,2})$', 1) as num from p where regexp_matches(pre, '\s\d{1,2}$')
)
, cell as (
    select cc.accession, cc.table_index, cc.row_index
        , trim(regexp_replace(string_agg(cc.text, ' ' order by cc.col_start), '\(\s*\d{1,3}\s*\)', '', 'g')) as c0
    from int_page_cell_column cc
    where cc.column_index = 0 and cc.shape <> 'footnote_mark'
    group by 1, 2, 3
)
select n.cik
    , case when c.c0 is null then 'no own issuer cell'
           when regexp_matches(c.c0, '\s' || n.num || '$') then 'cell ends in the same number'
           else 'cell does not end in it' end as page
    , count(*) as positions, count(distinct n.pre) as labels
    , any_value(right(n.pre, 34)) as example_label, any_value(right(c.c0, 34)) as example_cell
from n left join cell c on c.accession = n.accession and c.table_index = n.table_index and c.row_index = n.row_index
group by 1, 2 order by 1, 2
