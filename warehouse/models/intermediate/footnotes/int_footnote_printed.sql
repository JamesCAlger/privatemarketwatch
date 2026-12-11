-- The printed footnotes of a filing, with the number printed in front of each (text slice F task F1, 2026-12-10).
-- One row per printed footnote: (accession, footnote_key). Tagged or not: a footnote the filer printed without a tag is
-- here too, because a marker on a position row can point at it.
--
-- footnote_key   the tag's id (stg_filed_footnote.footnote_id) for a tagged footnote; 'block:<block_index>' for an
--                untagged one (the text block that holds it).
-- label          the printed number, an integer. Only numbered footnotes are rows: a footnote lettered '(a)' or starred
--                belongs to another table's notes and is not read here (counted in int_footnote_label_gap).
-- label_source   where the number was read, a closed list, tried in this order for a tagged footnote:
--   prefix          the text printed before the footnote in its own block is exactly a number ('(9)')
--   block_before    the text block just before the footnote's first block is exactly a number (number and text in two blocks)
--   text_start      the tagged text itself starts with a bracketed number ('(32)Investment was on ...')
--   prefix_start    the text before the footnote in its block starts with a bracketed number and goes on (the tag starts
--                   inside the footnote's first word or sentence)
--   block_start     the footnote's own text block starts with a bracketed number (the tag starts so far into the
--                   paragraph that the stored prefix, its last 400 characters, no longer holds the number)
--                and for an untagged one:
--   untagged_block  a text block with no tagged footnote that starts with a bracketed number followed by text
--   untagged_pair   a text block that is exactly a number, followed by a text block with no tagged footnote (its text)
-- family, family_key  the wording family of the text (macro footnote_family, frozen in task F2a) and its md5: what a footnote
--                rule is keyed on.
-- order_key      position in the document (the text block index; a tagged footnote in no text block takes the block of the
--                tagged footnote before it), with footnote_index as tie-break. Used only to order footnotes.
-- position_table_before  table_index of the last table holding a position row (int_page_position) that starts before the
--                footnote; null if none.
-- list_seq       the footnote list the row belongs to: footnotes in document order form one list until the number goes
--                DOWN, or a second (1) follows a (1): a new list restarts its numbering. A table inside a list does not
--                end it (one fund prints a table of positions in the middle of its schedule's notes). A filing prints
--                one list after each schedule (current period, comparative period, a joint venture's), and other
--                numbered notes elsewhere; each is its own list. Nothing here says which list is a schedule's:
--                int_footnote_mark takes the first list that ends after the position's table.
-- An untagged row is dropped where its list has a tagged footnote of the same number (the same footnote, seen twice: the
-- tag sits in an inner block and the outer block repeats the text).
-- An untagged block that starts with '(1)' is not always a footnote (an enumeration in the notes reads the same). Such a
-- block is harmless unless it lands in the list right after a schedule; int_position_footnote counts the untagged links.
-- Nothing about a fund is written here. Agreement between routes is consistency, not correctness; no page was read by a person.
with filing as (
    select accession, cik, document_period_end_date as report_date from {{ ref('stg_filed_filing') }}
)

, block as (
    select
        accession, block_index, prev_table_index, text, footnote_ids
        -- a block that is exactly a bracketed number; a bare '42' is a page number, not a footnote number
        , nullif(regexp_extract(text, '^\(\s*([0-9]{1,3})\s*\)$', 1), '') as bare_label
        , nullif(regexp_extract(text, '^\(\s*([0-9]{1,3})\s*\)\s*\S', 1), '') as lead_label
        , lead(len(footnote_ids)) over (partition by accession order by block_index) as next_footnotes
        , lead(text) over (partition by accession order by block_index) as next_text
        , lead(prev_table_index) over (partition by accession order by block_index) as next_prev_table_index
    from {{ ref('stg_filed_text_block') }}
)

, footnote_block as (
    select accession, u.footnote_id, min(block_index) as block_index
    from {{ ref('stg_filed_text_block') }}, unnest(footnote_ids) as u (footnote_id)
    group by 1, 2
)

, tagged as (
    select
        n.accession
        , n.footnote_id as footnote_key
        , n.footnote_id
        , fb.block_index
        , n.footnote_index
        , n.prev_table_index
        , n.text
        , nullif(regexp_extract(n.prefix_text, '^\(?\s*([0-9]{1,3})\s*\)?\.?$', 1), '') as from_prefix
        , b.bare_label as from_block_before
        , nullif(regexp_extract(n.text, '^\(\s*([0-9]{1,3})\s*\)', 1), '') as from_text
        , nullif(regexp_extract(n.prefix_text, '^\(\s*([0-9]{1,3})\s*\)', 1), '') as from_prefix_start
        , case when n.prefix_length > 0 then own.lead_label end as from_block_start
    from {{ ref('stg_filed_footnote') }} n
    left join footnote_block fb on fb.accession = n.accession and fb.footnote_id = n.footnote_id
    left join block b on b.accession = n.accession and b.block_index = fb.block_index - 1
    left join block own on own.accession = n.accession and own.block_index = fb.block_index
)

, entry as (
    select
        accession, footnote_key, footnote_id, text, prev_table_index, footnote_index
        , cast(coalesce(from_prefix, from_block_before, from_text, from_prefix_start, from_block_start) as integer) as label
        , case when from_prefix is not null then 'prefix' when from_block_before is not null then 'block_before'
               when from_text is not null then 'text_start' when from_prefix_start is not null then 'prefix_start'
               when from_block_start is not null then 'block_start' end
            as label_source
        , coalesce(block_index, last_value(block_index ignore nulls) over (
            partition by accession order by footnote_index rows between unbounded preceding and current row)) as order_block
    from tagged
    union all
    select
        accession, 'block:' || block_index, null, text, prev_table_index, null
        , cast(lead_label as integer), 'untagged_block', block_index
    from block
    where lead_label is not null and len(footnote_ids) = 0
    union all
    select
        accession, 'block:' || (block_index + 1), null, next_text, next_prev_table_index, null
        , cast(bare_label as integer), 'untagged_pair', block_index + 1
    from block
    where bare_label is not null and len(footnote_ids) = 0 and next_footnotes = 0
      -- the next block is text, not another number
      and not regexp_matches(next_text, '^\(\s*[0-9]{1,3}\s*\)$')
)

, position_table as (
    select distinct accession, table_index from {{ ref('int_page_position') }} where table_index is not null
)

, placed as (
    select
        e.accession, e.footnote_key, e.footnote_id, e.text, e.prev_table_index, e.footnote_index, e.label, e.label_source
        , e.order_block
        , max(t.table_index) as position_table_before
    from entry e
    left join position_table t on t.accession = e.accession and t.table_index <= e.prev_table_index
    where e.label is not null
    group by all
)

, ordered as (
    select
        p.*
        , lag(p.label) over w as previous_label
        , row_number() over w as seq_in_filing
    from placed p
    window w as (partition by p.accession order by p.order_block, coalesce(p.footnote_index, -1), p.footnote_key)
)

, listed as (
    select
        o.*
        , sum(case when o.seq_in_filing = 1 or o.label < o.previous_label
                     or (o.label = 1 and o.previous_label = 1) then 1 else 0 end) over (
            partition by o.accession order by o.seq_in_filing rows between unbounded preceding and current row) as list_seq
    from ordered o
)

select
    o.accession
    , o.footnote_key
    , f.cik
    , f.report_date
    , o.footnote_id
    , o.label
    , o.label_source
    , o.text
    , {{ footnote_family('o.text') }} as family
    , md5({{ footnote_family('o.text') }}) as family_key
    , o.order_block as order_key
    , o.footnote_index
    , o.position_table_before
    , o.list_seq
from listed o
join filing f on f.accession = o.accession
where o.footnote_id is not null
   or not exists (
        select 1 from listed t
        where t.accession = o.accession and t.list_seq = o.list_seq and t.label = o.label and t.footnote_id is not null)
