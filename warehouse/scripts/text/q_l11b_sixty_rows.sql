with sixty as (
    select r.accession, r.context_id, r.cik, r.report_date, r.role_filed
    from int_row_corrected r
    left join int_page_name_cell pc on pc.accession = r.accession and pc.context_id = r.context_id
    where r.is_published and pc.accession is null
)
, facts as (
    select s.accession, s.context_id, count(distinct f.fact_id) as facts
        , count(distinct pl.fact_id) filter (where pl.row_index is not null and not pl.in_hidden) as placed_facts
        , count(distinct pl.fact_id) filter (where pl.row_index is not null and pl.in_hidden) as hidden_facts
        , min(pl.row_index) filter (where pl.row_index is not null and not pl.in_hidden) as row_index
        , string_agg(distinct f.concept_local, ',') as concepts
    from sixty s
    join stg_filed_fact f on f.accession = s.accession and f.context_id = s.context_id
    left join stg_filed_fact_placement pl on pl.accession = f.accession and pl.fact_id = f.fact_id
    group by 1, 2
)
select right(s.cik,4) as cik, s.report_date, s.role_filed, f.facts, f.placed_facts, f.hidden_facts, f.row_index, f.concepts
    , left(n.value, 60) as issuer_now, n.reason
from sixty s
left join facts f on f.accession = s.accession and f.context_id = s.context_id
left join int_name_corrected n on n.accession = s.accession and n.context_id = s.context_id and n.field = 'issuer'
order by 1, 2, f.row_index
