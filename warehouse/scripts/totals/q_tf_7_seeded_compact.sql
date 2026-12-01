-- Totals slice, second final review (2026-12-01, review 2 minor 1; the review's q1, copied here from its scratch folder).
-- Every seeded unit of the T9 block run whose seeded row is shown without cells (compacted), with both orders' causes.
-- Reads the run folder only (text_runs/2026-11-30_block_run1: manifest.tsv, bundles/seeded/*.json, proposals/*.json).
-- Measured 2026-12-01: 6 units (the 2 enclosing bundles of t7-11, a 12,345.6-unit change, read right in both orders; the
-- 4 compacted bundles of the two changes within 2 units, t7-14 and t7-15, read as rounding). Read-only. Run from warehouse/.
with manifest as (
    select * from read_csv('text_runs/2026-11-30_block_run1/manifest.tsv', delim = '\t', header = true, all_varchar = true, quote = '')
    where "set" = 'seeded'
), bundle as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, rows
    from read_json('text_runs/2026-11-30_block_run1/bundles/seeded/*.json', filename = true, format = 'auto', maximum_object_size = 100000000)
), sr as (
    select b.unit_key, bool_or(r.cells is not null) as has_cells
    from bundle b, unnest(b.rows) as u(r)
    join manifest m on m.unit_key = b.unit_key and list_contains(string_split(m.expected_rows, ','), cast(r.i as varchar))
    group by 1
), reply as (
    select regexp_extract(filename, '([0-9a-f]{16})_(fwd|rev)\.json$', 1) as unit_key, regexp_extract(filename, '_(fwd|rev)\.json$', 1) as ord, cause
    from read_json('text_runs/2026-11-30_block_run1/proposals/*.json', filename = true, format = 'auto')
)
select m.unit_key, m.source_id, m.case_kind, m.difference_units, m.expected_cause, s.has_cells
  , max(r.cause) filter (where r.ord='fwd') fwd, max(r.cause) filter (where r.ord='rev') rev
from manifest m left join sr s using (unit_key) left join reply r using (unit_key)
where s.has_cells is distinct from true
group by all order by 2
