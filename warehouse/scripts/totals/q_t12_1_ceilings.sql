-- Totals slice T12, sweep: the measured value behind every count ceiling added in the slice, per test and key, to set
-- against the var that holds the ceiling (dbt_project.yml). Same predicates as the tests. Read-only. Run from warehouse/.
with fund as (
    select cik, report_date, investments_at_fair_value_filed as filed_total
        , abs(difference_to_filed_on_basis) <= 500000 as fund_ties
    from main.fact_fund_period where investments_at_fair_value_filed is not null
)
, total_block as (
    select c.cik, c.report_date, count(distinct c.status) as statuses, any_value(c.status) as status
    from main.int_block_check c join fund f on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.filed_total
    where c.schedule_seq = 1 group by 1, 2
)
, printed_total as (
    select distinct t.cik, t.report_date from main.int_page_total_row t
    join fund f on f.cik = t.cik and f.report_date = t.report_date and t.printed_fair_value = f.filed_total
    where t.schedule_seq = 1
)
, agreement as (
    select f.cik
        , case when b.cik is null and p.cik is not null then 'unresolved_total_row'
               when b.cik is null then 'printed_total_differs_from_filed'
               when b.statuses > 1 then 'candidates_differ'
               when (b.status = 'ties') <> f.fund_ties then 'disagree' end as kind
    from fund f
    left join total_block b on b.cik = f.cik and b.report_date = f.report_date
    left join printed_total p on p.cik = f.cik and p.report_date = f.report_date
    where exists (select 1 from main.int_block_check c where c.cik = f.cik and c.report_date = f.report_date)
)
select 'block_fund_agreement_max' as var, cik || '|' || kind as key, count(*) as measured from agreement where kind is not null group by 1, 2
union all select 'block_no_membership_max', cik, count(*) from main.int_block where membership_status = 'no_membership' group by 1, 2
union all select 'block_not_tied_max', cik, count(*) from main.int_block_check where status = 'not_tied' group by 1, 2
union all select 'block_layout_findings_max', cik, count(*) from main.int_block_finding where finding_kind = 'layout_not_described' group by 1, 2
union all select 'fact_fund_period_blocks_outside_max', o.cik, count(*) from (
    select distinct c.cik, c.report_date from main.int_block_check c
    anti join main.fact_fund_period f on f.cik = c.cik and f.report_date = c.report_date) o group by 1, 2
union all select 'cmp_block_production_only_miss_max', cik || '|' || production_miss_cause, count(*) from main.cmp_block
    where comparison = 'production_only_miss' group by 1, 2
union all select 'aggregate_twin_max', cik, count(*) from main.int_aggregate where twin_of is not null group by 1, 2
union all select 'rule_10_contexts', cik, count(*) from main.int_source_row where role_rule = 10 group by 1, 2
union all select 'baseline_max.int_aggregate_level_unknown', 'all', count(*) from main.int_aggregate where level = 'unknown'
union all select 'baseline_max.int_aggregate_fair_value_two_precisions', 'all', count(*) from main.int_aggregate where fair_value_status = 'finer_precision'
union all select 'baseline_max.int_aggregate_fair_value_conflict', 'all', count(*) from main.int_aggregate where fair_value_status = 'conflict'
union all select 'baseline_max.int_page_total_row_' || status, 'all', count(*) from main.int_page_total_row where status <> 'aggregate' group by 1, 2
union all select 'baseline_max.int_page_heading_close_unmatched', 'all', count(*) from main.int_page_heading_close where close_by = 'close_unmatched'
union all select 'baseline_max.int_page_heading_with_facts', 'all', count(*) from main.int_page_heading where heading_with_facts
order by 1, 2
