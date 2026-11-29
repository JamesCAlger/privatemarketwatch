-- C3: the groups of difference from production in the owner sheet (run from warehouse/; reads docs/c3_class_vocabulary.csv).
-- A group is the difference text (for example "asset_category EQUITY_COMMON vs FUND"), across funds: lines, positions, and the
-- largest line as an example (fund, source, printed text, positions).
with s as (select * from read_csv('docs/c3_class_vocabulary.csv', header = true, all_varchar = true))
select difference, count(*) lines, sum(cast(positions as integer)) positions,
       arg_max(fund || ' | ' || source || ' | ' || text_printed || ' | ' || positions, cast(positions as integer)) largest_line
from s where differs_from_production = 'yes'
group by difference order by positions desc
