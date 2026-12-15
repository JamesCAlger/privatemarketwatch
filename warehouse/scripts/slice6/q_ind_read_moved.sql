-- Slice 6 S5 industry rulings (2026-12-15): int_industry_read before and after the build, by fund, heading kind and which columns
-- moved (industry_text, status, grade, industry_filled, fill source, source filing, fill_skipped, fill_empty_reason). The before copy is
-- in the session's scratch folder (change the path to rerun). Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
select coalesce(a.cik, x.cik) as cik, coalesce(a.not_industry_kind, x.not_industry_kind, '-') as not_industry_kind
     , a.accession is null or x.accession is null as one_side
     , a.industry_text is distinct from x.industry_text as text_moved
     , a.status is distinct from x.status as status_moved
     , a.grade is distinct from x.grade as grade_moved
     , a.industry_filled is distinct from x.industry_filled as filled_moved
     , a.industry_fill_source is distinct from x.industry_fill_source as source_moved
     , a.fill_from_accession is distinct from x.fill_from_accession as from_accession_moved
     , a.fill_skipped is distinct from x.fill_skipped as skipped_moved
     , coalesce(x.fill_empty_reason, '-') || ' -> ' || coalesce(a.fill_empty_reason, '-') as empty_reason
     , coalesce(x.industry_fill_source, '-') || ' -> ' || coalesce(a.industry_fill_source, '-') as fill_source
     , count(*) as positions
from main.int_industry_read a
full outer join b.main.int_industry_read x on x.accession = a.accession and x.context_id = a.context_id
where a.accession is null or x.accession is null
   or a.industry_text is distinct from x.industry_text or a.status is distinct from x.status or a.grade is distinct from x.grade
   or a.industry_filled is distinct from x.industry_filled or a.industry_fill_source is distinct from x.industry_fill_source
   or a.fill_from_accession is distinct from x.fill_from_accession or a.fill_skipped is distinct from x.fill_skipped
   or a.fill_empty_reason is distinct from x.fill_empty_reason
group by all
order by 1, 2
