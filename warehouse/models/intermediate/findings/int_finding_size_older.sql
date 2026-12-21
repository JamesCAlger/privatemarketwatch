-- Slice 6 S8 (2026-12-15; plan S8, spec 2.6): the size of every finding of the ten finding sources older than slice 6, one row per
-- finding. It READS the older finding models and their upstream row lists and changes none of them: their ids, seen and columns stay
-- as they were (size is never part of seen or of the id). Read by ledger_finding_size through the size_model key of their entries in
-- macro ledger_finding_sources.
--
-- check               the finding model's name; finding_id its own id (ledger_finding_size prefixes the check)
-- positions           distinct positions of the finding's rows (rows basis); for a block that does not tie, its published members;
--                     null where the finding has no positions (a printed total row, an undescribed layout)
-- latest_report_date  the latest report date on which the finding has a row
-- fair_value_latest   rows basis: the warehouse's own final fair value (int_observation) of the finding's positions on that date (a
--                     position that is not published adds nothing); gap basis: the absolute difference of the block; printed_total
--                     basis: the finding's printed fair value (printed_fair_value, its first row; each finding holds one printed
--                     row at the build of 2026-12-15); largest_unchecked_total basis: the largest filed total
--                     among the finding's blocks on that date (blocks nest, so totals are not added up within a date)
-- fair_value_all      the same summed over every report date
-- size_basis          rows, gap, printed_total or largest_unchecked_total
-- size_null_reason    why there is no size, where there is none (null otherwise)
-- The row lists restate each finding's own grouping (the same keys, macros and upstream models) and are joined back to the finding on
-- its key columns, so a row list can only attach to a finding that exists; test ledger_finding_size_one_per_finding checks that every
-- finding has one size row and test int_finding_size_older_positions_match that the rows give the finding's own position count.
-- Size orders the queue; it is not a measure of error. Reads the warehouse's own models only: no production file, value or id.
-- Slice 7 Part 2 Task 4 (2026-12-18): the row lists (CTEs tr_rows to rc_rows and position_rows) moved verbatim to
-- int_finding_row_older, which ledger_finding_row also reads; this model reads them from there.
with obs as (
    select accession, context_id, fair_value from {{ ref('int_observation') }}
)

, position_rows as (
    select * from {{ ref('int_finding_row_older') }}
)

, position_distinct as (
    select distinct p."check", p.finding_id, p.accession, p.context_id, p.report_date, o.fair_value
    from position_rows p
    left join obs o on o.accession = p.accession and o.context_id = p.context_id
)

, position_latest as (
    select "check", finding_id, max(report_date) as latest_report_date from position_distinct group by all
)

, position_sized as (
    select
        d."check"
        , d.finding_id
        , count(distinct d.accession || '|' || d.context_id) as positions
        , any_value(l.latest_report_date) as latest_report_date
        , coalesce(sum(d.fair_value) filter (where d.report_date = l.latest_report_date), 0) as fair_value_latest
        , coalesce(sum(d.fair_value), 0) as fair_value_all
    from position_distinct d
    join position_latest l on l."check" = d."check" and l.finding_id = d.finding_id
    group by d."check", d.finding_id
)

, position_findings as (
    select 'int_text_rate_finding' as "check", finding_id, cik from {{ ref('int_text_rate_finding') }}
    union all select 'int_text_class_finding', finding_id, cik from {{ ref('int_text_class_finding') }}
    union all select 'int_text_class_constraint_finding', finding_id, cik from {{ ref('int_text_class_constraint_finding') }}
    union all select 'int_text_name_finding', finding_id, cik from {{ ref('int_text_name_finding') }}
    union all select 'int_name_corrected_finding', finding_id, cik from {{ ref('int_name_corrected_finding') }}
    union all select 'int_industry_finding', finding_id, cik from {{ ref('int_industry_finding') }}
    union all select 'int_maturity_page_finding', finding_id, cik from {{ ref('int_maturity_page_finding') }}
    union all select 'int_row_coverage_finding', finding_id, cik from {{ ref('int_row_coverage_finding') }}
)

-- blocks that do not tie (empty, partial): the gap; positions are the published members
, block_gap as (
    select
        'int_block_finding' as "check"
        , finding_id
        , cik
        , member_count - coalesce(members_unpublished, 0) as positions
        , report_date as latest_report_date
        , abs(difference) as fair_value_latest
        , abs(difference) as fair_value_all
        , 'gap' as size_basis
        , case when difference is null then 'the block carries no difference (no counted member value)' end as size_null_reason
    from {{ ref('int_block_finding') }}
    where finding_kind <> 'layout_not_described'
)

-- layouts not described: the totals they leave unchecked, the largest per date (blocks nest: a fund total holds its subtotals)
, layout_block as (
    select
        cik
        , level || '|' || coalesce(array_to_string(list_sort(kinds), '+'), '-') || '|' || coalesce(recognised_by, '-')
            || '|' || label_kind as layout_key
        , report_date
        , max(abs(filed_value)) as largest_total
    from {{ ref('int_block_check') }}
    where status = 'no_membership'
    group by all
)

, layout_size as (
    select
        'int_block_finding' as "check"
        , f.finding_id
        , f.cik
        , cast(null as bigint) as positions
        , max(b.report_date) as latest_report_date
        , max_by(b.largest_total, b.report_date) as fair_value_latest
        , sum(b.largest_total) as fair_value_all
        , 'largest_unchecked_total' as size_basis
        , case when count(b.largest_total) = 0 then 'no filed total on the blocks of the layout' end as size_null_reason
    from {{ ref('int_block_finding') }} f
    left join layout_block b on b.cik = f.cik and b.layout_key = f.layout_key
    where f.finding_kind = 'layout_not_described'
    group by f.finding_id, f.cik
)

-- printed total rows on a context that is not an aggregate: the printed fair value of the rows
, total_row_size as (
    select
        'int_page_total_row_finding' as "check"
        , finding_id
        , cik
        , cast(null as bigint) as positions
        , report_date as latest_report_date
        , abs(printed_fair_value) as fair_value_latest
        , abs(printed_fair_value) as fair_value_all
        , 'printed_total' as size_basis
        , case when printed_fair_value is null then 'the total row prints no fair value' end as size_null_reason
    from {{ ref('int_page_total_row_finding') }}
)

select
    f."check"
    , f.finding_id
    , f.cik
    , s.positions
    , s.latest_report_date
    , s.fair_value_latest
    , s.fair_value_all
    , 'rows' as size_basis
    , case when s.finding_id is null then 'no row of the finding could be listed' end as size_null_reason
from position_findings f
left join position_sized s on s."check" = f."check" and s.finding_id = f.finding_id
union all
select * from block_gap
union all
select * from layout_size
union all
select * from total_row_size
