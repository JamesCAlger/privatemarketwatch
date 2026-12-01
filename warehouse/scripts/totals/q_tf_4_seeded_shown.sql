-- Totals slice final fix wave (2026-12-01, rulings 24 and the seeded-score minor): for every seeded unit of the T9 block
-- run, whether the seeded row (manifest expected_rows) was shown with its cells in the bundle, and whether both orders
-- (fwd, rev) named the expected cause. Part 'unit': the change units within 2 printing units and every unit whose cause
-- was missed. Part 'case': scores per case (21 cases over 40 bundles; the enclosing blocks of one case are not
-- independent). Reads the run folder only (text_runs/2026-11-30_block_run1). Read-only. Run from warehouse/.
with manifest as (
    select * from read_csv('text_runs/2026-11-30_block_run1/manifest.tsv', delim = '\t', header = true, all_varchar = true,
        quote = '')
    where "set" = 'seeded'
)

, bundle as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, rows
    from read_json('text_runs/2026-11-30_block_run1/bundles/seeded/*.json', filename = true, format = 'auto',
        maximum_object_size = 100000000)
)

, seeded_row as (
    select b.unit_key
        , bool_or(r.cells is not null) as seeded_row_has_cells
        , count(*) as seeded_row_present
    from bundle b, unnest(b.rows) as u(r)
    join manifest m on m.unit_key = b.unit_key and cast(r.i as varchar) = m.expected_rows
    group by b.unit_key
)

, reply as (
    select regexp_extract(filename, '([0-9a-f]{16})_(fwd|rev)\.json$', 1) as unit_key
        , regexp_extract(filename, '_(fwd|rev)\.json$', 1) as ord, cause
    from read_json('text_runs/2026-11-30_block_run1/proposals/*.json', filename = true, format = 'auto')
)

, unit as (
    select m.unit_key, m.source_id as case_id, m.case_kind, m.role, m.expected_cause, m.expected_rows
        , abs(try_cast(m.difference_units as double)) <= 2 as within_2_units
        , coalesce(s.seeded_row_has_cells, false) as seeded_row_has_cells
        , coalesce(s.seeded_row_present, 0) > 0 as seeded_row_in_bundle
        , max(r.cause) filter (where r.ord = 'fwd') as fwd_cause
        , max(r.cause) filter (where r.ord = 'rev') as rev_cause
    from manifest m
    left join seeded_row s on s.unit_key = m.unit_key
    left join reply r on r.unit_key = m.unit_key
    group by all
)

select 'unit' as part, unit_key, case_id, case_kind, role, within_2_units, seeded_row_in_bundle, seeded_row_has_cells
    , expected_cause, fwd_cause, rev_cause, null::bigint as units, null::bigint as units_right
from unit
where (case_kind = 'change' and within_2_units) or fwd_cause is distinct from expected_cause
    or rev_cause is distinct from expected_cause
union all
select 'case', null, case_id, any_value(case_kind), null, null, null, null, any_value(expected_cause), null, null
    , count(*), count(*) filter (where fwd_cause = expected_cause and rev_cause = expected_cause)
from unit
group by case_id
union all
select 'summary', null, null, case_kind, null, null, null, null, null, null, null
    , count(distinct case_id), count(distinct case_id) filter (where case_id not in (
        select case_id from unit where fwd_cause is distinct from expected_cause or rev_cause is distinct from expected_cause))
from unit
group by rollup (case_kind)
order by part, case_id, unit_key
