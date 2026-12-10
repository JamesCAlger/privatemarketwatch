-- Text slice F task F0b (2026-12-10): with the printed label of each footnote (parser version 4), do the two routes agree?
-- Read only. For the filing of the latest report date of each fund, published (current period) position rows only.
--   page route  the row prints marker (n), and a tagged footnote of the filing has the printed label n
--   tag route   a tagged value of the position is linked to the footnote
-- A filing prints each footnote list twice (current and comparative schedule) with the same numbers, so a label names two
-- footnotes; the page route takes the one the tags link to current-period rows where there is one, else the first in the
-- document. That choice leans on the tags: F1 replaces it by the schedule the list follows (prev_table_index).
-- Output per fund: (row, footnote) pairs found by both routes, by tag only, by marker only; and markers with no tagged footnote
-- of that label (the untagged printed footnotes, or a label misread).
-- Draft measure: marks on the issuer row are not carried to the rows under it, and a position printed on several rows uses one.
with a as (
    select cik, arg_max(accession_number, report_date) as accession from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
      and accession_number in (select accession from int_page_cell)
    group by 1
)

, pos as (
    select distinct a.cik, p.accession, p.context_id, p.row_index
    from int_page_position p join a using (accession)
    where p.row_index is not null and p.is_published
)

, row_mark as (
    select distinct c.accession, c.row_index, m as label
    from int_page_cell_column c
    join a using (accession)
    , unnest(regexp_extract_all(
        case when c.shape = 'footnote_mark' then c.text else regexp_extract(c.text, '((?:\s*\(\s*\d{1,3}\s*\))+)\s*$', 1) end
        , '\(\s*(\d{1,3})\s*\)', 1)) as u (m)
    where c.shape in ('footnote_mark', 'text')
      and exists (select 1 from pos where pos.accession = c.accession and pos.row_index = c.row_index)
)

, tb as (
    select accession, block_index, text, footnote_ids
    from read_parquet('data/filed_v4/*/*/text_block.parquet', hive_partitioning = false, union_by_name = true)
    where accession in (select accession from a)
)

, fn_block as (
    select accession, u.footnote_id, min(block_index) as block_index
    from tb, unnest(footnote_ids) as u (footnote_id) group by all
)

, fn as (
    select n.accession, n.footnote_id, n.footnote_index
        , coalesce(nullif(regexp_extract(n.prefix_text, '^\(?\s*([0-9]{1,3})\s*\)?\.?$', 1), '')
                 , nullif(regexp_extract(coalesce(b.text, ''), '^\(?\s*([0-9]{1,3})\s*\)?\.?$', 1), '')
                 , nullif(regexp_extract(n.text, '^\(\s*([0-9]{1,3})\s*\)', 1), '')) as label
    from read_parquet('data/filed_v4/*/*/footnote.parquet', hive_partitioning = false, union_by_name = true) n
    left join fn_block fb on fb.accession = n.accession and fb.footnote_id = n.footnote_id
    left join tb b on b.accession = n.accession and b.block_index = fb.block_index - 1
    where n.accession in (select accession from a)
)

, tag as (
    select distinct pos.cik, ff.accession, ff.footnote_id, pos.row_index
    from stg_filed_fact_footnote ff
    join stg_filed_fact f on f.accession = ff.accession and f.fact_id = ff.fact_id
    join pos on pos.accession = f.accession and pos.context_id = f.context_id
)

, label_fn as (
    -- one footnote per label for the current period
    select fn.accession, fn.label
        , coalesce(min(fn.footnote_id) filter (where fn.footnote_id in (select footnote_id from tag t where t.accession = fn.accession))
                 , arg_min(fn.footnote_id, fn.footnote_index)) as footnote_id
        , count(*) as footnotes_with_label
    from fn where fn.label is not null group by all
)

, page as (
    select distinct rm.accession, lf.footnote_id, rm.row_index
    from row_mark rm join label_fn lf on lf.accession = rm.accession and lf.label = rm.label
)

, both_routes as (
    select coalesce(t.accession, p.accession) as accession, coalesce(t.footnote_id, p.footnote_id) as footnote_id
        , t.row_index is not null as by_tag, p.row_index is not null as by_page
    from tag t full join page p on p.accession = t.accession and p.footnote_id = t.footnote_id and p.row_index = t.row_index
)

select a.cik
    , (select count(*) from pos where pos.accession = a.accession) as position_rows
    , count(*) filter (where by_tag and by_page) as both
    , count(*) filter (where by_tag and not by_page) as tag_only
    , count(*) filter (where by_page and not by_tag) as marker_only
    , count(distinct footnote_id) filter (where by_tag and by_page) as footnotes_both
    , count(distinct footnote_id) filter (where by_tag) as footnotes_by_tag
    , count(distinct footnote_id) filter (where by_page) as footnotes_by_marker
    , (select count(*) from row_mark rm where rm.accession = a.accession
         and not exists (select 1 from label_fn lf where lf.accession = rm.accession and lf.label = rm.label)) as marks_with_no_tagged_footnote
    , (select count(distinct rm.label) from row_mark rm where rm.accession = a.accession
         and not exists (select 1 from label_fn lf where lf.accession = rm.accession and lf.label = rm.label)) as labels_with_no_tagged_footnote
from a left join both_routes b using (accession)
group by a.cik, a.accession
order by 1
;
with a as (
    select cik, arg_max(accession_number, report_date) as accession from stg_holdings
    where cik in ('0001287750', '0001803498', '0001812554', '0001837532', '0001838126')
      and accession_number in (select accession from int_page_cell)
    group by 1
)
select cik, accession from a order by 1
