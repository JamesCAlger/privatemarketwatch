-- Fix round 1: q_t4_10_field_moves.sql run against the version 3 snapshot (scratch/2026-11-30_totals_t4/snap/*_v3.parquet, taken
-- from the build of f062ec27) instead of 5b6056eb: what version 4 moved against version 3.
-- T4: published fields that moved, old (snapshot at 5b6056eb, scratch/2026-11-30_totals_t4/snap) against new (current
-- tables), one row per (fund, field, defect) with counts. Names: int_name_corrected (the published basis after
-- corrections), fields issuer and instrument_text (value). Class: int_class_position (category, lien, instrument_type,
-- issuer_kind). A position counts when the value differs (is distinct from) or the row exists on one side only. The
-- defect is the one q_t4_8_path_moves.sql gives the position's heading path (same CTEs); 'no_path_move' where the path
-- did not change. Read-only. Run from warehouse/.
with b as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_position_heading_v3.parquet'))
, a as (select * from int_position_heading)
, hb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_page_heading_v3.parquet'))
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
, nb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_name_corrected_v3.parquet'))
, cb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_class_position_v3.parquet'))
, field_move as (
    select coalesce(x.accession, y.accession) as accession, coalesce(x.context_id, y.context_id) as context_id
        , coalesce(x.field, y.field) as field, x.value as old_value, y.value as new_value
    from nb x full join int_name_corrected y on y.accession = x.accession and y.context_id = x.context_id and y.field = x.field
    where x.value is distinct from y.value or x.accession is null or y.accession is null
    union all
    select coalesce(x.accession, y.accession), coalesce(x.context_id, y.context_id), f.field
        , case f.field when 'category' then x.category when 'lien' then x.lien when 'instrument_type' then x.instrument_type
              else x.issuer_kind end
        , case f.field when 'category' then y.category when 'lien' then y.lien when 'instrument_type' then y.instrument_type
              else y.issuer_kind end
    from cb x full join int_class_position y on y.accession = x.accession and y.context_id = x.context_id
    cross join (values ('category'), ('lien'), ('instrument_type'), ('issuer_kind')) f(field)
    where (case f.field when 'category' then x.category when 'lien' then x.lien when 'instrument_type' then x.instrument_type
              else x.issuer_kind end)
          is distinct from
          (case f.field when 'category' then y.category when 'lien' then y.lien when 'instrument_type' then y.instrument_type
              else y.issuer_kind end)
       or x.accession is null or y.accession is null
)
select s.cik, f.field, coalesce(c.defect, 'no_path_move') as defect, count(*) as positions
    , min(f.accession || '|' || f.context_id || ' : ' || coalesce(f.old_value, '(null)') || ' -> ' || coalesce(f.new_value, '(null)')) as example
from field_move f
join (select distinct accession, cik from int_page_schedule) s on s.accession = f.accession
left join classed c on c.accession = f.accession and c.context_id = f.context_id
group by all
order by 1, 2, 3
