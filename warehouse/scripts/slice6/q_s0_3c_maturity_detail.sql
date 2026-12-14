-- Slice 6 S0 item 3c: (1) formats of the date-shaped maturity cells; (2) published positions with no maturity cell or
-- an N/A cell, by asset category; (3) page date against the maturity already held (tag or correction), where both parse.
with mcol as (
    select accession, table_index, column_index
    from main.int_page_column
    where regexp_matches(lower(coalesce(header_text, '') || ' ' || coalesce(sub_header_text, '')), 'maturity')
), cell as (
    select p.accession, p.context_id, p.cik, c.text, c.shape
    from main.int_page_position p
    left join (main.int_page_cell_column c
               join mcol m on m.accession = c.accession and m.table_index = c.table_index and m.column_index = c.column_index)
      on c.accession = p.accession and c.row_index = p.row_index
    where p.is_published
), cat as (
    select accession, context_id, any_value(value) filter (where field = 'asset_category') as asset_category
    from main.int_class_corrected group by all
), held as (
    select accession, context_id, value_date from main.int_field_corrected where field = 'maturity_date'
)
select '1 format' as part, cik, regexp_replace(text, '[0-9]', '9', 'g') as k1, '' as k2, count(*) as n, any_value(text) as example
from cell where shape = 'date' group by all
union all
select '2 no date cell', cik, coalesce(asset_category, '(none)'), case when text is null then 'no cell' else text end, count(*), ''
from cell left join cat using (accession, context_id) where shape is distinct from 'date' group by all
union all
select '3 page vs held', cik
     , case when h.value_date is null then 'held absent'
            when coalesce(try_strptime(text, '%m/%d/%Y'), try_strptime(text, '%m/%d/%y'), try_strptime(text, '%B %d, %Y'), try_strptime(text, '%b %d, %Y'), try_strptime(text, '%m/%Y'))::date is null then 'page not parsed here'
            when coalesce(try_strptime(text, '%m/%d/%Y'), try_strptime(text, '%m/%d/%y'), try_strptime(text, '%B %d, %Y'), try_strptime(text, '%b %d, %Y'), try_strptime(text, '%m/%Y'))::date = h.value_date then 'equal'
            else 'differ' end
     , '', count(*), ''
from cell left join held h using (accession, context_id) where shape = 'date' group by all
order by 1, 2, 5 desc
