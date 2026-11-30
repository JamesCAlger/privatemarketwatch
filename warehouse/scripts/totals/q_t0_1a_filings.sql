-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_1a_filings.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 1, scope filings
-- Rule set: none
-- Read-only: select only, no write.
-- Measurement 1/2: the filings in scope (each fund's latest two selected filings with positions, plus 2026-03-31),
-- with schedule tables and schedules (int_page_schedule) and published positions (int_row_corrected).
with f as (
  select cik, report_date, accession, count(*) filter (where is_published) pub, count(*) n
  from int_row_corrected group by all
), r as (select *, dense_rank() over (partition by cik order by report_date desc) rk from f)
select r.cik, r.report_date, r.accession, r.rk, r.pub, r.n,
  (select count(*) from int_page_schedule s where s.accession = r.accession) n_tables,
  (select count(distinct schedule_seq) from int_page_schedule s where s.accession = r.accession) schedules,
  (select string_agg(distinct schedule_seq::varchar || ':' || coalesce(title_key,'-'), ' ; ') from int_page_schedule s where s.accession = r.accession and starts_schedule) schedule_titles
from r where rk <= 2 or report_date = date '2026-03-31' order by cik, report_date desc
