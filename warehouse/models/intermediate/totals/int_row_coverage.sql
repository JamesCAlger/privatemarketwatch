-- Row coverage (2026-12-01): which blocks hold each published position. One row per published position after corrections
-- (int_row_corrected is_published): (accession, context_id). Sums nothing and decides no membership; it reads
-- int_block_member and int_block_check.
--
-- A block counts here when its membership is determined: status ties, not_tied, partial or empty (int_block_check). A
-- no_membership block holds no member; a line_item block is a printed line.
--
-- coverage        below_total  in at least one determined block whose aggregate level is not 'total' (a section, an
--                              industry or another subtotal)
--                 total_only   in determined blocks of level 'total' only (the fund total, or a schedule total): covered at
--                              the coarsest level only
--                 no_block     in no determined block. Such rows make int_row_coverage_finding.
-- in_tied_block   in at least one block of status ties
-- is_placed       the position is printed on a row of the filing's schedule (int_page_position one_row, or a row a name
--                 correction placed). An unplaced position cannot be a block member, so it is always no_block.
-- fair_value      the corrected fair value when its status is normalised or corrected; else null (counted as no value)
with member as (
    select m.accession, m.member_context_id as context_id
        , bool_or(c.level <> 'total') as in_below_total
        , bool_or(c.status = 'ties') as in_tied_block
        , count(*) as blocks
    from {{ ref('int_block_member') }} m
    join {{ ref('int_block_check') }} c on c.accession = m.accession and c.row_index = m.row_index
    where m.member_kind = 'position'
      and c.status in ('ties', 'not_tied', 'partial', 'empty')
    group by 1, 2
)

, placed as (
    select accession, context_id
    from {{ ref('int_page_position') }}
    where placement_status = 'one_row'
    union
    select accession, context_id
    from {{ ref('int_name_corrected_page_cell') }}
    where row_index is not null
)

select
    r.cik
    , r.report_date
    , r.accession
    , r.context_id
    , case when f.status in ('normalised', 'corrected') then cast(f.value as decimal(38, 10)) end as fair_value
    , p.context_id is not null as is_placed
    , coalesce(m.blocks, 0) as blocks
    , coalesce(m.in_tied_block, false) as in_tied_block
    , case when m.in_below_total then 'below_total'
           when m.context_id is not null then 'total_only'
           else 'no_block' end as coverage
from {{ ref('int_row_corrected') }} r
left join {{ ref('int_field_corrected') }} f
    on f.accession = r.accession and f.context_id = r.context_id and f.field = 'fair_value'
left join member m on m.accession = r.accession and m.context_id = r.context_id
left join placed p on p.accession = r.accession and p.context_id = r.context_id
where r.is_published
