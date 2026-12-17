-- Task 4 step 3b: every distinct (filing, company) of marked_not_in_table in one cause, first match wins:
--   spelling      closest table company is the same name after dropping legal words and spaces, or jw >= 0.97
--   inside        one name (legal words dropped) is the start of the other
--   other_run     the company is in a commitments table of the same filing that int_commitment_company does not read (prior period or later run)
--   same_family   a table company shares the first word (4 or more letters) with the position's company
--   no_trace      none of the above: the filing's table does not list the company under any similar name
-- Needs the temp tables hit and tb of q_task4_marked_other_run.sql, so it repeats them.
create temp macro lw(x) as trim(regexp_replace(regexp_replace(' ' || x || ' ', ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g'), ' (inc|llc|ltd|limited|corp|corporation|lp|l p|co|company|s a r l|s r l|sas|sa|dac|the|units|plc|gmbh|llp) ', ' ', 'g'));
create temp table m as
select distinct cik, accession, company_key, report_date, split_part(company_key, ' ', 1) as w from int_commitment_table_detail where group_id = 'marked_not_in_table';
create temp table tb as
select distinct accession, table_index from stg_filed_document_row
where table_index is not null and accession in (select accession from m)
    and (regexp_matches(array_to_string(cells, ' | '), '(?i)commitment type.*commitment')
      or regexp_matches(array_to_string(cells, ' | '), '(?i)less: funded (equity )?commitments')
      or regexp_matches(array_to_string(cells, ' | '), '(?i)^portfolio company \| investment \| [a-z]+ \d+, \d{4} \| [a-z]+ \d+, \d{4}'));
create temp table hit as
select distinct m.accession, m.company_key
from m join tb on tb.accession = m.accession
join stg_filed_document_row r on r.accession = tb.accession and r.table_index = tb.table_index
where nullif(trim(regexp_replace(regexp_replace(lower(list_filter(r.cells, x -> trim(x) not in ('', '$'))[1]), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') = m.company_key;
create temp table sc as
select m.cik, m.accession, m.company_key, m.report_date, m.w, t.company_key as tk
    , jaro_winkler_similarity(m.company_key, t.company_key) as jw, lw(m.company_key) as n1, lw(t.company_key) as n2
from m join int_commitment_company t on t.accession = m.accession;
create temp table fl as
select cik, accession, company_key, report_date
    , bool_or(n1 = n2 or replace(n1, ' ', '') = replace(n2, ' ', '') or jw >= 0.97) as spelling
    , bool_or((starts_with(n1 || ' ', n2 || ' ') or starts_with(n2 || ' ', n1 || ' ')) and n1 <> '' and n2 <> '') as inside
    , bool_or(length(w) >= 4 and regexp_matches(tk, '(^| )' || w || '( |$)')) as same_family
from sc group by 1, 2, 3, 4;
select m.cik
    , count(*) as company_filings
    , count(*) filter (where f.spelling) as spelling
    , count(*) filter (where not coalesce(f.spelling, false) and f.inside) as inside
    , count(*) filter (where not coalesce(f.spelling, false) and not coalesce(f.inside, false) and h.company_key is not null) as other_run
    , count(*) filter (where not coalesce(f.spelling, false) and not coalesce(f.inside, false) and h.company_key is null and f.same_family) as same_family
    , count(*) filter (where not coalesce(f.spelling, false) and not coalesce(f.inside, false) and h.company_key is null and not coalesce(f.same_family, false)) as no_trace
from m left join fl f on f.accession = m.accession and f.company_key = m.company_key
left join hit h on h.accession = m.accession and h.company_key = m.company_key
group by 1 order by 1
