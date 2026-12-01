-- T9: bundles per set, how many have compact rows (a span of more than 60 rows), rows shown and characters
with j as (
    select regexp_extract(filename, 'bundles[\\/](seeded|real)[\\/]', 1) as set_name, rows, rows_omitted
    from read_json('text_runs/2026-11-30_block_run1/bundles/*/*.json', filename = true, maximum_object_size = 200000000)
)
select set_name, count(*) as bundles,
    count(*) filter (where len(list_filter(rows, x -> x.cells is null)) > 0) as with_compact_rows,
    sum(len(rows)) as rows_shown, sum(len(list_filter(rows, x -> x.cells is null))) as compact_rows, sum(rows_omitted) as rows_omitted
from j group by 1 order by 1
