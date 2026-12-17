-- Task 4 step 3b: for every distinct (filing, company) of marked_not_in_table, the companies of the filing's commitments table that share its
-- first word (4 or more letters), and the number of other cells of the filing's tables that hold that first word (outside the position's row).
-- A first-word hit in the table means the table may list the company under another name; none means the table does not list it at all.
create temp table m as
select distinct d.cik, d.accession, d.company_key, d.report_date, split_part(d.company_key, ' ', 1) as w
    , any_value(d.example) as example, count(*) as positions, sum(d.fair_value) as fv
from int_commitment_table_detail d where d.group_id = 'marked_not_in_table' group by 1, 2, 3, 4, 5;
select m.cik, m.report_date, m.company_key, m.positions
    , (select list(distinct c.company_text) from int_commitment_company c where c.accession = m.accession and length(m.w) >= 4
        and regexp_matches(c.company_key, '(^| )' || m.w || '( |$)')) as table_first_word_hits
    , (select count(*) from stg_filed_document_row r where r.accession = m.accession and length(m.w) >= 4
        and regexp_matches(lower(array_to_string(r.cells, ' | ')), '(^|[^a-z])' || m.w || '([^a-z]|$)')) as rows_with_word
from m order by m.cik, m.report_date, m.company_key
