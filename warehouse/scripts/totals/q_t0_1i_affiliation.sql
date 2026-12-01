-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_1i_affiliation.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 1, affiliation totals A and B could not place
-- Rule set: C (hand-written affiliation membership)
-- Read-only: select only, no write.
-- q_t_1i: the affiliation totals rule sets A and B could not place (BCRED, HPS), with a membership written by hand for
-- each layout (rule C, written after seeing the layout, before summing):
--   HPS: affiliation sections are contiguous; the block of an affiliation total is every schedule-1 position printed
--        after the previous affiliation total (or the schedule start) and before it.
--   BCRED: affiliation is nested INSIDE each class section ("First Lien Debt - non-controlled/non-affiliated"), so an
--        affiliation total is not a contiguous block; members are schedule-1 positions with any heading
--        (int_position_heading) whose text contains '- <affiliation words>'.
with pos as (
  select r.accession, r.context_id, r.cik, r.report_date, p.row_index, s.schedule_seq,
    case when fc.status in ('normalised', 'corrected') then fc.value end fv
  from int_row_corrected r
  join int_page_position p on p.accession = r.accession and p.context_id = r.context_id and p.placement_status = 'one_row'
  join stg_filed_document_row d on d.accession = p.accession and d.row_index = p.row_index
  join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
  left join int_field_corrected fc on fc.accession = r.accession and fc.context_id = r.context_id and fc.field = 'fair_value'
  where r.cik in ('0001838126', '0001803498') and r.report_date in (date '2026-06-30', date '2026-03-31')
), tot(cik, report_date, row_index, label, printed_m, pattern) as (values
  ('0001838126', date '2026-06-30', 1272, 'Total Investments - Non-Controlled/Non-Affiliated', 23607.483, null),
  ('0001838126', date '2026-06-30', 1362, 'Total Investments - Non-Controlled/Affiliated', 155.149, null),
  ('0001838126', date '2026-06-30', 1370, 'Total Investments - Controlled/Affiliated', 415.406, null),
  ('0001838126', date '2026-03-31', 1298, 'Total Investments - Non-Controlled/Non-Affiliated', 24439.690, null),
  ('0001838126', date '2026-03-31', 1378, 'Total Investments - Non-Controlled/Affiliated', 141.949, null),
  ('0001838126', date '2026-03-31', 1384, 'Total Investments - Controlled/Affiliated', 426.214, null),
  ('0001803498', date '2026-06-30', 1994, 'Total Investments - non-controlled/non-affiliated', 74110.052, '%- non-controlled/non-affiliated%'),
  ('0001803498', date '2026-06-30', 1995, 'Total Investments - non-controlled/affiliated', 40.516, '%- non-controlled/affiliated%'),
  ('0001803498', date '2026-06-30', 1996, 'Total Investments - controlled/affiliated (ex JV)', 1838.214, '%- controlled/affiliated%'),
  ('0001803498', date '2026-03-31', 2065, 'Total Investments - non-controlled/non-affiliated', 76996.772, '%- non-controlled/non-affiliated%'),
  ('0001803498', date '2026-03-31', 2066, 'Total Investments - non-controlled/affiliated', 41.175, '%- non-controlled/affiliated%'),
  ('0001803498', date '2026-03-31', 2067, 'Total Investments - controlled/affiliated (ex JV)', 1794.608, '%- controlled/affiliated%')
), prev as (
  select *, coalesce(lag(row_index) over (partition by cik, report_date order by row_index), -1) prev_row from tot
)
select t.cik, t.report_date, t.label, t.printed_m,
  case when t.pattern is null then
    (select round(sum(p.fv) / 1e6, 3) from pos p where p.cik = t.cik and p.report_date = t.report_date and p.schedule_seq = 1 and p.row_index > t.prev_row and p.row_index < t.row_index)
  else
    (select round(sum(p.fv) / 1e6, 3) from pos p where p.cik = t.cik and p.report_date = t.report_date and p.schedule_seq = 1
       and exists (select 1 from int_position_heading h where h.accession = p.accession and h.context_id = p.context_id and lower(h.text) like t.pattern))
  end as sum_m
from prev t order by cik, report_date desc, row_index
