-- Where the number of each printed footnote is printed in its schedule, and how far the filer's tags reach (text slice F task
-- F1, 2026-12-10). One row per printed footnote that is tagged or belongs to a schedule's list: (accession, footnote_key).
-- This is the evidence for a footnote's scope; it decides no scope and no status (task F2 does).
--
-- Markers are bracketed numbers of one to three digits, resolved in the list of the table they are printed in
-- (int_footnote_table_list), in four places:
--   position_rows   on the printed row of a published position (int_footnote_mark; marked_positions, and
--                   issuer_row_only_positions: positions that carry the number only through their issuer's row)
--   column_headers  in a column header or sub-header of a schedule table (header_columns: the header signatures, which say
--                   what the footnote explains: 'amortizedcost', 'company')
--   headings        in a heading row of a schedule table (heading_rows; heading_texts): the footnote is about the section
--   total_rows      in the label of a printed total row
-- placement: the first of position_rows, headings, total_rows, column_headers that holds the number; 'none' where the
-- number is printed nowhere in the schedule tables (a note the list carries but no row points at, or a list that belongs to
-- no schedule table).
-- tagged_positions: published positions a tagged value of which the filer links to the footnote; list_positions: published
-- positions with a single printed row in the tables of the footnote's list; tag_share = tagged_positions / list_positions.
-- A footnote tagged to nearly every position and marked on a column header is the filer's way of tagging a general note.
with fn as (
    select f.accession, f.footnote_key, f.cik, f.report_date, f.footnote_id, f.label, f.list_seq
    from {{ ref('int_footnote_printed') }} f
    where f.footnote_id is not null
       or exists (select 1 from {{ ref('int_footnote_table_list') }} t where t.accession = f.accession and t.list_seq = f.list_seq)
)

, on_rows as (
    select accession, list_seq, label
        , count(distinct context_id) as marked_positions
        , count(distinct context_id) - count(distinct context_id) filter (where mark_place <> 'issuer_row')
            as issuer_row_only_positions
    from {{ ref('int_footnote_mark') }}
    where list_seq is not null
    group by 1, 2, 3
)

, header_mark as (
    select distinct c.accession, tl.list_seq, cast(u.label as integer) as label, c.table_index, c.header_signature
    from {{ ref('int_page_column') }} c
    join {{ ref('int_footnote_table_list') }} tl on tl.accession = c.accession and tl.table_index = c.table_index
    , unnest(regexp_extract_all(coalesce(c.header_text, '') || ' ' || coalesce(c.sub_header_text, ''), '\(\s*(\d{1,3})\s*\)', 1))
        as u (label)
)

, on_headers as (
    select accession, list_seq, label, count(distinct table_index) as header_tables
        , string_agg(distinct header_signature, ', ' order by header_signature) as header_columns
    from header_mark
    group by 1, 2, 3
)

, heading_mark as (
    select distinct h.accession, tl.list_seq, cast(u.label as integer) as label, h.row_index
        , trim(regexp_replace(h.text, '(\s*\(\s*\d{1,3}\s*\))+\s*$', '')) as heading_text
    from {{ ref('int_page_heading') }} h
    join {{ ref('int_footnote_table_list') }} tl on tl.accession = h.accession and tl.table_index = h.table_index
    , unnest(regexp_extract_all(h.text, '\(\s*(\d{1,3})\s*\)', 1)) as u (label)
)

, on_headings as (
    select accession, list_seq, label, count(*) as heading_rows
        , string_agg(distinct heading_text, ' | ' order by heading_text) as heading_texts
    from heading_mark
    group by 1, 2, 3
)

, on_totals as (
    select t.accession, tl.list_seq, cast(u.label as integer) as label, count(distinct t.row_index) as total_rows
    from {{ ref('int_page_total_row') }} t
    join {{ ref('int_footnote_table_list') }} tl on tl.accession = t.accession and tl.table_index = t.table_index
    , unnest(regexp_extract_all(coalesce(t.printed_label, ''), '\(\s*(\d{1,3})\s*\)', 1)) as u (label)
    group by 1, 2, 3
)

, pos as (
    select p.accession, p.context_id, tl.list_seq
    from {{ ref('int_page_position') }} p
    left join {{ ref('int_footnote_table_list') }} tl on tl.accession = p.accession and tl.table_index = p.table_index
    where p.is_published
)

, list_size as (
    select accession, list_seq, count(*) as list_positions from pos where list_seq is not null group by 1, 2
)

, tagged as (
    select ff.accession, ff.footnote_id, count(distinct p.context_id) as tagged_positions
    from {{ ref('stg_filed_fact_footnote') }} ff
    join {{ ref('stg_filed_fact') }} fa on fa.accession = ff.accession and fa.fact_id = ff.fact_id
    join pos p on p.accession = fa.accession and p.context_id = fa.context_id
    group by 1, 2
)

select
    fn.accession
    , fn.footnote_key
    , fn.cik
    , fn.report_date
    , fn.footnote_id is not null as is_tagged
    , fn.label
    , fn.list_seq
    , case when coalesce(r.marked_positions, 0) > 0 then 'position_rows'
           when coalesce(hd.heading_rows, 0) > 0 then 'headings'
           when coalesce(tr.total_rows, 0) > 0 then 'total_rows'
           when coalesce(ch.header_tables, 0) > 0 then 'column_headers'
           else 'none' end as placement
    , coalesce(r.marked_positions, 0) as marked_positions
    , coalesce(r.issuer_row_only_positions, 0) as issuer_row_only_positions
    , coalesce(hd.heading_rows, 0) as heading_rows
    , hd.heading_texts
    , coalesce(tr.total_rows, 0) as total_rows
    , coalesce(ch.header_tables, 0) as header_tables
    , ch.header_columns
    , coalesce(tg.tagged_positions, 0) as tagged_positions
    , ls.list_positions
    , case when ls.list_positions > 0 then round(coalesce(tg.tagged_positions, 0) / ls.list_positions, 3) end as tag_share
from fn
left join on_rows r on r.accession = fn.accession and r.list_seq = fn.list_seq and r.label = fn.label
left join on_headers ch on ch.accession = fn.accession and ch.list_seq = fn.list_seq and ch.label = fn.label
left join on_headings hd on hd.accession = fn.accession and hd.list_seq = fn.list_seq and hd.label = fn.label
left join on_totals tr on tr.accession = fn.accession and tr.list_seq = fn.list_seq and tr.label = fn.label
left join tagged tg on tg.accession = fn.accession and tg.footnote_id = fn.footnote_id
left join list_size ls on ls.accession = fn.accession and ls.list_seq = fn.list_seq
