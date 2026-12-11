-- Slice I task I5b: keys with no cache entry (int_industry_company_gics), largest first per fund, with the nearest cache key
-- that looks like the same company: a cache key that begins with the key followed by a space or comma, or a key that
-- begins with the cache key followed by a space or comma (the longest such). Shown to judge whether a miss is the
-- normalisation or the shape of the join (fix round 1: q_i5b_15_miss_split.sql gives the split). Read only; the model matches
-- the exact key only.
with miss as (
    select cik, company_name_key as k, any_value(issuer) as issuer, count(*) as positions
    from main.int_industry_company_gics where company_status = 'no_cache_entry'
    group by 1, 2
)
, ranked as (
    select *, row_number() over (partition by cik order by positions desc, k) as rn from miss
)
select r.cik, r.positions, r.issuer, r.k
    , (select min(c.company_name_norm) from main.stg_company_gics c
       where starts_with(c.company_name_norm, r.k || ' ') or starts_with(c.company_name_norm, r.k || ',')) as cache_key_longer
    , (select max(c.company_name_norm) from main.stg_company_gics c
       where starts_with(r.k, c.company_name_norm || ' ') or starts_with(r.k, c.company_name_norm || ',')) as cache_key_shorter
from ranked r
where rn <= 12
order by r.cik, r.positions desc
