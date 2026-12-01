-- Totals slice T12, final counts: the paid block-agent run of T9 (folder text_runs/2026-11-30_block_run1/), from its own
-- files, not from the database: cost from usage.csv at the prices of scripts/text/cost_guard.py (2 and 10 USD per million
-- input and output tokens, 0.10 cache read, 2.50 cache write); seeded accuracy from the parsed replies (proposals/*.json)
-- against the expected cause and row of manifest.tsv; real causes where both orders agree (block_proposals.tsv). Reads
-- files only (the database argument of the runner is not used). Run from warehouse/.
with usage as (
    select * from read_csv('text_runs/2026-11-30_block_run1/usage.csv', header = true)
)
, manifest as (
    select * from read_csv('text_runs/2026-11-30_block_run1/manifest.tsv', delim = '\t', header = true, all_varchar = true)
)
, reply as (
    select regexp_extract(filename, '([0-9a-f]{16})_(fwd|rev)\.json$', 1) as unit_key
        , regexp_extract(filename, '([0-9a-f]{16})_(fwd|rev)\.json$', 2) as ord
        , cause, list_transform(rows, x -> cast(x as varchar)) as rows
    from read_json('text_runs/2026-11-30_block_run1/proposals/*.json', filename = true, union_by_name = true)
)
, seeded as (
    select m.unit_key, m.case_kind, m.expected_cause, m.expected_rows
        , f.cause as fwd_cause, r.cause as rev_cause
        , list_contains(f.rows, m.expected_rows) as fwd_row, list_contains(r.rows, m.expected_rows) as rev_row
    from manifest m
    left join reply f on f.unit_key = m.unit_key and f.ord = 'fwd'
    left join reply r on r.unit_key = m.unit_key and r.ord = 'rev'
    where m."set" = 'seeded'
)
, proposals as (
    select * from read_csv('text_runs/2026-11-30_block_run1/block_proposals.tsv', delim = '\t', header = true, all_varchar = true)
)
select 'cost' as part, null as k
    , cast(round(sum("in" * 2.0 + "out" * 10.0 + cache_read * 0.10 + cache_write * 2.50) / 1e6, 4) as varchar) as v1
    , cast(count(*) as varchar) as v2, null as v3, null as v4
from usage
union all
select 'seeded', coalesce(case_kind, '(all)')
    , cast(count(*) as varchar) || ' units'
    , cast(count(*) filter (where fwd_cause = expected_cause) as varchar) || ' fwd right, '
      || cast(count(*) filter (where rev_cause = expected_cause) as varchar) || ' rev right'
    , cast(count(*) filter (where fwd_row) as varchar) || ' fwd row, ' || cast(count(*) filter (where rev_row) as varchar) || ' rev row'
    , cast(count(*) filter (where fwd_cause = rev_cause) as varchar) || ' repeat agree'
from seeded group by rollup (case_kind)
union all
select 'real_agree', agree, cast(count(*) as varchar), null, null, null from proposals group by agree
union all
select 'real_cause_both_agree', cause, cast(count(*) as varchar), fix_kind, null, null
from proposals where agree = 'yes' group by cause, fix_kind
order by part, k
