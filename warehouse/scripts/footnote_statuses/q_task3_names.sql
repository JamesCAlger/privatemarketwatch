select cik, count(distinct accession) as filings, count(*) as companies
    , count(distinct accession) filter (where layout = 'two_dates') as old_layout_filings
from int_commitment_company group by 1 order by 1
