-- Task 4 step 3d: per fund and group, distinct companies and filings next to positions, and whether the rows recur across quarters.
--   quarters_with_rows / fund_quarters  quarters (report dates) holding at least one row of the group, against the fund's quarters with a table
--   cos_one_quarter                    companies that appear in exactly one quarter (a one-off)
--   cos_2plus                          companies that appear in two or more quarters
--   cos_all_quarters                   companies in every quarter of the fund that has a table
--   company_filings_recurring          company-filings whose company appears in two or more quarters
with q as (select cik, count(distinct report_date) as fund_quarters from int_commitment_company group by 1)
, co as (
    select cik, group_id, company_key, count(distinct accession) as filings from int_commitment_table_detail group by 1, 2, 3
)
select d.cik, d.group_id
    , count(*) as positions
    , count(distinct d.company_key) as companies
    , count(distinct d.accession) as filings_with_rows
    , count(distinct d.report_date) as quarters_with_rows
    , any_value(q.fund_quarters) as fund_quarters
    , (select count(*) from co where co.cik = d.cik and co.group_id = d.group_id and co.filings = 1) as cos_one_quarter
    , (select count(*) from co where co.cik = d.cik and co.group_id = d.group_id and co.filings >= 2) as cos_2plus
    , (select count(*) from co where co.cik = d.cik and co.group_id = d.group_id and co.filings >= any_value(q.fund_quarters)) as cos_all_quarters
    , (select coalesce(sum(co.filings), 0) from co where co.cik = d.cik and co.group_id = d.group_id and co.filings >= 2) as company_filings_recurring
from int_commitment_table_detail d join q on q.cik = d.cik
group by 1, 2 order by 2, 1
