-- C11: the lines of dbt_project.yml var cmp_class_max (every fund, field and cause of the closed list plus not_in_production, zero
-- included), from the measured counts of cmp_class.
with keys(key) as (
    values ('rollup_undecided'), ('production_corrected'), ('class_from_label_only'), ('class_from_unsure_rule'), ('page_sources_differ'), ('production_follows_label'),
           ('structured_credit_mapping'), ('this_layer_lien_without_production_value'), ('rollup_drops_lien_for_fund_vehicle'), ('production_keyword_rule_finds_no_lien'),
           ('production_type_empty'), ('this_layer_type_not_in_production_set'), ('equity_common_against_preferred_rollup'),
           ('production_real_estate'), ('equity_against_fund_issuer_kind'), ('fund_vehicle_from_page'),
           ('fund_vehicle_equity_keeps_equity_category'), ('production_no_signal_fallback'), ('page_sources_agree_production_differs'), ('not_yet_explained'),
           ('not_in_production')
), fields(field, ord) as (
    values ('asset_category', 1), ('lien_position', 2), ('instrument_type', 3), ('asset_class', 4), ('exposure_type', 5),
           ('index_classification', 6)
), grid as (
    select c.cik, f.field, f.ord, k.key from (select distinct cik from cmp_class) c cross join fields f cross join keys k
), actual as (
    select cik, field, coalesce(cause, result) as key, count(*) as n
    from cmp_class where cause is not null or result = 'not_in_production' group by 1, 2, 3
), lines as (
    select '    ''' || cik || ''':' as line, cik, 0 as ord from (select distinct cik from cmp_class)
    union all
    select '      ' || g.field || ': {' || string_agg(g.key || ': ' || coalesce(a.n, 0), ', ' order by g.key) || '}', g.cik, g.ord
    from grid g left join actual a on a.cik = g.cik and a.field = g.field and a.key = g.key group by g.cik, g.field, g.ord
)
select line from lines order by cik, ord
