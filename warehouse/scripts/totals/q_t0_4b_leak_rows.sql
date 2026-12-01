-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_4b_leak_rows.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 4, double recognition and leaks
-- Rule set: none (role counts, no block sums)
-- Read-only: select only, no write.
-- q_t_4b: the leak rows of q_t_4a listed (label, context, role rule and reason, fair value).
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
select t.report_date, t.row_index, t.label[1:60] as lbl, v.context_id, sr.role, sr.role_rule, sr.reason[1:90] as why, round(v.value_numeric / 1e6, 3) fv_m,
  cf.identifier_label[1:60] as id_label
from tot t join fvp v on v.accession = t.accession and v.row_index = t.row_index
join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
left join int_context_feature cf on cf.accession = v.accession and cf.context_id = v.context_id
where sr.role in ('position', 'unresolved')
order by t.report_date, t.row_index
