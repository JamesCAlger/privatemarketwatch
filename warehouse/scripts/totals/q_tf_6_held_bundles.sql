-- Totals slice final fix wave (2026-12-01, ruling 24): the 10 agreeing `rounding` proposals of the T9 block run made on a
-- bundle with compacted member rows (held by record_block_proposals.py). Per unit: member count, compacted member rows,
-- rows in the bundle, the bundle's size in characters today, and the average characters of a full row in the same bundle
-- (to estimate a re-run with full rows). Reads the run folder only. Read-only. Run from warehouse/.
with bundle as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, block, rows, rows_omitted
    from read_json('text_runs/2026-11-30_block_run1/bundles/real/*.json', filename = true, format = 'auto',
        maximum_object_size = 100000000)
)

, size as (
    select regexp_extract(filename, '([0-9a-f]{16})\.json$', 1) as unit_key, length(content) as chars
    from read_text('text_runs/2026-11-30_block_run1/bundles/real/*.json')
)

, per_row as (
    select b.unit_key
        , count(*) as rows_shown
        , count(*) filter (where r.k = 'member' and r.cells is null) as compact_members
        , avg(length(to_json(r))) filter (where r.cells is not null) as avg_full_row_chars
    from bundle b, unnest(b.rows) as u(r)
    group by b.unit_key
)

, prop as (
    select * from read_csv('text_runs/2026-11-30_block_run1/block_proposals.tsv', delim = '\t', header = true,
        all_varchar = true, quote = '', escape = '\')
)

select p.unit_key, p.finding_id, b.block.member_count as member_count, r.compact_members, r.rows_shown, b.rows_omitted
    , s.chars, round(r.avg_full_row_chars) as avg_full_row_chars
    , round(s.chars + r.compact_members * (r.avg_full_row_chars - 40) + b.rows_omitted * r.avg_full_row_chars)
        as est_full_chars
from prop p
join per_row r on r.unit_key = p.unit_key
join bundle b on b.unit_key = p.unit_key
join size s on s.unit_key = p.unit_key
where p.agree = 'yes' and p.cause = 'rounding' and r.compact_members > 0
union all
select '(all 10)', null, sum(b.block.member_count), sum(r.compact_members), sum(r.rows_shown), sum(b.rows_omitted), sum(s.chars)
    , null, round(sum(s.chars + r.compact_members * (r.avg_full_row_chars - 40) + b.rows_omitted * r.avg_full_row_chars))
from prop p
join per_row r on r.unit_key = p.unit_key
join bundle b on b.unit_key = p.unit_key
join size s on s.unit_key = p.unit_key
where p.agree = 'yes' and p.cause = 'rounding' and r.compact_members > 0
order by 1
