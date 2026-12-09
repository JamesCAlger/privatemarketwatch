-- Slice I task I5: industry texts whose positions carry more than one production sector, on two bases, per fund.
--   plan basis   (as q_i0_2, the plan's count): production's own text, lower(trim(extracted_industry)), over production rows
--                (stg_holdings, not underlying_schedule); texts with more than one gics_sector and their rows.
--   sheet basis  (as q_i5_4, the owner sheet): the warehouse's industry_filled over published positions (int_industry_gics),
--                production's sector per position (commonest over its rows joined on accession and context); texts with more
--                than one sector, their positions, and how many of those texts are mapped by a rule.
-- Reads production (stg_holdings). Read only.
with p as (
    select cik, lower(trim(extracted_industry)) as ind, gics_sector
    from stg_holdings where accounting_record_class is distinct from 'underlying_schedule'
)

, plan_multi as (
    select cik, ind, count(*) as n from p where ind is not null group by 1, 2 having count(distinct gics_sector) > 1
)

, prod as (
    select accession_number as accession, src_context_id as context_id, mode(gics_sector) as sector
    from stg_holdings where accounting_record_class is distinct from 'underlying_schedule' group by 1, 2
)

, s as (
    select g.cik, g.industry_filled, count(*) as n, count(distinct pr.sector) as sectors, bool_or(g.gics_status = 'mapped') as mapped
    from int_industry_gics g
    left join prod pr on pr.accession = g.accession and pr.context_id = g.context_id
    where g.industry_filled is not null
    group by 1, 2
)

select f.cik
    , (select count(*) from plan_multi m where m.cik = f.cik) as plan_texts
    , (select coalesce(sum(n), 0) from plan_multi m where m.cik = f.cik) as plan_rows
    , (select count(*) from s where s.cik = f.cik and s.sectors > 1) as sheet_texts
    , (select coalesce(sum(n), 0) from s where s.cik = f.cik and s.sectors > 1) as sheet_positions
    , (select count(*) from s where s.cik = f.cik and s.sectors > 1 and s.mapped) as sheet_texts_mapped
from (select distinct cik from int_industry_gics) f
order by f.cik
