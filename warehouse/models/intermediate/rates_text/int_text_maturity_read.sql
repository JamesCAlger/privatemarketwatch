-- Decides the maturity date printed on each position's schedule row (slice 6 S1, 2026-12-14; design note
-- docs/s1_maturity_design.md). One row per position with a printed row (int_page_position placement_status one_row,
-- published or not): (accession, context_id). It decides the page date only; macro rate_reading uses it as the maturity
-- date where no tagged date is read (the tag wins), and int_maturity_precision reads its precision.
--
-- Rule: the global defaults of seeds/field_rule_default.csv with field maturity_date and applies_to printed_column (one
-- today, gd_maturity_date_printed, parameter "Maturity Date"). The column it names in the position's table: a leaf of
-- int_page_column whose header_signature, or the page_signature of whose sub_header_text, equals the page_signature of
-- the parameter (exact, as int_text_reference_rate_read; no pattern on "matur"). When several leaves of the table are
-- named, the leftmost is taken (n_columns_named says how many). A filer printing another header gets column_not_found.
-- cell_text: int_text_cell.text of that column on the position's row (the column's cells joined, footnote marks out).
-- Parse of the trimmed cell text, production's formats (pipeline/bdc_xbrl_html_bridge.py _extract_row_dates):
--   m/d/yyyy   that day, precision day
--   m/yyyy     the last day of that month (production's convention, _last_day), precision month
-- Two-digit years are not read (none on the five funds). A pattern that makes no date (2/30/2027, 13/2028) is not a date.
-- status, the first that applies:
--   column_not_found  no leaf of the position's table is named by the rule (also a table without a header).
--   cell_empty        the named column holds no text on the row.
--   not_applicable    the text is "N/A" (any case).
--   not_a_date        the text is not one of the two formats, or makes no date.
--   out_of_range      a date whose year is below 1950 or 2099 and above (production's bounds; 2099 is its perpetual
--                     sentinel): value_date stays null.
--   read              a date inside the bounds.
-- value_date and precision are set exactly when status is read. No production file, value or id is read.
with position as (
    select accession, context_id, cik, report_date, is_published, table_index, row_index
    from {{ ref('int_page_position') }}
    where placement_status = 'one_row'
)

, rule as (
    select rule_id, {{ page_signature('parameter') }} as rule_signature
    from {{ ref('field_rule_default') }}
    where field = 'maturity_date' and applies_to = 'printed_column'
)

, named as (
    select p.accession, p.context_id, r.rule_id, c.col_start, c.column_index
    from position p
    cross join rule r
    join {{ ref('int_page_column') }} c
        on c.accession = p.accession and c.table_index = p.table_index
        and (c.header_signature = r.rule_signature
             or (c.sub_header_text is not null and {{ page_signature('c.sub_header_text') }} = r.rule_signature))
)

, picked as (
    select accession, context_id, rule_id, col_start
        , count(*) over (partition by accession, context_id) as n_columns_named
        , row_number() over (partition by accession, context_id order by column_index, rule_id) as rk
    from named
)

, celled as (
    select
        p.*
        , coalesce(k.rule_id, (select min(rule_id) from rule)) as rule_id
        , k.col_start
        , coalesce(k.n_columns_named, 0) as n_columns_named
        , trim(t.text) as cell_text
    from position p
    left join picked k on k.accession = p.accession and k.context_id = p.context_id and k.rk = 1
    left join {{ ref('int_text_cell') }} t
        on t.accession = p.accession and t.row_index = p.row_index and t.col_start = k.col_start
)

, parsed as (
    select
        *
        , case
            when regexp_full_match(coalesce(cell_text, ''), '\d{1,2}/\d{1,2}/\d{4}') then 'day'
            when regexp_full_match(coalesce(cell_text, ''), '\d{1,2}/\d{4}') then 'month'
          end as pattern
        , case
            when regexp_full_match(coalesce(cell_text, ''), '\d{1,2}/\d{1,2}/\d{4}')
                then cast(try_strptime(cell_text, '%m/%d/%Y') as date)
            when regexp_full_match(coalesce(cell_text, ''), '\d{1,2}/\d{4}')
                then last_day(cast(try_strptime('1/' || cell_text, '%d/%m/%Y') as date))
          end as parsed_date
    from celled
)

, statused as (
    select
        *
        , case
            when col_start is null then 'column_not_found'
            when coalesce(cell_text, '') = '' then 'cell_empty'
            when upper(cell_text) = 'N/A' then 'not_applicable'
            when parsed_date is null then 'not_a_date'
            when year(parsed_date) < 1950 or year(parsed_date) >= 2099 then 'out_of_range'
            else 'read'
          end as status
    from parsed
)

select
    accession
    , context_id
    , cik
    , report_date
    , is_published
    , table_index
    , row_index
    , col_start
    , rule_id
    , n_columns_named
    , cell_text
    , case when status = 'read' then parsed_date end as value_date
    , case when status = 'read' then pattern end as precision
    , status
from statused
