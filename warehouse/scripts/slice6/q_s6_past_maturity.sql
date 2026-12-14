-- Slice 6 S6 (2026-12-14): published positions with a maturity before the report date, per fund and non-accrual status (the check
-- flags accruing ones; int_past_maturity_accruing_detail), with the distinct positions by issuer and maturity. Read-only.
select 'by status' as part, cik, coalesce(nonaccrual_status, '(none)') as status, null as issuer, null as maturity_date, count(*) as rows
     , round(sum(fair_value) / 1e6, 1) as fv_musd
from int_observation where maturity_date < report_date group by all
union all
select 'accruing, by issuer', cik, maturity_precision, o.issuer || ' | ' || coalesce(o.instrument_text, ''), cast(maturity_date as varchar)
     , count(*), round(sum(d.fair_value) / 1e6, 1)
from int_past_maturity_accruing_detail d join int_observation o using (accession, context_id, cik, report_date, maturity_date, maturity_precision)
group by all
order by 1, 2, 3, 4
