-- Task 4 step 3b: the schedule rows around the printed row of each sampled in_table_not_marked company (the same sample as q_task4_read.sql),
-- published or not, to see whether the table's unfunded commitment has a row in the schedule.
create temp table smp as
with a as (
    select distinct cik, accession, company_key, report_date, group_id from int_commitment_table_detail where group_id = 'in_table_not_marked'
), b as (
    select *, row_number() over (partition by cik, group_id order by md5(accession || '|' || company_key)) as n from a
)
select * from b where n <= 4;
create temp table span as
select s.cik, s.accession, s.company_key, s.report_date, min(fp.row_index) as r0, max(fp.row_index) as r1
from smp s
join int_commitment_table_detail d on d.accession = s.accession and d.company_key = s.company_key and d.group_id = s.group_id
join int_footnote_position fp on fp.accession = d.accession and fp.context_id = d.context_id
group by 1, 2, 3, 4;
select sp.cik, sp.report_date, sp.company_key, r.row_index, r.row_index between sp.r0 and sp.r1 as in_span
    , array_to_string(list_filter(list_transform(r.cells, x -> trim(x)), x -> x not in ('', '$')), ' | ') as txt
from span sp join stg_filed_document_row r on r.accession = sp.accession and r.row_index between sp.r0 - 2 and sp.r1 + 3
where sp.r1 - sp.r0 < 12
order by sp.cik, sp.report_date, sp.company_key, r.row_index
