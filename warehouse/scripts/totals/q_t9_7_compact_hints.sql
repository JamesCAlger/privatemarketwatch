-- T9: seeded bundles whose seeded member row is compact (no cells): their hints, hint rows, span and size
with m as (
    select unit_key, case_kind, role, cast(expected_rows as integer) as exp_row
    from read_csv('text_runs/2026-11-30_block_run1/manifest.tsv', delim = '\t', header = true, all_varchar = true)
    where "set" = 'seeded'
), j as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, block, rows, rows_omitted
    from read_json('text_runs/2026-11-30_block_run1/bundles/seeded/*.json', filename = true, maximum_object_size = 200000000)
)
select m.unit_key, m.case_kind, m.role, m.exp_row, j.block.level, j.block.hints, j.block.hint_rows, len(j.rows) as n_rows, j.rows_omitted,
    len(list_filter(j.rows, x -> x.cells is null)) as compact_rows,
    list_filter(j.rows, x -> x.i = m.exp_row)[1].cells is null as seeded_compact
from m join j using (unit_key)
where m.role = 'enclosing' order by seeded_compact desc, n_rows
