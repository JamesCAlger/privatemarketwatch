-- T3 records: int_page_total_row on the filings measurement 1 read (each fund's latest two plus 2026-03-31), per fund and
-- date: rows, label_kind total, other kinds, and status, to set beside q_t3_3_m1_filings.sql (measurement 1's definition,
-- which is q_t0_1b_kinds.sql's candidate set). Read-only.
with acc as (
  select accession from (
    select cik, report_date, accession, dense_rank() over (partition by cik order by report_date desc) rk
    from (select distinct cik, report_date, accession from int_row_corrected)
  ) where rk <= 2 or report_date = date '2026-03-31'
)
select cik, report_date, count(*) n_rows, count(*) filter (where label_kind = 'total') label_total,
  count(*) filter (where label_kind <> 'total') other,
  count(*) filter (where regexp_matches(lower(coalesce(printed_label, '')), '^total')) starts_total,
  string_agg(distinct status, ',') statuses,
  count(*) filter (where status = 'aggregate') aggregate_rows
from int_page_total_row semi join acc using (accession)
group by all order by cik, report_date desc
