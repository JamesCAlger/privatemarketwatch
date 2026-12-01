-- Totals slice T6 (2026-11-30): the holdout record of task T0, one row per filing with its role for the layout rules
-- (fitted: a rule may be written from it; seen: read by the measuring run, no rule written from it; holdout: unseen
-- until T5's acceptance run). Types only, no logic. A table, so the CSV is read once at build time (its path is relative
-- to warehouse/).
{{ config(materialized='table') }}
select
    trim(cik) as cik
    , trim(accession) as accession
    , cast(report_date as date) as report_date
    , trim(role) as filing_role
from {{ source('totals', 'holdout') }}
