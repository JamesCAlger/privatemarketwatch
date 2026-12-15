-- One finding per (fund, constraint) over the positions whose printed maturity contradicts the tagged maturity (slice 6
-- S1, 2026-12-14; design note docs/s1_maturity_design.md section 5). One row per finding_id. Listed in macro
-- ledger_finding_sources.
--
-- finding_id: the first 16 hex characters of md5(cik | constraint_name). No position, row count, filing or date enters
-- the id, so it is the same in every build while the fund has such rows.
-- positions: distinct positions; first/last_report_date; example_accession, example_context_id: the smallest key;
-- example: the tag date, the page text, the accession and the context of that position.
-- Reads int_maturity_page_differs only: no production file, value or id.
select
    left(md5(cik || '|' || constraint_name), 16) as finding_id
    , cik
    , constraint_name
    , count(distinct accession || '|' || context_id) as positions
    , min(report_date) as first_report_date
    , max(report_date) as last_report_date
    , min_by(accession, accession || '|' || context_id) as example_accession
    , min_by(context_id, accession || '|' || context_id) as example_context_id
    , min_by('tag=' || cast(tag_date as varchar) || ' page="' || coalesce(page_text, '') || '" ' || accession || ' '
             || context_id, accession || '|' || context_id) as example
from {{ ref('int_maturity_page_differs') }}
group by cik, constraint_name
