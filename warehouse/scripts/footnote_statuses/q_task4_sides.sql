select cik, group_id, count(*) as positions, count(distinct accession || '|' || company_key) as company_filings
    , count(distinct report_date) as findings, round(sum(fair_value) / 1e6, 1) as fair_value_all_m
from int_commitment_table_detail group by 1, 2 order by 2, 1
