-- Fix round 1: published positions whose heading path (int_position_heading: level and heading row) differs between the
-- version 3 snapshot (scratch/2026-11-30_totals_t4/snap/int_position_heading_v3.parquet) and version 4, per fund, and the
-- close rule of the nearest closing row above the position whose rule moved (int_page_heading_close against its v3
-- snapshot). Read-only. Run from warehouse/.
with b as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_position_heading_v3.parquet'))
, a as (select * from int_position_heading)
, pb as (select accession, context_id, list(heading_level || ':' || heading_row_index order by heading_level) as path from b group by all)
, pa as (select accession, context_id, list(heading_level || ':' || heading_row_index order by heading_level) as path from a group by all)
, moved as (
    select coalesce(pb.accession, pa.accession) as accession, coalesce(pb.context_id, pa.context_id) as context_id
    from pb full join pa on pa.accession = pb.accession and pa.context_id = pb.context_id
    where pb.path is distinct from pa.path
)
, cb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_page_heading_close_v3.parquet'))
, close_moved as (
    select c.cik, x.close_by as old_by, c.close_by as new_by, coalesce(x.close_level, -1) <> coalesce(c.close_level, -1) as level_moved
        , count(*) as rows_
    from int_page_heading_close c join cb x on x.accession = c.accession and x.row_index = c.row_index
    where x.close_by <> c.close_by or coalesce(x.close_level, -1) <> coalesce(c.close_level, -1)
    group by all
)
select 'path_moved' as k, s.cik, '' as old_by, '' as new_by, null::boolean as level_moved, count(*) as n
from moved m join (select distinct accession, cik from int_page_schedule) s on s.accession = m.accession
join int_page_position p on p.accession = m.accession and p.context_id = m.context_id and p.is_published
group by all
union all
select 'close_rule_moved', cik, old_by, new_by, level_moved, rows_ from close_moved
order by 1, 2, 3, 4
