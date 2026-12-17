-- Footnote statuses slice (2026-12-17; spec section 3): the companies in each filing's own commitments table, current period only. One
-- row per (accession, company_key). NAMES ONLY: no amount is read (a later slice).
-- A filing prints the table more than once (current period, prior period, joint ventures). Taken: the first run of commitments tables,
-- a run being tables at most var commitment_table_gap apart. Evidence that the first run is the current period (checked 2026-12-17): in
-- every filing with a filing for the previous December, the second run's companies equal that December filing's first run (98.5 to 100
-- percent). Three filings of one fund, all of 2024, print the same table twice (same names).
-- A company here has a commitment; that does not say which of its positions is the undrawn one.
with line as (
    select accession, table_index, row_index
        , list_filter(list_transform(cells, x -> trim(x)), x -> x not in ('', '$')) as cells
    from {{ ref('stg_filed_document_row') }}
    where table_index is not null
)

, headed as (
    select accession, table_index, row_index
        , {{ commitment_table_layout("array_to_string(cells, ' | ')") }} as layout
    from line
)

, table_found as (
    select accession, table_index, min(row_index) as header_row, arg_min(layout, row_index) as layout
    from headed
    where layout is not null
    group by 1, 2
)

, stepped as (
    select *, table_index - lag(table_index) over (partition by accession order by table_index) as step
    from table_found
)

, run as (
    select *, sum(case when step > {{ var('commitment_table_gap') }} then 1 else 0 end)
        over (partition by accession order by table_index) as run_no
    from stepped
)

, company as (
    select l.accession, l.row_index, r.layout, l.cells[1] as company_text, {{ commitment_company_key('l.cells[1]') }} as company_key
    from line l
    join run r on r.accession = l.accession and r.table_index = l.table_index
    where r.run_no = 0 and l.row_index > r.header_row and {{ commitment_company_row('r.layout', 'l.cells') }}
)

select
    c.accession
    , any_value(f.cik) as cik
    , any_value(f.document_period_end_date) as report_date
    , c.company_key
    , arg_min(c.company_text, c.row_index) as company_text
    , arg_min(c.layout, c.row_index) as layout
    , min(c.row_index) as first_row_index
from company c
join {{ ref('stg_filed_filing') }} f on f.accession = c.accession
group by c.accession, c.company_key
