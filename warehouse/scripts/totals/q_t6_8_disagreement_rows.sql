-- T6: why the fund-total block and the fund check disagree. For each fund and date in the list (the disagreements of
-- q_t6_7_fund_agreement.sql), the rows on one side only: (a) published positions (int_row_corrected) that are not a
-- member of the fund-total block, with their corrected fair value and where they are printed; (b) members of the block
-- that are not published. Read-only. Run from warehouse/. Edit the list to look at other dates.
with pick as (
    select * from (values (1, '2023-03-31'), (2, '2022-09-30'), (2, '2022-12-31'), (3, '2024-12-31'), (3, '2025-03-31')) t(fund_no, d)
)
, fund as (
    select cik, row_number() over (order by cik) as fund_no from (select distinct cik from int_block_check)
)
, fin as (select cik, report_date, investments_at_fair_value as filed_total from stg_fund_financials)
, blk as (
    select c.* from int_block_check c
    join fund f on f.cik = c.cik
    join pick p on p.fund_no = f.fund_no and cast(p.d as date) = c.report_date
    join fin on fin.cik = c.cik and fin.report_date = c.report_date and fin.filed_total = c.filed_value
    where c.schedule_seq = 1
    qualify row_number() over (partition by c.cik, c.report_date order by c.row_index desc) = 1
)
, pub as (
    select r.accession, r.context_id, r.is_cash, n.value, n.status
    from int_row_corrected r
    join int_field_corrected n on n.accession = r.accession and n.context_id = r.context_id and n.field = 'fair_value'
    where r.is_published
)
, rows_ as (
    select 'published, not a member' as side, b.cik, b.report_date, b.row_index as total_row, p.context_id, p.is_cash
        , p.value, coalesce(pp.placement_status, 'no page row') as placement, pp.row_index
    from blk b
    join pub p on p.accession = b.accession
    left join int_page_position pp on pp.accession = p.accession and pp.context_id = p.context_id
    where not list_contains(b.member_context_ids, p.context_id)
    union all
    select 'member, not published', b.cik, b.report_date, b.row_index, m.member_context_id, null, null, m.member_kind
        , m.member_row_index
    from blk b
    join int_block_member m on m.accession = b.accession and m.row_index = b.row_index
    where coalesce(m.is_published, false) = false
)
select side, cik, report_date, total_row, placement, count(*) as n_rows, count(*) filter (where is_cash) as cash_rows
    , sum(value) as value, min(row_index) as first_row, max(row_index) as last_row
    , array_slice(list(context_id || '=' || coalesce(cast(value as varchar), '-') order by abs(coalesce(value, 0)) desc), 1, 3) as largest
from rows_
group by all
order by cik, report_date, side, placement
