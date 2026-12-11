-- Slice I task I5: why the sheet basis of q_i5_5 finds more multi-sector texts than the plan basis. For the sheet-basis texts
-- with more than one production sector, per fund: the positions whose production sector is not the text's commonest
-- production sector (the minority), split by whether production holds an industry text for the row
-- (stg_holdings.extracted_industry; none means production's sector came from its company path) and by the warehouse's
-- industry_fill_source (printed or filled from the issuer). Reads production (stg_holdings). Read only.
with prod as (
    select accession_number as accession, src_context_id as context_id, mode(gics_sector) as sector
        , bool_or(nullif(trim(extracted_industry), '') is not null) as prod_has_text
    from stg_holdings where accounting_record_class is distinct from 'underlying_schedule' group by 1, 2
)

, j as (
    select g.cik, g.industry_filled, r.industry_fill_source, pr.sector, pr.prod_has_text
    from int_industry_gics g
    join int_industry_read r on r.accession = g.accession and r.context_id = g.context_id
    left join prod pr on pr.accession = g.accession and pr.context_id = g.context_id
    where g.industry_filled is not null
)

, multi as (
    select cik, industry_filled, mode(sector) as major from j where sector is not null
    group by 1, 2 having count(distinct sector) > 1
)

select j.cik, j.industry_fill_source, coalesce(j.prod_has_text, false) as prod_has_text, count(*) as minority_positions
    , count(distinct j.industry_filled) as texts
from j join multi m on m.cik = j.cik and m.industry_filled = j.industry_filled
where j.sector is not null and j.sector <> m.major
group by 1, 2, 3
order by 1, 2, 3
