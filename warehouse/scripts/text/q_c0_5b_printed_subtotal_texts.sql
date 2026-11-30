-- C0 section 5: the "Total ..." row texts of the investment schedule tables per fund (all filings), case-folded, with filings, rows, rows carrying a tagged fact, and the text-pattern kind used by q_c0_5a. Lists the texts for reading; industry subtotals are collapsed to one line per fund (kind other_total, count of distinct texts).
with a as (select distinct cik, accession from int_text_name_read),
r as (
  select a.cik, d.accession, d.fact_count, lower(regexp_replace(trim(list_filter(d.cells, x -> trim(x) <> '')[1]), '\s+', ' ', 'g')) t
  from stg_filed_document_row d join a using (accession) join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
),
k as (
  select *, case
    when regexp_matches(t, 'lien|debt|equity|secured|structured finance|preferred|notes|loan') then 'class_total'
    when regexp_matches(t, 'controlled|affiliated') then 'affiliation_total'
    when regexp_matches(t, '^total (investments|investment portfolio|portfolio investments)') then 'grand_total'
    else 'other_total' end as kind
  from r where regexp_matches(t, '^total')
),
g as (select cik, kind, t, count(*) as total_rows, count(distinct accession) as filings, count(*) filter (where fact_count > 0) as rows_with_fact from k group by all)
select cik, kind, t as text, total_rows, filings, rows_with_fact from g where kind <> 'other_total'
union all
select cik, kind, '(' || count(*) || ' distinct texts)', sum(total_rows), max(filings), sum(rows_with_fact) from g where kind = 'other_total' group by cik, kind
order by cik, kind, total_rows desc
