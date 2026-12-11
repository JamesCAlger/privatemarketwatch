-- What each printed footnote applies to, read from where its number is printed (text slice F task F2d, 2026-12-10; owner
-- 2026-12-10: scope is not asked of a model, it comes from marker placement). One row per footnote of
-- int_footnote_placement: (accession, footnote_key). It reads no footnote text.
--
-- scope, a closed list, from int_footnote_placement.placement:
--   marked_positions  the number is printed on position rows: the footnote applies to those positions (int_position_footnote)
--   section           the number is printed on a heading row: it applies to the positions under that heading
--                     (heading_texts); applying it to them is a later task, nothing is applied here
--   whole_schedule    the number is printed on the header of a name column (the issuer or instrument column of the fund's
--                     label_source rule, int_page_name_rule) and on no row: it is about every investment in the schedule,
--                     with whatever exceptions its text names. The exceptions are in the text, not here.
--   explanation       the number is printed on another column header (cost, interest rate, fair value) or on a total row:
--                     it explains a column or a total and gives no position a status
--   not_in_schedule   the number is printed nowhere in the schedule tables
-- A footnote printed both on rows and on a header is marked_positions (placement takes rows first); also_on_header says so.
-- Global default, no per-filer rule yet: a filer that marks a status on a column header other than a name column would be
-- read as an explanation. The owner reads the whole_schedule and section lists (docs).
with name_column as (
    select distinct cik, issuer_column as header_signature from {{ ref('int_page_name_rule') }} where issuer_column is not null
    union
    select distinct cik, instrument_column from {{ ref('int_page_name_rule') }} where instrument_column is not null
)

, header_column as (
    select p.accession, p.footnote_key, p.cik, u.header_signature
    from {{ ref('int_footnote_placement') }} p
    , unnest(string_split(coalesce(p.header_columns, ''), ', ')) as u (header_signature)
)

, header as (
    select c.accession, c.footnote_key
        , bool_or(n.header_signature is not null) as on_name_column
    from header_column c
    left join name_column n on n.cik = c.cik and n.header_signature = c.header_signature
    group by 1, 2
)

select
    p.accession
    , p.footnote_key
    , p.cik
    , p.report_date
    , p.is_tagged
    , p.label
    , p.placement
    , case p.placement
        when 'position_rows' then 'marked_positions'
        when 'headings' then 'section'
        when 'total_rows' then 'explanation'
        when 'column_headers' then case when coalesce(h.on_name_column, false) then 'whole_schedule' else 'explanation' end
        else 'not_in_schedule'
    end as scope
    , p.placement = 'position_rows' and p.header_tables > 0 as also_on_header
    , p.header_columns
    , p.heading_texts
    , p.marked_positions
    , p.tagged_positions
    , p.list_positions
    , p.tag_share
from {{ ref('int_footnote_placement') }} p
left join header h on h.accession = p.accession and h.footnote_key = p.footnote_key
