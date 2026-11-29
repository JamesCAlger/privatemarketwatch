with sixty as (
    select r.accession, r.context_id, r.cik, r.report_date, r.role_filed, r.role, r.row_correction_ids, r.row_reason
    from int_row_corrected r
    left join int_page_name_cell pc on pc.accession = r.accession and pc.context_id = r.context_id
    where r.is_published and pc.accession is null
)
, facts as (
    select s.accession, s.context_id, count(distinct f.fact_id) as facts
        , count(distinct pl.fact_id) filter (where pl.row_index is not null and not pl.in_hidden) as placed_facts
        , count(distinct pl.row_index) filter (where pl.row_index is not null and not pl.in_hidden) as placed_rows
        , string_agg(distinct f.concept_local, ',') as concepts
    from sixty s
    join stg_filed_fact f on f.accession = s.accession and f.context_id = s.context_id
    left join stg_filed_fact_placement pl on pl.accession = f.accession and pl.fact_id = f.fact_id
    group by 1, 2
)
select s.cik, s.role_filed, s.role, sr.is_published as pub_before, pp.placement_status, s.row_reason
    , f.placed_rows, count(*) as n, min(f.concepts) as ex_concepts
from sixty s
left join int_source_row sr on sr.accession = s.accession and sr.context_id = s.context_id
left join int_page_position pp on pp.accession = s.accession and pp.context_id = s.context_id
left join facts f on f.accession = s.accession and f.context_id = s.context_id
group by all order by 1, 2, 3
