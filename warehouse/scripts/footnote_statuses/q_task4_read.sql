-- Task 4 step 3b: the filing's own cells for a sample of the no_similar_name companies of both sides (4 per fund and side, a fixed hash order).
-- Run with a runner that opens the warehouse read-only and allows temp tables. Prints the position's printed row (cells joined by ' | ')
-- with its footnote keys and status, and the commitments-table row of the company.
create temp table smp as
with a as (
    select distinct cik, accession, company_key, report_date, group_id from int_commitment_table_detail where group_id in ('marked_not_in_table', 'in_table_not_marked')
), b as (
    select *, row_number() over (partition by cik, group_id order by md5(accession || '|' || company_key)) as n from a
)
select * from b where n <= 4;
create temp table pos as
select s.cik, s.group_id, s.accession, s.company_key, s.report_date, d.context_id, d.fair_value, o.issuer, o.instrument_text, o.commitment_status
    , fp.row_index, fp.table_index
from smp s
join int_commitment_table_detail d on d.accession = s.accession and d.company_key = s.company_key and d.group_id = s.group_id
join int_observation o on o.accession = d.accession and o.context_id = d.context_id
left join int_footnote_position fp on fp.accession = d.accession and fp.context_id = d.context_id;
select p.cik, p.group_id, p.report_date, p.accession, p.company_key, p.context_id, p.commitment_status, round(p.fair_value / 1e6, 2) as fv_m
    , (select list(distinct status_code) from int_position_status t where t.accession = p.accession and t.context_id = p.context_id) as codes
    , (select array_to_string(list_filter(list_transform(r.cells, x -> trim(x)), x -> x not in ('', '$')), ' | ') from stg_filed_document_row r
       where r.accession = p.accession and r.row_index = p.row_index) as printed_row
from pos p order by p.group_id, p.cik, p.report_date, p.company_key;
select s.cik, s.group_id, s.company_key
    , (select array_to_string(list_filter(list_transform(r.cells, x -> trim(x)), x -> x not in ('', '$')), ' | ')
       from stg_filed_document_row r join int_commitment_company c on c.accession = r.accession and c.first_row_index = r.row_index
       where c.accession = s.accession and c.company_key = s.company_key) as table_row
from smp s order by s.group_id, s.cik, s.company_key
