-- One row per fund and report date that has positions, or has a financials row at a report date
-- that appears in the holdings in scope. A fund-quarter with financials and no positions is kept
-- on purpose: a build that lost a whole quarter of holdings must show here.
-- The filed total comes from the SEC companyfacts record via the pipeline's financials file. It
-- covers the fund's own schedule only, so it is compared with the published basis (rows from a
-- JV's own schedule are excluded).
--
-- Cash rows (is_cash) are published and counted in published_fair_value. Some funds' filed
-- investments line leaves them out. filed_total_excludes_cash follows the evidence half of the
-- owner's ruling of 2026-11-04 (check A04 in pipeline/oracle_checks.py): the total with cash rows
-- misses the filed line, the total without them ties, and the cash rows equal the filed
-- cash-equivalents figure within 0.5 pct of the investments line. The other half of the ruling, a
-- wrapper that declares the basis, is read from the fund rules (macro
-- filed_total_excludes_cash_declared; one fund declares it, owner decision D16, 2026-11-23). This
-- table is built from production's holdings, which carry no cash rows for that fund, so the declaration
-- moves no difference here; it moves the sum check of the intermediate layer.
with published as (
    select
        cik,
        report_date,
        min(accession_number)                                               as accession_number,
        sum(case when is_published then fair_value else 0 end)              as published_fair_value,
        sum(case when is_published and is_cash then fair_value else 0 end)  as cash_fair_value
    from {{ ref('fact_observation') }}
    group by 1, 2
),
filed as (
    select *
    from {{ ref('stg_fund_financials') }}
    where report_date in (select report_date from {{ ref('dim_date') }})
),
joined as (
    select
        coalesce(p.cik, f.cik)                                               as cik,
        coalesce(p.report_date, f.report_date)                               as report_date,
        p.accession_number,
        p.cik is not null                                                    as has_positions,
        f.net_assets,
        f.total_assets,
        f.investments_at_fair_value                                          as investments_at_fair_value_filed,
        f.cash_equivalents_at_fair_value                                     as cash_equivalents_filed,
        coalesce(p.published_fair_value, 0)                                  as published_fair_value,
        coalesce(p.cash_fair_value, 0)                                       as cash_fair_value,
        coalesce(p.published_fair_value, 0) - coalesce(p.cash_fair_value, 0) as published_fair_value_ex_cash
    from published p
    full outer join filed f
           on f.cik = p.cik and f.report_date = p.report_date
),
compared as (
    select
        *,
        published_fair_value - investments_at_fair_value_filed               as difference_to_filed,
        published_fair_value_ex_cash - investments_at_fair_value_filed       as difference_to_filed_ex_cash
    from joined
),
based as (
    select
        *,
        {{ filed_total_excludes_cash_declared('cik', 'report_date') }}
        or coalesce(
            cash_fair_value <> 0
            and abs(difference_to_filed) > {{ var('reconcile_tolerance') }}
            and abs(difference_to_filed_ex_cash) <= {{ var('reconcile_tolerance') }}
            and cash_equivalents_filed > 0
            and abs(cash_fair_value - cash_equivalents_filed) <= 0.005 * investments_at_fair_value_filed,
            false
        )                                                                    as filed_total_excludes_cash
    from compared
),
-- Totals slice T10 (2026-12-01): the reconciliation numbers of the warehouse's own reading, beside production's figures
-- above. Same grain: each source below has at most one row per fund and report date, joined left.
--   published_row_sum         this layer's published positions after corrections (int_row_corrected, int_field_corrected
--                             fair value; macro fund_period_sum_rows, corrected=true, the sum check of slice 5), on its
--                             basis: cash rows left out when the basis is ex_cash. published_fair_value above is
--                             production's; the two are different readings of the same filing.
--   published_row_difference  published_row_sum minus filed_total.
--   basis                     with_cash or ex_cash: the basis rule above (A04 evidence or the fund's declaration),
--                             applied to this layer's figures.
--   blocks, blocks_*          int_block_check's blocks at the date, by status (all filings at the date; one today).
--   fund_total_block_status   the status of the fund-total block (T6): the block of the first schedule whose printed
--                             value equals the filed total; null when there is none, or two with different statuses.
--   fund_total_agreement      agree or disagree: a checked fund-total block ties (0 printing units) against the row-sum check
--                             ties (published_row_difference within var reconcile_tolerance). Different bases and
--                             tolerances, so the two can disagree with both right.
--   reconciliation_note       why a column above is null, '; '-separated: no_filed_total, no_rows_read (no published
--                             position read at the date), no_blocks, no_fund_total_block (no printed total row of the first
--                             schedule equals the filed total), unresolved_total_row (one does, but its context is no
--                             block), candidates_differ, fund_total_block_unchecked (the block could not tie or miss);
--                             and rows_without_value when a published position has no counted
--                             fair value (the sum is then short). Null when nothing is null.
-- Row coverage (2026-12-01), from int_row_coverage (this layer's published positions after corrections, all on the
-- with_cash set whatever the basis), shares of the absolute fair value so negative rows (unfunded commitments) do not
-- offset others; null when no published position carries a counted value:
--   coverage_share_in_tied_block  in at least one block that ties
--   coverage_share_total_only     covered by a total-level block only (the fund or schedule total)
--   coverage_share_no_block       in no determined block (each such fund and date is an int_row_coverage_finding)
--   coverage_rows_no_block        rows in no determined block (with or without a counted value)
-- A tie of sums is consistency, not correctness.
-- Industry shares (text slice I task I8, 2026-12-07), from int_industry_fund_period_share: on the same basis as the coverage
-- shares (int_row_coverage's absolute fair value; controller ruling 2026-12-07: fund-period shares are computed on the
-- warehouse's row coverage basis, not on fact_observation's production rows). Null when no published position carries a
-- counted value. Rules in that model's header; test tests/fact_fund_period_industry_shares_reconcile.sql.
--   industry_share_printed, _filled, _checked, _checked_label, _checked_member_string, _checked_member_rule, _text_sector,
--   _company_sector. A share checked is a share whose rows tie to the filer's industry subtotal, not a share whose industry is
--   right.
coverage as (
    select
        cik,
        report_date,
        coalesce(sum(abs(fair_value)) filter (where in_tied_block), 0)
            / nullif(sum(abs(fair_value)), 0)                                                          as coverage_share_in_tied_block,
        coalesce(sum(abs(fair_value)) filter (where coverage = 'total_only'), 0)
            / nullif(sum(abs(fair_value)), 0)                                                          as coverage_share_total_only,
        coalesce(sum(abs(fair_value)) filter (where coverage = 'no_block'), 0)
            / nullif(sum(abs(fair_value)), 0)                                                          as coverage_share_no_block,
        count(*) filter (where coverage = 'no_block')                                                 as coverage_rows_no_block
    from {{ ref('int_row_coverage') }}
    group by 1, 2
),
layer as (
    select * from ({{ fund_period_sum_rows(corrected=true) }}) fund_period_sums
),
block_counts as (
    select
        cik,
        report_date,
        count(*)                                                           as blocks,
        count(*) filter (where status = 'ties')                            as blocks_tied,
        count(*) filter (where status = 'not_tied')                        as blocks_not_tied,
        count(*) filter (where status in ('partial', 'empty'))             as blocks_partial_or_empty,
        count(*) filter (where status = 'no_membership')                   as blocks_no_membership,
        count(*) filter (where status = 'line_item')                       as blocks_line_item
    from {{ ref('int_block_check') }}
    group by 1, 2
),
fund_total_block as (
    select c.cik, c.report_date, count(distinct c.status) as statuses, any_value(c.status) as status
    from {{ ref('int_block_check') }} c
    join filed f on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.investments_at_fair_value
    where c.schedule_seq = 1
    group by 1, 2
),
printed_total as (
    select distinct t.cik, t.report_date
    from {{ ref('int_page_total_row') }} t
    join filed f on f.cik = t.cik and f.report_date = t.report_date and t.printed_fair_value = f.investments_at_fair_value
    where t.schedule_seq = 1
),
reconciled as (
    select
        b.*,
        b.investments_at_fair_value_filed                                    as filed_total,
        case when l.filed_total_excludes_cash then l.published_fair_value - l.cash_fair_value
             else l.published_fair_value end                                 as published_row_sum,
        case when b.investments_at_fair_value_filed is not null then l.difference_on_basis end
                                                                             as published_row_difference,
        case when l.cik is null then null
             when l.filed_total_excludes_cash then 'ex_cash' else 'with_cash' end as basis,
        l.cik is not null                                                    as has_rows_read,
        l.fair_value_not_normalised,
        bc.blocks,
        bc.blocks_tied,
        bc.blocks_not_tied,
        bc.blocks_partial_or_empty,
        bc.blocks_no_membership,
        bc.blocks_line_item,
        case when ft.statuses = 1 then ft.status end                         as fund_total_block_status,
        ft.statuses                                                          as fund_total_block_statuses,
        pt.cik is not null                                                   as has_printed_fund_total,
        cv.coverage_share_in_tied_block,
        cv.coverage_share_total_only,
        cv.coverage_share_no_block,
        cv.coverage_rows_no_block,
        ish.industry_share_printed,
        ish.industry_share_filled,
        ish.industry_share_checked,
        ish.industry_share_checked_label,
        ish.industry_share_checked_member_string,
        ish.industry_share_checked_member_rule,
        ish.industry_share_text_sector,
        ish.industry_share_company_sector
    from based b
    left join layer l on l.cik = b.cik and l.report_date = b.report_date
    left join block_counts bc on bc.cik = b.cik and bc.report_date = b.report_date
    left join fund_total_block ft on ft.cik = b.cik and ft.report_date = b.report_date
    left join printed_total pt on pt.cik = b.cik and pt.report_date = b.report_date
    left join coverage cv on cv.cik = b.cik and cv.report_date = b.report_date
    left join {{ ref('int_industry_fund_period_share') }} ish on ish.cik = b.cik and ish.report_date = b.report_date
)
select
    cik,
    report_date,
    accession_number,
    has_positions,
    net_assets,
    total_assets,
    investments_at_fair_value_filed,
    cash_equivalents_filed,
    published_fair_value,
    cash_fair_value,
    published_fair_value_ex_cash,
    difference_to_filed,
    difference_to_filed_ex_cash,
    filed_total_excludes_cash,
    case when filed_total_excludes_cash then difference_to_filed_ex_cash
         else difference_to_filed end                                        as difference_to_filed_on_basis,
    filed_total,
    published_row_sum,
    published_row_difference,
    basis,
    blocks,
    blocks_tied,
    blocks_not_tied,
    blocks_partial_or_empty,
    blocks_no_membership,
    blocks_line_item,
    fund_total_block_status,
    case when fund_total_block_status is null or fund_total_block_status not in ('ties', 'not_tied')
                   or published_row_difference is null then null
         when (fund_total_block_status = 'ties')
              = (abs(published_row_difference) <= {{ var('reconcile_tolerance') }}) then 'agree'
         else 'disagree' end                                                 as fund_total_agreement,
    nullif(concat_ws('; ',
        case when filed_total is null then 'no_filed_total' end,
        case when not has_rows_read then 'no_rows_read' end,
        case when blocks is null then 'no_blocks' end,
        case when blocks is not null and filed_total is not null and fund_total_block_statuses is null
                  and not has_printed_fund_total then 'no_fund_total_block' end,
        case when blocks is not null and filed_total is not null and fund_total_block_statuses is null
                  and has_printed_fund_total then 'unresolved_total_row' end,
        case when fund_total_block_statuses > 1 then 'candidates_differ' end,
        case when fund_total_block_status not in ('ties', 'not_tied') then 'fund_total_block_unchecked' end,
        case when fair_value_not_normalised > 0 then 'rows_without_value' end
    ), '')                                                                   as reconciliation_note,
    coverage_share_in_tied_block,
    coverage_share_total_only,
    coverage_share_no_block,
    coverage_rows_no_block,
    industry_share_printed,
    industry_share_filled,
    industry_share_checked,
    industry_share_checked_label,
    industry_share_checked_member_string,
    industry_share_checked_member_rule,
    industry_share_text_sector,
    industry_share_company_sector
from reconciled
