-- Slice 6 S1: per fund, filings with published positions (int_page_position) against filings whose schedule has a
-- column with header_signature 'maturitydate'. Lists the filings without one.
with f as (
    select cik, accession, report_date, count(*) filter (where is_published) as published
    from main.int_page_position group by all
), m as (
    select distinct accession from main.int_page_column where header_signature = 'maturitydate'
)
select f.cik, count(*) as filings, count(m.accession) as with_maturity_column
     , string_agg(case when m.accession is null then cast(f.report_date as varchar) || ' ' || f.accession || ' (' || f.published || ')' end, '; ') as without
from f left join m using (accession)
where f.published > 0
group by all order by 1
