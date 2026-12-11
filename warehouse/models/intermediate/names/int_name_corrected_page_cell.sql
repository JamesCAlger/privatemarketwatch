-- Text slice L task L11 part B (2026-11-29, controller ruling): the printed row and the page read of issuer and instrument for the positions
-- a correction made published that the read has no row for. One row per (accession, context_id) of every position published after
-- corrections (int_row_corrected is_published) with no row in int_page_name_cell (60 on 2026-11-29: none of them is in int_page_position,
-- whose positions are the role before corrections).
--
-- This model sits AFTER the corrections (it reads int_row_corrected), beside int_name_corrected; the read (int_page_position,
-- int_page_name_cell, int_text_name_read) is unchanged and has no path to it (pytest test_text_models_no_production.py).
--
-- Placement, from the facts of the position's own context (the context int_row_corrected names; for an added row, the context the
-- correction added, whose facts are the position context's):
--   placed_facts, placed_rows  the facts of the context the filed layer places visibly (stg_filed_fact_placement, row_index not null, not
--                  in_hidden), and the distinct printed rows they sit in.
--   placement_basis  fair_value   the fair-value fact the field read reads (macro field_read, the body of int_field_read, run on these
--                                 contexts: field fair_value, status read) is among them
--                    other_facts  it is not (no fair-value fact: the page prints a dash; or not placed): the other visible facts place it
--                    null         no visible fact
--   placement_status  one_row       ALL placed facts of the context sit in one printed row: that row is taken
--                     several_rows  they sit in two or more rows: no row is taken (no guess between them)
--                     not_placed    no visible fact: no row
--   row_index, table_index  the row taken (stg_filed_document_row), null unless one_row.
-- The read of the row: macro page_name_read, the same definition int_page_name_cell uses (column, carry from the nearest issuer row above
-- in the schedule, cut at the rule's separator with the bracket guard). Its columns mean what int_page_name_cell's mean; there are no
-- heading columns (int_position_heading has positions of int_page_position only).
-- Grade: the page rule's grade as the read gives it; int_name_corrected publishes these values graded untested (no label check enters the
-- grade here: the label check is a corrected-basis constraint, int_name_corrected_constraint N4/N5 _corrected).
-- Nothing here says the row is right: it is where the filer's inline document puts the facts. Agreement with the page, the label or a
-- correction is consistency, not correctness. No page was read by a person.
with target as (
    select r.accession, r.context_id, r.cik, r.report_date
    from {{ ref('int_row_corrected') }} r
    anti join {{ ref('int_page_name_cell') }} pc on pc.accession = r.accession and pc.context_id = r.context_id
    where r.is_published
)

, field_read_target as (
    -- the field read (macro field_read, the body of int_field_read) run on these contexts: int_field_read covers the role before
    -- corrections only, so it has no row for them
    {{ field_read("(select accession, context_id, cik, report_date from target)") }}
)

, fair_value_fact as (
    select accession, context_id, fact_id
    from field_read_target
    where field = 'fair_value' and status = 'read' and fact_id is not null
)

, placed as (
    select t.accession, t.context_id, pl.fact_id, pl.row_index
    from target t
    join {{ ref('stg_filed_fact_placement') }} pl on pl.accession = t.accession and pl.context_id = t.context_id
    where pl.row_index is not null and not pl.in_hidden
)

, placed_sum as (
    select p.accession, p.context_id
        , count(distinct p.fact_id) as placed_facts
        , count(distinct p.row_index) as placed_rows
        , min(p.row_index) as row_index
        , bool_or(fv.fact_id is not null) as fair_value_placed
    from placed p
    left join fair_value_fact fv on fv.accession = p.accession and fv.context_id = p.context_id and fv.fact_id = p.fact_id
    group by 1, 2
)

, pos as (
    select
        t.accession
        , t.context_id
        , t.cik
        , t.report_date
        , coalesce(ps.placed_facts, 0) as placed_facts
        , coalesce(ps.placed_rows, 0) as placed_rows
        , case when ps.fair_value_placed then 'fair_value' when ps.placed_facts > 0 then 'other_facts' end as placement_basis
        , case when ps.placed_rows = 1 then 'one_row' when ps.placed_rows > 1 then 'several_rows' else 'not_placed' end
            as placement_status
        , dr.row_index
        , dr.table_index
    from target t
    left join placed_sum ps on ps.accession = t.accession and ps.context_id = t.context_id
    left join {{ ref('stg_filed_document_row') }} dr
        on dr.accession = ps.accession and dr.row_index = ps.row_index and ps.placed_rows = 1
)

, page_read as (
    {{ page_name_read('pos') }}
)

select
    r.*
    , p.placement_status
    , p.placement_basis
    , p.placed_facts
    , p.placed_rows
from page_read r
join pos p on p.accession = r.accession and p.context_id = r.context_id
