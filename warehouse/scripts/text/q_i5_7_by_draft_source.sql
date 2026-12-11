-- Slice I task I5 (measured in task I5b, I5 review B2): the scale of the drafted rules by the kind of cache row behind them.
-- Rules: rows of int_industry_gics_rule (all rules, whether or not a position uses them). Positions: mapped rows of
-- int_industry_gics (published positions, all quarters). Groups (they overlap):
--   casefold_any_source   draft_source ends in _casefold (a case-folded match of any cache source)
--   llm_or_fuzzy          the cache row's source is llm or fuzzy (exact or case-folded)
--   llm_or_fuzzy_casefold label_cache_llm_casefold or label_cache_fuzzy_casefold: production's label path does not reach them
--                         for a printed heading (it looks the exact text up)
--   all                   every rule
-- Read only.
with r as (
    select rule_id, draft_source from int_industry_gics_rule
)
, p as (
    select rule_id, count(*) as positions from int_industry_gics where gics_status = 'mapped' group by 1
)
, grp as (
    select 'casefold_any_source' as grp, rule_id from r where draft_source like '%\_casefold' escape '\'
    union all select 'llm_or_fuzzy', rule_id from r
        where draft_source like 'label\_cache\_llm%' escape '\' or draft_source like 'label\_cache\_fuzzy%' escape '\'
    union all select 'llm_or_fuzzy_casefold', rule_id from r
        where draft_source in ('label_cache_llm_casefold', 'label_cache_fuzzy_casefold')
    union all select 'all', rule_id from r
)
select g.grp, count(*) as rules, count(p.rule_id) as rules_with_positions, coalesce(sum(p.positions), 0) as positions
from grp g left join p on p.rule_id = g.rule_id
group by g.grp order by g.grp
