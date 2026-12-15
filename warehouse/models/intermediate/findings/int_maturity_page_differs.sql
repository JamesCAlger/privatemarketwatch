-- Decides which positions' printed maturity contradicts their tagged maturity (slice 6 S1, 2026-12-14; design note
-- docs/s1_maturity_design.md section 5). One row per (accession, context_id, constraint_name). The rows behind
-- int_maturity_page_finding.
--
-- A position is a row here when the tag is read (int_field_read maturity_date status read, a date, not nil) and its
-- printed row (int_text_maturity_read) says otherwise:
--   page_date_differs_from_tag   the page reads a date and it differs from the tag: by day for a day cell; by month for
--                                a month cell (a month cell never contradicts a tag in the same month)
--   page_not_a_date_beside_tag   the page cell is not a date (not_a_date) or a date out of range (out_of_range)
-- The tag wins in the value chain (macro rate_reading); this model only lists the disagreements. "N/A", an empty cell
-- or no column beside a tag are not listed. Reads int_field_read and int_text_maturity_read only: no production file,
-- value or id.
with tag as (
    select accession, context_id, cik, report_date, value_date as tag_date
    from {{ ref('int_field_read') }}
    where field = 'maturity_date' and status = 'read' and not coalesce(is_nil, false) and value_date is not null
)

, page as (
    select accession, context_id, rule_id, cell_text, value_date, precision, status
    from {{ ref('int_text_maturity_read') }}
    where status in ('read', 'not_a_date', 'out_of_range')
)

, joined as (
    select
        t.accession
        , t.context_id
        , t.cik
        , t.report_date
        , t.tag_date
        , p.rule_id as page_rule_id
        , p.cell_text as page_text
        , p.value_date as page_date
        , p.precision as page_precision
        , p.status as page_status
        , case
            when p.status in ('not_a_date', 'out_of_range') then 'page_not_a_date_beside_tag'
            when p.precision = 'day' and p.value_date <> t.tag_date then 'page_date_differs_from_tag'
            when p.precision = 'month' and date_trunc('month', p.value_date) <> date_trunc('month', t.tag_date)
                then 'page_date_differs_from_tag'
          end as constraint_name
    from tag t
    join page p on p.accession = t.accession and p.context_id = t.context_id
)

select * from joined where constraint_name is not null
