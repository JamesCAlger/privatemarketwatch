-- Row coverage (2026-12-01): one finding per fund and report date where a published position is in no determined block
-- (int_row_coverage, coverage no_block). Such a row is checked by no printed total: a total that leaves it out, or a
-- schedule part the block layer does not reach, shows nowhere else. A new fund or a changed layout shows here on its first
-- build. Rows covered by the fund total only (total_only) are a number in fact_fund_period, not a finding.
--
-- finding_id   first 16 hex characters of md5('row_coverage' | cik | report_date): stable parts only, no accession, row
--              or count, so a re-filed quarter is the same finding.
-- rows, fair_value, rows_without_value, rows_not_placed: the numbers the finding saw (the ledger compares all four,
--              plus report_date so another quarter cannot resolve an orphan by equal numbers).
--              fair_value sums the rows that carry a counted value.
-- example_rows up to five 'accession|context_id', largest absolute fair value first.
with uncovered as (
    select * from {{ ref('int_row_coverage') }} where coverage = 'no_block'
)

select
    left(md5('row_coverage|' || cik || '|' || cast(report_date as varchar)), 16) as finding_id
    , 'rows_not_in_block' as finding_kind
    , cik
    , report_date
    , count(*) as rows
    , coalesce(sum(fair_value), 0) as fair_value
    , count(*) filter (where fair_value is null) as rows_without_value
    , count(*) filter (where not is_placed) as rows_not_placed
    , list_sort(list(distinct accession)) as accessions
    , array_slice(list(accession || '|' || context_id order by abs(coalesce(fair_value, 0)) desc, accession, context_id), 1, 5)
        as example_rows
from uncovered
group by cik, report_date
