-- C0 section 5: rows of the investment schedule tables (int_page_schedule) whose first non-empty cell starts with "Total" (stg_filed_document_row), per fund and filing for each fund's latest two filings, by kind read from the text alone: class_total (a class word: lien, debt, equity, secured, structured finance, preferred, notes, loan), affiliation_total (controlled or affiliated, no class word), grand_total (investments, investment portfolio, portfolio investments), other_total (industry subtotals and the rest). rows_with_fact: rows carrying at least one tagged fact (fact_count > 0). A text-pattern reading; the list of texts is in q_c0_5b.
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
lq as (select cik, accession, rd, dense_rank() over (partition by cik order by rd desc) rk from a),
r as (
  select lq.cik, lq.rd, lq.rk, d.accession, d.row_index, d.fact_count,
         lower(regexp_replace(trim(list_filter(d.cells, x -> trim(x) <> '')[1]), '\s+', ' ', 'g')) t
  from stg_filed_document_row d join lq using (accession) join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
  where lq.rk <= 2
),
k as (
  select *, case
    when regexp_matches(t, 'lien|debt|equity|secured|structured finance|preferred|notes|loan') then 'class_total'
    when regexp_matches(t, 'controlled|affiliated') then 'affiliation_total'
    when regexp_matches(t, '^total (investments|investment portfolio|portfolio investments)') then 'grand_total'
    else 'other_total' end as kind
  from r where regexp_matches(t, '^total')
)
select cik, rd as report_date, accession, kind, count(*) as total_rows, count(*) filter (where fact_count > 0) rows_with_fact, sum(fact_count) facts
from k group by all order by cik, rd desc, kind
