-- Slice I task I3 part B: HPS industry subtotals printed with no label (label_kind none) up to 2025-12-31, by filing role
-- (stg_totals_holdout via int_block_check.filing_role), filing, what decided the membership and the block status. The
-- rule (unlabelled_open nearest_heading, level 0) was written from the two fitted filings 0001628280-26-020206 and
-- 0001838126-25-000073; the holdout filings are the evidence. A tie is consistency, not correctness.
select filing_role, report_date, accession, membership_source, status, count(*) as blocks
from int_block_check
where cik = '0001838126' and innermost_kind = 'industry' and label_kind = 'none' and report_date <= date '2025-12-31'
group by all
order by filing_role, report_date, membership_source, status
