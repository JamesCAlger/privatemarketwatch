-- Baseline: fund and report dates where filing selection chose a filing and production's holdings have no rows.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_filing_new_only'])) }}
select s.cik, s.report_date, s.accession, s.selection_rule
from {{ ref('int_filing_selected') }} s
where s.accession is not null
  and not exists (
      select 1 from {{ ref('stg_holdings') }} p
      where p.cik = s.cik and p.report_date = s.report_date
  )
