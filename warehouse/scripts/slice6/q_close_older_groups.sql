-- Slice 6 close (2026-12-15): the ten finding sources older than slice 6, findings per source and group (the summary's prefix),
-- with one example summary. Read-only.
select "check", split_part(summary, ':', 1) as grp, count(*) as findings, count(distinct cik) as funds, min(left(summary, 150)) as example
from main.ledger_finding
where "check" in ('int_block_finding','int_page_total_row_finding','int_text_name_finding','int_name_corrected_finding'
    ,'int_text_class_finding','int_text_class_constraint_finding','int_text_rate_finding','int_industry_finding'
    ,'int_maturity_page_finding','int_row_coverage_finding')
group by all
order by 1, 3 desc
