-- Text slice I task I8: the wh_ columns of fact_observation are joined on and add no row. Error, ceiling 0.
-- (a) The fact holds as many rows as stg_holdings (production's rows; fact_observation_matches_staging checks count and fair value).
-- (b) No (accession, context id) of a fact row matches more than one row of any model the wh_ columns come from: a second
--     warehouse position on one key would duplicate the production row.
-- (c) wh_position_matched is true exactly where int_industry_corrected has the key.
with keyed as (
    select 'int_industry_corrected' as model, accession, context_id, count(*) as n from {{ ref('int_industry_corrected') }} group by 1, 2, 3
    union all
    select 'int_industry_read', accession, context_id, count(*) from {{ ref('int_industry_read') }} group by 1, 2, 3
    union all
    select 'int_industry_gics', accession, context_id, count(*) from {{ ref('int_industry_gics') }} group by 1, 2, 3
    union all
    select 'int_industry_company_gics', accession, context_id, count(*) from {{ ref('int_industry_company_gics') }} group by 1, 2, 3
)

, counts as (
    select (select count(*) from {{ ref('stg_holdings') }}) as staged_rows, (select count(*) from {{ ref('fact_observation') }}) as fact_rows
)

select 'row count changed' as problem, null as model, null as accession, null as context_id, fact_rows - staged_rows as n
from counts
where fact_rows <> staged_rows
union all
select 'key matches more than one warehouse row', k.model, k.accession, k.context_id, k.n
from keyed k
join {{ ref('fact_observation') }} f on f.accession_number = k.accession and f.src_context_id = k.context_id
where k.n > 1
union all
select 'wh_position_matched wrong', null, f.accession_number, f.src_context_id, 1
from {{ ref('fact_observation') }} f
left join (select distinct accession, context_id from {{ ref('int_industry_corrected') }}) c
    on c.accession = f.accession_number and c.context_id = f.src_context_id
where f.wh_position_matched is distinct from (c.accession is not null)
