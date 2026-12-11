-- Finds the printed tables that end a schedule but hold no position row (read-layer defects 1a, 2026-12-01). One row
-- per (accession, table_index). int_page_table counts them as schedule tables.
--
-- Case: one fund's 10-Q for 2023-09-30 prints the last issuer subtotal, the last industry subtotal and the fund's
-- "Total Investments" row in a table of their own (table 58) after the schedule's last position. That table holds no
-- position row, so without this model it is not a schedule table and the three rows are never read.
--
-- A trailing table is a printed table that
--   - holds no position row (int_page_position placement_status one_row);
--   - directly follows a table that does (table_index exactly one above it; a printed table between them breaks it);
--   - has at least one row with a visible, non-nil investment fair-value fact (seed concept_map field fair_value);
--   - and every context of those fair-value facts has role aggregate (int_source_row).
-- Only one table directly after a position table is taken; a second trailing table after it is not (none measured).
-- Measured 2026-12-01 on 77 filings: one table qualifies (the case above). Tables of aggregate rows two or more tables
-- after a schedule (four filings of the same fund, and one other fund's filings from 2025-03-31) and the comparative or
-- affiliate tables directly after a schedule (mixed roles) are not taken.
with position_table as (
    select distinct accession, table_index
    from {{ ref('int_page_position') }}
    where placement_status = 'one_row'
)

-- the table directly after each position table, when it is not a position table itself (narrowed first: the fact
-- tables are large)
, next_table as (
    select pt.accession, pt.table_index + 1 as table_index
    from position_table pt
    where not exists (
        select 1 from position_table x where x.accession = pt.accession and x.table_index = pt.table_index + 1)
)

, next_row as (
    select dr.accession, dr.table_index, dr.row_index
    from {{ ref('stg_filed_document_row') }} dr
    semi join next_table n on n.accession = dr.accession and n.table_index = dr.table_index
)

, fair_value_fact as (
    select r.accession, r.table_index, sr.role
    from next_row r
    join {{ ref('stg_filed_fact_placement') }} p on p.accession = r.accession and p.row_index = r.row_index
    join {{ ref('stg_filed_fact') }} f on f.accession = p.accession and f.fact_id = p.fact_id
    join {{ ref('concept_map') }} cm
        on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
    left join {{ ref('int_source_row') }} sr on sr.accession = p.accession and sr.context_id = p.context_id
    where not p.in_hidden and not coalesce(f.is_nil, false)
)

select accession, table_index
from fair_value_fact
group by 1, 2
having bool_and(coalesce(role, '') = 'aggregate')
