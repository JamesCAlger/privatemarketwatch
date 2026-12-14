-- Slice 6 S10c (2026-12-15): the confirming query of side observation 4 (raised by the orchestrator on 2026-12-14, from
-- docs/s4_reasons_design.md Part C, group C1b): loans of cik 0001803498 whose all-in column prints a rate such as "12.09% PIK" that the
-- printed-rate read does not hold. Restated as a condition on the data: the absent-rate detail rows of that fund in group
-- all_in_printed_not_read (design code C1b). One row per position. Read-only. Written by the agent that built S10c, not by the raiser.
select d.cik, d.report_date, d.accession, d.context_id, d.field, d.group_id, d.fair_value
from main.int_absent_rate_detail d
where d.cik = '0001803498'
  and d.group_id = 'all_in_printed_not_read'
order by d.report_date, d.accession, d.context_id
