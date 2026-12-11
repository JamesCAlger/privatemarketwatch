-- Slice I task I5: per fund, published positions and distinct text keys of int_industry_gics by gics_status, and mapped
-- positions by draft_source and by whether a sub-industry is set. The ceiling of tests/industry_gics_unmapped_fund_ceiling.sql
-- is the unmapped plus several_rules positions. Read only.
select cik
    , count(*) as positions
    , count(*) filter (where gics_status = 'mapped') as mapped_positions
    , count(distinct industry_key) filter (where gics_status = 'mapped') as mapped_texts
    , count(*) filter (where gics_status = 'unmapped') as unmapped_positions
    , count(distinct industry_key) filter (where gics_status = 'unmapped') as unmapped_texts
    , count(*) filter (where gics_status = 'several_rules') as several_rules_positions
    , count(*) filter (where gics_status = 'no_industry') as no_industry_positions
    , count(*) filter (where gics_status = 'mapped' and text_gics_sub_industry is not null) as mapped_with_sub_industry
    , count(*) filter (where draft_source = 'label_cache_alias') as pos_alias
    , count(*) filter (where draft_source = 'label_cache_exact') as pos_exact
    , count(*) filter (where draft_source = 'label_cache_fuzzy') as pos_fuzzy
    , count(*) filter (where draft_source = 'label_cache_llm') as pos_llm
    , count(*) filter (where draft_source like '%\_casefold' escape '\') as pos_casefold
    , count(distinct rule_id) as rules_used
from int_industry_gics
group by cik
order by cik
