-- Slice 7 Part 2 Task 4 (2026-12-18): the position rows of every finding of the eight older finding sources that are sized on
-- their rows, one row per check, finding and position row (a position on two report dates gives two rows). The CTEs were moved
-- verbatim out of int_finding_size_older (slice 6 S8), which now reads this model, so the size of a finding and the rows that
-- ledger_finding_row lists for it come from one place. Block and printed total row findings are not here (their size is not
-- a row list; ledger_finding_row reads block members from int_block_member).
-- The row lists restate each finding's own grouping (the same keys, macros and upstream models) and are joined back to the
-- finding on its key columns, so a row can only attach to a finding that exists.
--
-- check        the finding model's name; finding_id its own id (ledger_finding prefixes the check)
-- accession, context_id, report_date   the position row
-- Reads the warehouse's own models only: no production file, value or id.

with
-- text rate: the held values and the constraint failures, keyed by the rule key (int_text_rate_finding)
tr_rows as (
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

select "check", finding_id, accession, context_id, report_date from position_rows
