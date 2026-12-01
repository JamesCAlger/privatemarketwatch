-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_4a_leaks.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 4, double recognition and leaks
-- Rule set: none (role counts, no block sums)
-- Read-only: select only, no write.
-- q_t_4a: leaks. Printed total rows (schedule tables of every selected filing with positions, int_page_schedule; first
-- non-empty cell starts with 'total') whose visible fair-value fact sits on a context with role position or unresolved
-- (int_source_row), per fund and quarter, with the fair value. Also the same rows' context roles in all.
with sched as (select accession, table_index, cik, report_date from int_page_schedule),
tr as (
  select s.cik, s.report_date, d.accession, d.row_index,
    trim(regexp_replace(coalesce(list_filter(d.cells, x -> trim(regexp_replace(x, '[\s\x{00A0}]+', ' ', 'g')) <> '')[1], ''), '[\s\x{00A0}]+', ' ', 'g')) as label
  from stg_filed_document_row d join sched s on s.accession = d.accession and s.table_index = d.table_index
), tot as (select * from tr where regexp_matches(lower(label), '^total')),
fvp as (
  select p.accession, p.row_index, p.context_id, f.value_numeric
  from stg_filed_fact_placement p join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  where f.concept_local = 'InvestmentOwnedAtFairValue' and f.concept_namespace glob 'http://fasb.org/us-gaap/*' and not p.in_hidden
)
select t.cik, t.report_date, coalesce(sr.role, '(no role row)') as row_role, count(distinct (t.accession, t.row_index)) total_rows,
  count(distinct (t.accession, t.row_index)) filter (where sr.is_published) published_rows,
  round(sum(v.value_numeric) / 1e6, 3) fv_m
from tot t join fvp v on v.accession = t.accession and v.row_index = t.row_index
left join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
group by all
having row_role in ('position', 'unresolved')
order by t.cik, t.report_date


