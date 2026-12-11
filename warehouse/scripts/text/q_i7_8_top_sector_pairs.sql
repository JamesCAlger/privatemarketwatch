-- Slice I task I7: the ten largest differing pairs per fund on the text path's sector (field sector, status differ: both sides hold a
-- sector), with this layer's industry text (industry_filled, through the industry_filled row of the same position), production's text,
-- and the cause. Shows which texts the two sectors part on.
with s as (
    select c.cik, f.value_here as industry_filled, c.production_industry, c.value_here as sector_here, c.value_production as sector_production
        , c.cause
    from main.cmp_industry c
    join main.cmp_industry f on f.accession = c.accession and f.context_id = c.context_id and f.field = 'industry_filled'
    where c.field = 'sector' and c.status = 'differ'
)
, p as (
    select cik, industry_filled, coalesce(production_industry, '(empty)') as production_industry, sector_here, sector_production, cause
        , count(*) as n
    from s group by all
)
select * from p
qualify row_number() over (partition by cik order by n desc, industry_filled, production_industry, sector_production) <= 10
order by cik, n desc
