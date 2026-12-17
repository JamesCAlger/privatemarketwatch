-- Task 4 step 3b: of the marked_not_in_table company-filings, how many have the company in a commitments table of the SAME filing that
-- int_commitment_company does not read (a later run of tables: the prior period or joint ventures). The header regexes repeat the macro
-- commitment_table_layout.
create temp table m as
select distinct cik, accession, company_key from int_commitment_table_detail where group_id = 'marked_not_in_table';
create temp table tb as
select distinct accession, table_index from stg_filed_document_row
where table_index is not null and accession in (select accession from m)
    and (regexp_matches(array_to_string(cells, ' | '), '(?i)commitment type.*commitment')
      or regexp_matches(array_to_string(cells, ' | '), '(?i)less: funded (equity )?commitments')
      or regexp_matches(array_to_string(cells, ' | '), '(?i)^portfolio company \| investment \| [a-z]+ \d+, \d{4} \| [a-z]+ \d+, \d{4}'));
create temp table hit as
select distinct m.cik, m.accession, m.company_key
from m
join tb on tb.accession = m.accession
join stg_filed_document_row r on r.accession = tb.accession and r.table_index = tb.table_index
where nullif(trim(regexp_replace(regexp_replace(lower(list_filter(r.cells, x -> trim(x) not in ('', '$'))[1]), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') = m.company_key;
select m.cik, count(*) as company_filings, count(h.company_key) as in_other_commitment_table
from m left join hit h on h.accession = m.accession and h.company_key = m.company_key
group by 1 order by 1
