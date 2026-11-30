-- T4: positions whose heading path (int_position_heading: level, heading row) changed, before (snapshot at 5b6056eb,
-- scratch/2026-11-30_totals_t4/snap) against after (current), per fund, published or not, with the defect behind each:
--   2  the new path holds a heading row that carries facts (int_page_heading.heading_with_facts)
--   3  a heading row on either path changed its continuation flag (a page-top repeat whose section a total closed)
--   1  a heading of the old path is gone and a total row of int_page_heading_close with close_level >= its level lies
--      between it and the position
--   unexplained  none of these.
-- Read-only. Run from warehouse/.
with b as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_position_heading_before.parquet'))
, a as (select * from int_position_heading)
, hb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_page_heading_before.parquet'))
, pos as (
    select accession, context_id, row_index, table_index, is_published from int_page_position where placement_status = 'one_row'
)
, pb as (select accession, context_id, list(heading_level || ':' || heading_row_index order by heading_level) as path
         from b group by all)
, pa as (select accession, context_id, list(heading_level || ':' || heading_row_index order by heading_level) as path
         from a group by all)
, moved as (
    select coalesce(pb.accession, pa.accession) as accession, coalesce(pb.context_id, pa.context_id) as context_id
        , pb.path as path_before, pa.path as path_after
    from pb full join pa on pa.accession = pb.accession and pa.context_id = pb.context_id
    where pb.path is distinct from pa.path
)
, d2 as (
    select distinct m.accession, m.context_id
    from moved m join a on a.accession = m.accession and a.context_id = m.context_id
    join int_page_heading h on h.accession = a.accession and h.row_index = a.heading_row_index and h.heading_with_facts
)
, d3 as (
    select distinct m.accession, m.context_id
    from moved m
    join (select accession, context_id, heading_row_index from a union all select accession, context_id, heading_row_index from b) x
        on x.accession = m.accession and x.context_id = m.context_id
    join int_page_heading h on h.accession = x.accession and h.row_index = x.heading_row_index
    join hb on hb.accession = h.accession and hb.row_index = h.row_index and hb.is_continuation <> h.is_continuation
)
, d1 as (
    select distinct m.accession, m.context_id
    from moved m
    join b on b.accession = m.accession and b.context_id = m.context_id
    join pos p on p.accession = m.accession and p.context_id = m.context_id
    join int_page_heading_close c
        on c.accession = b.accession and c.close_level >= b.heading_level
        and c.row_index > b.heading_row_index and c.row_index < p.row_index
    join int_page_heading h on h.accession = b.accession and h.row_index = b.heading_row_index
        and h.schedule_seq = c.schedule_seq
    where not exists (select 1 from a where a.accession = b.accession and a.context_id = b.context_id
                      and a.heading_row_index = b.heading_row_index and a.heading_level = b.heading_level)
)
, classed as (
    select m.*, p.is_published
        , case when d2.context_id is not null then '2' when d3.context_id is not null then '3'
               when d1.context_id is not null then '1' else 'unexplained' end as defect
    from moved m
    left join pos p on p.accession = m.accession and p.context_id = m.context_id
    left join d2 on d2.accession = m.accession and d2.context_id = m.context_id
    left join d3 on d3.accession = m.accession and d3.context_id = m.context_id
    left join d1 on d1.accession = m.accession and d1.context_id = m.context_id
)
select s.cik, c.defect, c.is_published, count(*) as positions
    , min(c.accession || '|' || c.context_id) as example
from classed c
join (select distinct accession, cik from int_page_schedule) s on s.accession = c.accession
group by all
order by 1, 2, 3
