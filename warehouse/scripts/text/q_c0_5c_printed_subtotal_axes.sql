-- C0 section 5: the tagged fair-value facts (us-gaap:InvestmentOwnedAtFairValue) that sit in the printed "Total ..." rows of the schedule tables for each fund's latest two filings, by kind (text pattern of q_c0_5a) and the set of axes on the fact's context. Shows whether a printed class subtotal row is tied to a single-axis class context of q_c0_4 (axes = one class axis) or to a breakdown (industry, affiliation, entity axes), and how many printed rows carry no fair-value fact.
with a as (select cik, accession, max(report_date) rd from int_text_name_read group by all),
lq as (select cik, accession, rd, dense_rank() over (partition by cik order by rd desc) rk from a),
r as (
  select lq.cik, lq.rd, d.accession, d.row_index, d.fact_count,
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
),
cm as (select accession, context_id, regexp_extract(axis, '[^:]+$') axis from stg_filed_context_member),
sig as (select accession, context_id, string_agg(axis, ' + ' order by axis) axes from cm group by all),
fv as (
  select p.accession, p.row_index, p.context_id from stg_filed_fact_placement p
  where p.concept = 'us-gaap:InvestmentOwnedAtFairValue'
)
select k.cik, k.kind, coalesce(sig.axes, '(no member: entity-level context)') as axes_on_context, count(*) as fair_value_facts, count(distinct (k.accession, k.row_index)) as rows
from k join fv on fv.accession = k.accession and fv.row_index = k.row_index left join sig on sig.accession = fv.accession and sig.context_id = fv.context_id
group by all order by k.cik, k.kind, fair_value_facts desc
