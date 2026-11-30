-- C3: the groups of difference from production in the owner sheet (run from warehouse/; reads docs/c3_class_vocabulary.csv).
-- Fix round 1 (review I1): counted by POSITION. A group is a line's most common difference on its differing positions
-- ("asset_category EQUITY_COMMON vs FUND"), across funds: lines, positions that differ, positions on those lines that agree, the
-- same count with the issuer kind always company (before ruling 11), and the line with most differing positions whose production
-- top value is not a tie, as the example.
with s as (select * from read_csv('docs/c3_class_vocabulary.csv', header = true, all_varchar = true))
select difference, count(*) lines, sum(cast(positions_differ as integer)) positions_differ,
       sum(cast(positions_agree as integer)) positions_agree_on_lines,
       sum(cast(positions_differ_company_default as integer)) positions_differ_company_default,
       arg_max(fund || ' | ' || source || ' | ' || text_printed || ' | differ ' || positions_differ || ' of ' || positions,
               cast(positions_differ as integer)) filter (where tie = 'false') example_not_tie
from s where differs_from_production = 'yes'
group by difference order by positions_differ desc
