-- Slice I task I7: the lines of dbt_project.yml var cmp_industry_max (every fund, field and cause of the closed list, production_no_row
-- included, zero included), from the measured counts of cmp_industry.
with keys(key) as (
    values ('continued_suffix'), ('correction'), ('non_industry_section'), ('production_value_not_a_fund_industry'),
           ('this_layer_no_heading'), ('production_no_industry'), ('this_layer_unmapped'), ('rule_names_no_sub_industry'),
           ('production_no_sector'), ('draft_from_casefold_cache_row'), ('production_label_path'), ('company_cache_other'),
           ('production_company_path'), ('production_company_value_not_reproduced'), ('not_yet_explained'), ('production_no_row')
), fields(field, ord) as (
    values ('industry_text', 1), ('industry_filled', 2), ('sector', 3), ('industry_group', 4), ('sub_industry', 5), ('company_sector', 6)
), grid as (
    select c.cik, f.field, f.ord, k.key from (select distinct cik from main.cmp_industry) c cross join fields f cross join keys k
), actual as (
    select cik, field, cause as key, count(*) as n from main.cmp_industry where cause is not null group by 1, 2, 3
), lines as (
    select '    ''' || cik || ''':' as line, cik, 0 as ord from (select distinct cik from main.cmp_industry)
    union all
    select '      ' || g.field || ': {' || string_agg(g.key || ': ' || coalesce(a.n, 0), ', ' order by g.key) || '}', g.cik, g.ord
    from grid g left join actual a on a.cik = g.cik and a.field = g.field and a.key = g.key group by g.cik, g.field, g.ord
)
select line from lines order by cik, ord
