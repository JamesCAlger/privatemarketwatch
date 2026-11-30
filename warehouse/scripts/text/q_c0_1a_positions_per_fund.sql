-- C0 section 1: published positions after corrections per fund (the population every later table is held to), with positions that have a printed instrument text, positions with a production row (fact_observation) and the latest quarter per fund.
with p as (select cik, accession, context_id, report_date from int_row_corrected where is_published),
i as (select accession, context_id, value from int_name_corrected where field = 'instrument_text' and is_published),
f as (select cik, accession_number a, src_context_id c from fact_observation)
select p.cik, count(*) positions, count(i.value) with_instrument_text, count(*) - count(i.value) without_instrument_text,
       count(f.a) with_production_row, count(distinct p.report_date) as n_quarters, min(p.report_date) first_quarter, max(p.report_date) last_quarter,
       count(distinct lower(trim(regexp_replace(i.value, '\s+', ' ', 'g')))) distinct_instrument_texts
from p left join i using (accession, context_id) left join f on f.cik = p.cik and f.a = p.accession and f.c = p.context_id
group by p.cik order by p.cik
