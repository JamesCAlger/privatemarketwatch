-- Task 4 step 3b: the positions and footnote texts of a sample (3 per fund, a fixed hash order) of the in_table_not_marked companies the
-- features of q_task4_in_table_causes.sql leave unexplained (table shows a positive unfunded amount, loan table, no unpublished facility row).
-- Same temp tables as that script; then prints each such position's printed row and the text of every footnote linked to it.
create temp table pub as
select distinct accession, row_index from int_footnote_position where row_index is not null;
create temp table cand as
select distinct d.cik, d.accession, d.company_key, d.report_date from int_commitment_table_detail d where d.group_id = 'in_table_not_marked';
create temp table trow as
select c.cik, c.accession, c.company_key, c.report_date, cc.layout, r.table_index
    , list_filter(list_transform(r.cells, x -> trim(x)), x -> x not in ('', '$')) as cells
from cand c
join int_commitment_company cc on cc.accession = c.accession and cc.company_key = c.company_key
join stg_filed_document_row r on r.accession = cc.accession and r.row_index = cc.first_row_index;
create temp table thead as
select t.accession, t.table_index, min(r.row_index) as hr
from (select distinct accession, table_index from trow) t
join stg_filed_document_row r on r.accession = t.accession and r.table_index = t.table_index
where regexp_matches(lower(array_to_string(r.cells, ' | ')), 'unfunded|commitment type|funded commitments|portfolio company \| investment')
group by 1, 2;
create temp table thead_cells as
select h.accession, h.table_index
    , list_filter(list_transform(r.cells, x -> trim(x)), x -> x not in ('', '$')) as cells
from thead h join stg_filed_document_row r on r.accession = h.accession and r.row_index = h.hr;
create temp table feat as
select t.cik, t.accession, t.company_key, t.report_date, t.layout
    , coalesce(list_position(list_transform(hc.cells, x -> lower(x) like '%unfunded%'), true), case when t.layout = 'two_dates' then 3 end) as unf_idx
    , regexp_matches(lower(coalesce(array_to_string(hc.cells, ' | '), '')), 'equity') as table_is_equity
    , t.cells
from trow t left join thead_cells hc on hc.accession = t.accession and hc.table_index = t.table_index;
create temp table span as
select d.accession, d.company_key, min(fp.row_index) as r0, max(fp.row_index) as r1, any_value(fp.table_index) as ti
from int_commitment_table_detail d
join int_footnote_position fp on fp.accession = d.accession and fp.context_id = d.context_id
where d.group_id = 'in_table_not_marked' and fp.row_index is not null
group by 1, 2;
create temp table blk as
select distinct sp.accession, sp.company_key
from span sp
join stg_filed_document_row r on r.accession = sp.accession and r.table_index = sp.ti and r.row_index between sp.r0 - 3 and sp.r1 + 3
where not exists (select 1 from pub p where p.accession = r.accession and p.row_index = r.row_index)
    and regexp_matches(lower(array_to_string(r.cells, ' | ')), 'revolv|delayed draw|ddtl')
    and (nullif(trim(regexp_replace(regexp_replace(lower(coalesce(list_filter(r.cells, x -> trim(x) not in ('', '$'))[1], '')), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') = sp.company_key or regexp_matches(lower(trim(coalesce(list_filter(r.cells, x -> trim(x) not in ('', '$'))[1], ''))), '^(first|second|1st|2nd|senior|subordinated|unitranche|junior)'));
create temp table out as
select f.cik, f.accession, f.company_key, f.report_date, f.layout, f.table_is_equity
    , coalesce(regexp_matches(f.cells[f.unf_idx], '[1-9]'), false) as table_unfunded_positive
    , f.cells[f.unf_idx] as unfunded_cell, f.unf_idx
    , b.company_key is not null as block_unpublished_row
from feat f left join blk b on b.accession = f.accession and b.company_key = f.company_key;
create temp table pick as
select * from (select o.*, row_number() over (partition by cik order by md5(accession || company_key)) as n from out o
    where table_unfunded_positive and not table_is_equity and not block_unpublished_row) where n <= 3;
select p.cik, p.report_date, p.company_key, d.context_id, d.fair_value, o.commitment_status
    , (select array_to_string(list_filter(list_transform(r.cells, x -> trim(x)), x -> x not in ('', '$')), ' | ') from stg_filed_document_row r
       join int_footnote_position fp on fp.accession = d.accession and fp.context_id = d.context_id and r.accession = fp.accession and r.row_index = fp.row_index) as printed_row
    , (select list(f.footnote_key || ' (' || f.footnote_label || '): ' || left(t.text, 130)) from int_position_footnote f
       join int_footnote_printed t on t.accession = f.accession and t.footnote_key = f.footnote_key
       where f.accession = d.accession and f.context_id = d.context_id) as footnotes
from pick p
join int_commitment_table_detail d on d.accession = p.accession and d.company_key = p.company_key and d.group_id = 'in_table_not_marked'
join int_observation o on o.accession = d.accession and o.context_id = d.context_id
order by p.cik, p.report_date, p.company_key, d.context_id
