-- T5 exploration (FITTED filings only): positions after corrections with a printed row, by fund, schedule, published or
-- not, role and scope. Read-only. Run from warehouse/.
with fitted as (
    select accession from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true) where role = 'fitted'
)
select r.cik, coalesce(s.schedule_seq, nc.schedule_seq) as schedule_seq, r.is_published, r.role, r.scope, r.is_cash, count(*) as n
from int_row_corrected r
semi join fitted f on f.accession = r.accession
left join int_page_position p on p.accession = r.accession and p.context_id = r.context_id and p.placement_status = 'one_row'
left join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
left join int_name_corrected_page_cell nc on nc.accession = r.accession and nc.context_id = r.context_id and nc.row_index is not null
where coalesce(p.row_index, nc.row_index) is not null
group by all order by 1, 2, 3, 4, 5, 6
