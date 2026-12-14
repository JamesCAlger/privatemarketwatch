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
with obs as (
    select accession, context_id, fair_value from {{ ref('int_observation') }}
)

-- text rate: the held values and the constraint failures, keyed by the rule key (int_text_rate_finding)
, tr_rows as (
    select f.finding_id, u.accession, u.context_id, u.report_date
    from (
        select cik, constraint_name, rule_id, accession, context_id, report_date from {{ ref('int_text_rate_held') }}
        union all
        select cik, constraint_name, unnest(rule_ids) as rule_id, accession, context_id, report_date
        from {{ ref('int_text_rate_constraint') }} where verdict = 'fail'
    ) u
    left join {{ ref('int_text_rate_rule') }} k on k.rule_id = u.rule_id
    join {{ ref('int_text_rate_finding') }} f
        on f.cik = u.cik and f.constraint_name = u.constraint_name and f.rule_key = coalesce(k.rule_key, u.rule_id)
    where u.rule_id is not null
)

-- text class: the held class values (int_text_class_finding)
, tc_rows as (
    select f.finding_id, h.accession, h.context_id, h.report_date
    from {{ ref('int_text_class_held') }} h
    join {{ ref('int_text_class_finding') }} f
        on f.cik = h.cik and f.constraint_name = h.constraint_name and f.against_rule_key = h.against_rule_key
       and f.held_rule_key = h.held_rule_key
)

-- class constraints: the failed rows (int_text_class_constraint_finding)
, tcc_rows as (
    select f.finding_id, c.accession, c.context_id, c.report_date
    from {{ ref('int_text_class_constraint') }} c
    join {{ ref('int_text_class_constraint_finding') }} f
        on f.cik = c.cik and f.constraint_name = c.constraint_name and f.category_rule_key = c.category_rule_key
    where c.result = 'fail'
)

-- text name: the held name values, keyed as int_text_name_finding keys them
, tn_page_key as (
    {{ name_page_rule_key() }}
)

, tn_label_key as (
    {{ name_label_rule_key() }}
)

, tn_rows as (
    select f.finding_id, h.accession, h.context_id, h.report_date
    from {{ ref('int_text_name_held') }} h
    left join tn_page_key pk on pk.rule_id = h.page_rule_id
    left join tn_label_key lk on lk.rule_id = h.rule_id
    join {{ ref('int_text_name_finding') }} f
        on f.cik = h.cik and f.constraint_name = h.constraint_name
       and f.page_rule_key = case when h.page_rule_id is null then 'none' else coalesce(pk.rule_key, h.page_rule_id) end
       and f.label_rule_key = case when h.rule_id is null then 'none' else coalesce(lk.rule_key, h.rule_id) end
)

-- names after corrections: the failed rows, keyed as int_name_corrected_finding keys them
, nc_rows as (
    select f.finding_id, c.accession, c.context_id, c.report_date
    from {{ ref('int_name_corrected_constraint') }} c
    left join tn_page_key pk on pk.rule_id = c.page_rule_id
    left join tn_label_key ko on ko.rule_id = c.other_rule_id
    left join tn_label_key kc on kc.rule_id = c.covering_rule_id
    left join tn_label_key kv on kv.rule_id = c.value_rule_id
    join {{ ref('int_name_corrected_finding') }} f
        on f.cik = c.cik and f.constraint_name = c.constraint_name
       and f.page_rule_key = case when c.page_rule_id is null then 'none' else coalesce(pk.rule_key, c.page_rule_id) end
       and f.label_rule_key = coalesce(ko.rule_key, kc.rule_key, kv.rule_key, 'none')
    where c.result = 'fail'
)

-- industry: the held industry values, keyed as int_industry_finding keys them
, ind_heading_key as (
    select rule_id
        , left(md5(concat_ws('|', cik, cast(heading_level as varchar), coalesce(cast(valid_from as varchar), '')
            , coalesce(cast(valid_to as varchar), ''))), 16) as rule_key
    from {{ ref('int_industry_heading_rule') }}
)

, ind_rows as (
    select f.finding_id, h.accession, h.context_id, h.report_date
    from {{ ref('int_industry_held') }} h
    left join ind_heading_key hk on hk.rule_id = h.rule_id
    left join tn_label_key lk on lk.rule_id = h.held_rule_id
    join {{ ref('int_industry_finding') }} f
        on f.cik = h.cik and f.constraint_name = h.constraint_name
       and f.against_rule_key = coalesce(hk.rule_key, 'none')
       and f.held_rule_key = case
            when h.held_source = 'corrected_page' then 'corrected_page'
            when h.block_name is not null then 'block:' || h.block_name
            when h.held_rule_id is null then 'none'
            else coalesce(lk.rule_key, h.held_rule_id)
          end
)

-- maturity page against tag (int_maturity_page_finding)
, mp_rows as (
    select f.finding_id, d.accession, d.context_id, d.report_date
    from {{ ref('int_maturity_page_differs') }} d
    join {{ ref('int_maturity_page_finding') }} f on f.cik = d.cik and f.constraint_name = d.constraint_name
)

-- row coverage: the published rows in no block (int_row_coverage_finding)
, rc_rows as (
    select f.finding_id, r.accession, r.context_id, r.report_date
    from {{ ref('int_row_coverage') }} r
    join {{ ref('int_row_coverage_finding') }} f on f.cik = r.cik and f.report_date = r.report_date
    where r.coverage = 'no_block'
)

, position_rows as (
    select 'int_text_rate_finding' as "check", * from tr_rows
    union all select 'int_text_class_finding', * from tc_rows
    union all select 'int_text_class_constraint_finding', * from tcc_rows
    union all select 'int_text_name_finding', * from tn_rows
    union all select 'int_name_corrected_finding', * from nc_rows
    union all select 'int_industry_finding', * from ind_rows
    union all select 'int_maturity_page_finding', * from mp_rows
    union all select 'int_row_coverage_finding', * from rc_rows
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
