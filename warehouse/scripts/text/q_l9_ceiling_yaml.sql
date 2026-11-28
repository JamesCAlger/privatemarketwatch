-- L9: the lines of dbt_project.yml var cmp_name_max (every fund, field and cause of the closed list, zero included), from the measured counts.
with keys(key) as (
    values ('convention'), ('warehouse_from_correction'), ('production_corrected'), ('production_keeps_row_number_or_marker'),
           ('production_keeps_heading_text'), ('production_instrument_keeps_rate_text'), ('production_keeps_label'),
           ('production_instrument_keeps_label_tail'), ('old_wrong'), ('production_cuts_where_page_rule_refuses'),
           ('production_instrument_is_withheld_label'), ('malformed_label'), ('not_yet_explained'), ('empty_in_production')
), grid as (
    select c.cik, f.field, k.key from (select distinct cik from cmp_name) c cross join (values ('issuer'), ('instrument_text')) f(field) cross join keys k
), actual as (
    select cik, field, coalesce(cause, result) as key, count(*) as n from cmp_name where cause is not null or result = 'empty_in_production' group by 1, 2, 3
), lines as (
    select '    ''' || cik || ''':' as line, cik, 0 as ord, '' as fld from (select distinct cik from cmp_name)
    union all
    select '      ' || g.field || ': {' || string_agg(g.key || ': ' || coalesce(a.n, 0), ', ' order by g.key) || '}', g.cik, 1, g.field
    from grid g left join actual a on a.cik = g.cik and a.field = g.field and a.key = g.key group by g.cik, g.field
)
select line from lines order by cik, ord, fld desc
