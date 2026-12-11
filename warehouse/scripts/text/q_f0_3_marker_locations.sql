-- Text slice F task F0 (2026-12-10): where footnote markers are printed, per fund, over every filing with page cells. Read only.
-- A marker is a bracketed number of one to three digits, '(4)', in a cell the page models did not read as a number, a date or a
-- percent (a negative amount '(340)' is shape number and is not counted). Counted by the kind of row (position, heading, total,
-- other) and the place in the row (a cell of its own, the end of a text cell, inside a text cell), with the column's header
-- signature. Statement 2: markers in schedule titles and column headers, which are not cells of a row.
-- Limit: a bracketed number that is part of a name ('Fund (3) LP') counts as a marker here.
with acc as (
    select distinct accession_number as accession, cik from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
)

, cells as (
    select
        a.cik, c.accession, c.row_index, c.header_signature
        , case when c.shape = 'footnote_mark' then 'own_cell'
               when regexp_matches(c.text, '\(\s*\d{1,3}\s*\)\s*$') then 'end_of_text_cell'
               else 'inside_text_cell' end as place
        , len(regexp_extract_all(c.text, '\(\s*\d{1,3}\s*\)')) as n_marks
    from int_page_cell_column c
    join acc a using (accession)
    where c.shape in ('footnote_mark', 'text') and regexp_matches(c.text, '\(\s*\d{1,3}\s*\)')
)

, kinds as (
    select
        c.*
        , case when exists (select 1 from int_page_position p where p.accession = c.accession and p.row_index = c.row_index) then 'position'
               when exists (select 1 from int_page_total_row t where t.accession = c.accession and t.row_index = c.row_index) then 'total'
               when exists (select 1 from int_page_heading h where h.accession = c.accession and h.row_index = c.row_index) then 'heading'
               else 'other' end as row_kind
    from cells c
)

select cik, row_kind, place, header_signature, count(*) as cells, sum(n_marks) as marks, count(distinct accession) as filings
from kinds
group by all
having count(*) >= 20
order by cik, cells desc
;
with acc as (
    select distinct accession_number as accession, cik from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
)

select a.cik, 'schedule_title' as place, count(*) as n, count(*) filter (where regexp_matches(s.title_text, '\(\s*\d{1,3}\s*\)')) as with_marker
    , count(distinct s.accession) filter (where regexp_matches(s.title_text, '\(\s*\d{1,3}\s*\)')) as filings
    , min(s.title_text) filter (where regexp_matches(s.title_text, '\(\s*\d{1,3}\s*\)')) as example
from int_page_schedule s join acc a using (accession)
group by all
union all
select a.cik, 'column_header', count(*), count(*) filter (where regexp_matches(c.header_text, '\(\s*\d{1,3}\s*\)'))
    , count(distinct c.accession) filter (where regexp_matches(c.header_text, '\(\s*\d{1,3}\s*\)'))
    , min(c.header_text) filter (where regexp_matches(c.header_text, '\(\s*\d{1,3}\s*\)'))
from int_page_column c join acc a using (accession)
group by all
order by 1, 2
