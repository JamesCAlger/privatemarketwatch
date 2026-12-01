-- T9: in each seeded bundle, is the seeded member's row shown, and with its printed cells (full) or compact (no cells)?
with m as (
    select unit_key, case_kind, role, expected_cause, cast(expected_rows as integer) as exp_row
    from read_csv('text_runs/2026-11-30_block_run1/manifest.tsv', delim = '\t', header = true, all_varchar = true)
    where "set" = 'seeded'
), b as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, unnest(rows) as r
    from read_json('text_runs/2026-11-30_block_run1/bundles/seeded/*.json', filename = true, maximum_object_size = 200000000)
)
select m.case_kind, m.role,
    count(distinct m.unit_key) as bundles,
    count(distinct m.unit_key) filter (where b.r.i = m.exp_row) as row_shown,
    count(distinct m.unit_key) filter (where b.r.i = m.exp_row and b.r.cells is not null) as row_with_cells
from m left join b on b.unit_key = m.unit_key
group by 1, 2 order by 1, 2
