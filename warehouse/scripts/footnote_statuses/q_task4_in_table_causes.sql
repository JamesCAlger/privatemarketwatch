-- Task 4 step 3b: features of every distinct (filing, company) of in_table_not_marked, read from the filing's own cells.
--   table_unfunded_positive  the company's row in the commitments table shows a non-zero unfunded amount (the column whose header says
--                            'unfunded'; older two-date layout: the first amount)
--   table_is_equity          the table's header says equity (Ares prints a private equity commitments table beside the loan table)
--   block_unpublished_row    a row of the same company sits beside its published rows in the schedule (the same name printed again, or a
--                            revolver or delayed draw line under the company's name) and is itself not a published position (a fair value
--                            printed as a dash, so there is no position to mark)
-- The sets are not exclusive. Prints the counts by fund, then the unexplained rest.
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
    and (nullif(trim(regexp_replace(regexp_replace(lower(coalesce(list_filter(r.cells, x -> trim(x) not in ('', '$'))[1], '')), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') = sp.company_key
        or (regexp_matches(lower(array_to_string(r.cells, ' | ')), 'revolv|delayed draw|ddtl')
            and regexp_matches(lower(trim(coalesce(list_filter(r.cells, x -> trim(x) not in ('', '$'))[1], ''))), '^(first|second|1st|2nd|senior|subordinated|unitranche|junior)')));
create temp table out as
select f.cik, f.accession, f.company_key, f.report_date, f.layout, f.table_is_equity
    , coalesce(regexp_matches(f.cells[f.unf_idx], '[1-9]'), false) as table_unfunded_positive
    , f.cells[f.unf_idx] as unfunded_cell, f.unf_idx
    , b.company_key is not null as block_unpublished_row
from feat f left join blk b on b.accession = f.accession and b.company_key = f.company_key;
select cik, count(*) as company_filings, count(*) filter (where unf_idx is null) as no_unf_col
    , count(*) filter (where not table_unfunded_positive) as table_unfunded_zero
    , count(*) filter (where table_unfunded_positive and table_is_equity) as positive_equity_table
    , count(*) filter (where table_unfunded_positive and not table_is_equity and block_unpublished_row) as positive_debt_unpublished_row
    , count(*) filter (where table_unfunded_positive and not table_is_equity and not block_unpublished_row) as positive_debt_no_unpublished_row
from out group by 1 order by 1
