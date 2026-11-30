-- T6: the fund-total block against today's fund-level check, per fund and report date. Read-only. Run from warehouse/.
-- Fund-total block candidates: blocks of schedule 1 whose printed value equals the fund's filed total investments
-- (stg_fund_financials); candidates and their statuses are counted, none is chosen. fact_fund_period: the published-vs-
-- filed comparison on its basis (difference_to_filed_on_basis; tie within var reconcile_tolerance, 500,000 dollars). The
-- warehouse's own sum check (the same comparison on this layer's corrected published rows) is shown beside it as
-- wh_difference. Fix round 1 kinds as in tests/baseline_int_block_check_fund_agreement.sql: agree, disagree,
-- candidates_differ, unresolved_total_row, printed_total_differs_from_filed, no fund check row. For the last two, the
-- largest first-schedule block and printed total row of the filing are shown beside the filed total.
with fin as (
    select cik, report_date, investments_at_fair_value as filed_total from stg_fund_financials
)
, blk as (
    select c.cik, c.report_date, count(*) as candidates, count(distinct c.status) as statuses
        , string_agg(c.row_index || ':' || c.status, ',' order by c.row_index) as rows_status
        , any_value(c.status) as status, any_value(c.difference) as block_difference
    from int_block_check c
    join fin f on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.filed_total
    where c.schedule_seq = 1
    group by 1, 2
)
, printed as (
    select t.cik, t.report_date, string_agg(t.row_index || ':' || t.status, ',') as rows_status
    from int_page_total_row t
    join fin f on f.cik = t.cik and f.report_date = t.report_date and t.printed_fair_value = f.filed_total
    where t.schedule_seq = 1
    group by 1, 2
)
, largest as (
    select cik, report_date, max(filed_value) as largest_block from int_block_check where schedule_seq = 1 group by 1, 2
)
, largest_row as (
    select cik, report_date, max(printed_fair_value) as largest_total_row from int_page_total_row where schedule_seq = 1
    group by 1, 2
)
, wh as (
    select r.cik, r.report_date
        , sum(n.value) filter (where n.status in ('normalised', 'corrected')) as wh_published
        , coalesce(sum(n.value) filter (where r.is_cash and n.status in ('normalised', 'corrected')), 0) as wh_cash
    from int_row_corrected r
    join int_field_corrected n on n.accession = r.accession and n.context_id = r.context_id and n.field = 'fair_value'
    where r.is_published
    group by 1, 2
)
, periods as (
    select cik, report_date from int_block_check group by 1, 2
)
, out as (
    select p.cik, p.report_date
        , b.candidates, b.rows_status as block_rows, b.status as block_status, b.block_difference
        , pr.rows_status as printed_rows
        , ffp.difference_to_filed_on_basis as ffp_difference
        , w.wh_published - case when ffp.filed_total_excludes_cash then w.wh_cash else 0 end - f.filed_total as wh_difference
        , f.filed_total, l.largest_block, lr.largest_total_row
        , case when ffp.cik is null or ffp.investments_at_fair_value_filed is null then 'no fund check row'
               when b.cik is null and pr.cik is not null then 'unresolved_total_row'
               when b.cik is null then 'printed_total_differs_from_filed'
               when b.statuses > 1 then 'candidates_differ'
               when (b.status = 'ties') = (abs(ffp.difference_to_filed_on_basis) <= 500000) then 'agree'
               else 'disagree' end as agreement
    from periods p
    left join fin f on f.cik = p.cik and f.report_date = p.report_date
    left join blk b on b.cik = p.cik and b.report_date = p.report_date
    left join printed pr on pr.cik = p.cik and pr.report_date = p.report_date
    left join largest l on l.cik = p.cik and l.report_date = p.report_date
    left join largest_row lr on lr.cik = p.cik and lr.report_date = p.report_date
    left join fact_fund_period ffp on ffp.cik = p.cik and ffp.report_date = p.report_date
    left join wh w on w.cik = p.cik and w.report_date = p.report_date
)
select 'count' as part, null as cik, null::date as report_date, agreement, count(*) as n
    , null as block_rows, null as printed_rows, null::double as ffp_difference, null::double as filed_total
    , null::double as largest_block, null::double as largest_total_row
from out group by agreement
union all
select 'row', cik, report_date, agreement, candidates, block_rows, printed_rows, ffp_difference, filed_total
    , cast(largest_block as double), cast(largest_total_row as double)
from out where agreement <> 'agree'
order by 1, 2, 3
