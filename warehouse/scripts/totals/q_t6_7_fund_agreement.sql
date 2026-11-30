-- T6: the fund-total block against today's fund-level check, per fund and report date. Read-only. Run from warehouse/.
-- Fund-total block: the block of schedule 1 whose printed value equals the fund's filed total investments
-- (stg_fund_financials); with two such rows, the lower one on the page. fact_fund_period: the published-vs-filed
-- comparison on its basis (difference_to_filed_on_basis; tie within var reconcile_tolerance, 500,000 dollars). The
-- warehouse's own sum check (the same comparison on this layer's corrected published rows) is shown beside it as
-- wh_difference (int_row_corrected and int_field_corrected, cash rows out when fact_fund_period's basis takes them out).
with fin as (
    select cik, report_date, investments_at_fair_value as filed_total from stg_fund_financials
)
, blk as (
    select c.cik, c.report_date
        , arg_max(c.row_index, c.row_index) as row_index
        , arg_max(c.status, c.row_index) as status
        , arg_max(c.difference, c.row_index) as block_difference
        , arg_max(c.our_sum, c.row_index) as our_sum
        , arg_max(c.unpublished_sum, c.row_index) as unpublished_sum
        , arg_max(coalesce(c.printed_label, '-'), c.row_index) as label
        , count(*) as candidates
    from int_block_check c
    join fin f on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.filed_total
    where c.schedule_seq = 1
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
    select cik, report_date from int_block_check where schedule_seq = 1 group by 1, 2
)
select p.cik, p.report_date
    , b.row_index, b.label[1:40] as label, b.candidates, b.status as block_status
    , b.block_difference, b.unpublished_sum
    , ffp.difference_to_filed_on_basis as ffp_difference, ffp.filed_total_excludes_cash as ffp_ex_cash
    , case when ffp.cik is null then 'no row'
           when abs(ffp.difference_to_filed_on_basis) <= 500000 then 'ties' else 'not_tied' end as ffp_status
    , w.wh_published - case when ffp.filed_total_excludes_cash then w.wh_cash else 0 end - f.filed_total as wh_difference
    , case when b.status is null then 'no fund-total block'
           when ffp.cik is null then 'no fund check row'
           when (b.status = 'ties') = (abs(ffp.difference_to_filed_on_basis) <= 500000) then 'agree'
           else 'disagree' end as agreement
from periods p
left join fin f on f.cik = p.cik and f.report_date = p.report_date
left join blk b on b.cik = p.cik and b.report_date = p.report_date
left join fact_fund_period ffp on ffp.cik = p.cik and ffp.report_date = p.report_date
left join wh w on w.cik = p.cik and w.report_date = p.report_date
order by p.cik, p.report_date
