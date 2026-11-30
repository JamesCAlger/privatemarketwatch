-- C3 summary of the owner sheet docs/c3_class_vocabulary.csv (run from warehouse/; reads the CSV the export wrote). Per fund and
-- source: lines, positions on instrument-text lines, lines needed to reach 90 and 99 percent of the fund's instrument-text positions
-- (in sheet order: positions descending), share of those positions in the fund's first 20 instrument lines, differs_from_production
-- yes / no / not_compared, unsure lines, states_no_class lines; fix round 1: positions that agree and differ by position, tie lines. Heading positions are not summed (a position sits under several
-- headings).
with s as (select * from read_csv('docs/c3_class_vocabulary.csv', header = true, all_varchar = true)),
i as (
    select cik, cast(positions as integer) p,
           sum(cast(positions as integer)) over (partition by cik order by cast(positions as integer) desc, text_key rows unbounded preceding) cum,
           row_number() over (partition by cik order by cast(positions as integer) desc, text_key) rn,
           sum(cast(positions as integer)) over (partition by cik) tot
    from s where source = 'instrument_text'
),
cov as (
    select cik, max(tot) instrument_positions,
           min(rn) filter (where cum >= 0.9 * tot) lines_to_90pct,
           min(rn) filter (where cum >= 0.99 * tot) lines_to_99pct,
           round(100.0 * max(cum) filter (where rn = 20) / max(tot), 1) pct_in_first_20
    from i group by cik
),
d as (
    select cik, source, count(*) lines,
           count(*) filter (where differs_from_production = 'yes') differs_yes,
           count(*) filter (where differs_from_production = 'no') differs_no,
           count(*) filter (where differs_from_production = 'not_compared') not_compared,
           count(*) filter (where lower(unsure) = 'true') unsure,
           count(*) filter (where lower(states_no_class) = 'true') states_no_class,
           sum(cast(positions as integer)) filter (where differs_from_production = 'yes') positions_on_differing_lines,
           sum(cast(positions_agree as integer)) positions_agree, sum(cast(positions_differ as integer)) positions_differ,
           count(*) filter (where tie = 'true') tie_lines
    from s group by 1, 2
)
select d.*, cov.instrument_positions, cov.lines_to_90pct, cov.lines_to_99pct, cov.pct_in_first_20
from d left join cov on cov.cik = d.cik and d.source = 'instrument_text'
order by d.cik, d.source
