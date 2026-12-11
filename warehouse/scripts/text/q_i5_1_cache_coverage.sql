-- Slice I task I5: per fund, the distinct industry_filled texts of int_industry_read (published positions, all quarters) and
-- whether production's label cache (data/output/gics_label_cache.csv, read only) holds the exact text, with the cache's
-- sub-industry and source. 'Other' and 'aggregate' entries count as held but give no GICS name. Read only.
with t as (
    select cik, industry_filled as text, count(*) as positions
    from int_industry_read where industry_filled is not null group by 1, 2
)
, c as (
    select raw_label, gics_sub_industry as sub, source
    from read_csv('../data/output/gics_label_cache.csv', all_varchar = true)
)
select t.cik, count(*) as texts, sum(positions) as positions
    , count(c.raw_label) as texts_in_cache
    , count(*) filter (where c.raw_label is not null and c.sub <> 'Other' and c.source <> 'aggregate') as texts_cache_gics
    , sum(positions) filter (where c.raw_label is not null and c.sub <> 'Other' and c.source <> 'aggregate') as positions_cache_gics
    , string_agg(distinct c.source, '|') as sources
from t left join c on c.raw_label = t.text
group by 1 order by 1
