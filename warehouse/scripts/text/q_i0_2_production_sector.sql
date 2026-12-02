-- Slice I measure 2: production industry and sector per fund: fill, distinct values, industry texts with more than one
-- sector, and the share of positions whose industry text maps to more than one sector.
with p as (
    select cik, lower(trim(extracted_industry)) as ind, gics_sector, gics_sub_industry
    from stg_holdings where accounting_record_class is distinct from 'underlying_schedule'
)
, multi as (
    select cik, ind, count(distinct gics_sector) as n_sector, count(distinct gics_sub_industry) as n_sub
    from p where ind is not null group by 1, 2
)
select p.cik, count(*) as rows_, count(p.ind) as with_ind, count(distinct p.ind) as ind_texts,
       count(p.gics_sector) as with_sector, count(distinct p.gics_sector) as sectors,
       count(distinct p.gics_sub_industry) as subs,
       (select count(*) from multi m where m.cik = p.cik and m.n_sector > 1) as ind_multi_sector,
       count(*) filter (where (p.cik, p.ind) in (select (cik, ind) from multi where n_sector > 1)) as rows_multi_sector
from p group by 1 order by 1
