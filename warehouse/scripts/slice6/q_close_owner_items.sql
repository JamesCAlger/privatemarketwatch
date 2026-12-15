-- Slice 6 close (2026-12-15): the open and unclear owner items of the earlier slices (docs/s10a_owner_items.csv), grouped, then
-- listed short. Run from warehouse/. Read-only.
with i as (select * from read_csv('docs/s10a_owner_items.csv', header = true, all_varchar = true) where state in ('open', 'unclear'))
select 'group' as part, state, kind, coalesce(settles_in, '-') as settles_in, cast(count(*) as varchar) as n_or_id, '' as question from i group by all
union all
select 'item', state, kind, coalesce(settles_in, '-'), item_id, left(question, 150) from i
order by 1, 2, 3, 4, 5
