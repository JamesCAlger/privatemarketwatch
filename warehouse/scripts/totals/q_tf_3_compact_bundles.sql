-- Totals slice final fix wave (2026-12-01, ruling 24): which agent proposals of the T9 block run were made on a bundle
-- whose member rows were compacted away (a member row, k = 'member', with no "cells": its printed cells were not shown).
-- Reads the run folder only (text_runs/2026-11-30_block_run1: bundles/real/*.json and block_proposals.tsv); no table.
-- Counts: real proposals in block_proposals.tsv, those where fwd and rev agree, by agreed cause and by compact or full
-- bundle. Read-only. Run from warehouse/.
with bundle as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, rows
    from read_json('text_runs/2026-11-30_block_run1/bundles/real/*.json', filename = true, format = 'auto',
        maximum_object_size = 100000000)
)

, compact as (
    select unit_key
        , count(*) filter (where r.k = 'member' and r.cells is null) as compact_members
        , count(*) filter (where r.k = 'member') as members_shown
    from bundle, unnest(rows) as u(r)
    group by unit_key
)

, prop as (
    select * from read_csv('text_runs/2026-11-30_block_run1/block_proposals.tsv', delim = '\t', header = true,
        all_varchar = true, quote = '', escape = '\')
)

, joined as (
    select p.agree, p.cause, case when c.compact_members > 0 then 'compact' else 'full' end as bundle_shape
    from prop p
    left join compact c on c.unit_key = p.unit_key
)

select agree, cause, bundle_shape, count(*) as proposals from joined group by all
union all
select agree, '(any cause)', bundle_shape, count(*) from joined group by all
union all
select agree, '(any cause)', '(any)', count(*) from joined group by all
order by 1, 2, 3
