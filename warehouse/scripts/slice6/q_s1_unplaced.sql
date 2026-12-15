-- Slice 6 S1: published positions (int_row_corrected is_published) with no published row in int_page_position, by fund,
-- the row's reason (filed / promoted by a correction), the placement where int_page_position has the context at all,
-- and whether a maturity is held today and production holds one (stg_holdings, joined on accession and context).
with pub as (
    select accession, context_id, cik, report_date, row_reason from main.int_row_corrected where is_published
), pp as (
    select accession, context_id, is_published, placement_status from main.int_page_position
)
select p.cik, p.row_reason, coalesce(pp.placement_status || case when pp.is_published then '' else ' (not published there)' end, '(absent)') as placement
     , count(*) as n
     , count(*) filter (where f.value_date is not null) as maturity_held
     , count(*) filter (where try_cast(h.maturity_date as date) is not null) as production_maturity
from pub p
left join pp on pp.accession = p.accession and pp.context_id = p.context_id
left join main.int_field_corrected f on f.accession = p.accession and f.context_id = p.context_id and f.field = 'maturity_date'
left join main.stg_holdings h on h.accession_number = p.accession and h.src_context_id = p.context_id
where pp.accession is null or not pp.is_published
group by all order by 1, 2
