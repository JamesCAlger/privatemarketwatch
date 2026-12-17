-- Task 4 step 3c: the basis of each marked position in the listing, and the Blue Owl heading rows against the table.
select d.cik, d.group_id, coalesce(s.basis, 'none') as basis, count(*) as positions, count(distinct d.accession || '|' || d.company_key) as company_filings
    , round(sum(d.fair_value) / 1e6, 1) as fair_value_m
from int_commitment_table_detail d
left join int_position_commitment_status s on s.accession = d.accession and s.context_id = d.context_id
group by 1, 2, 3 order by 2, 1, 3;
-- all published positions by basis and whether their company is in the filing's table (positions with a commitment_status only)
select s.cik, s.basis, count(*) as positions
    , count(*) filter (where c.company_key is not null) as company_in_table
    , count(*) filter (where c.company_key is null) as company_not_in_table
    , count(distinct s.accession) as filings
from int_position_commitment_status s
join int_observation o on o.accession = s.accession and o.context_id = s.context_id
left join int_commitment_company c on c.accession = s.accession
    and c.company_key = nullif(trim(regexp_replace(regexp_replace(lower(o.issuer), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '')
where s.commitment_status is not null
group by 1, 2 order by 1, 2;
-- filings with positions and with a table, per fund
select o.cik, count(distinct o.accession) as filings_with_positions, count(distinct o.report_date) as quarters
    , count(distinct c.accession) as filings_with_table
from (select distinct accession, cik, report_date from int_observation) o
left join (select distinct accession from int_commitment_company) c on c.accession = o.accession
group by 1 order by 1
