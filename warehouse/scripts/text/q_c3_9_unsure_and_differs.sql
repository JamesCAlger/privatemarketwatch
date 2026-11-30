-- C3: the unsure lines and the differs_from_production lines of the owner sheet (run from warehouse/; reads docs/c3_class_vocabulary.csv), in sheet order.
with s as (select *, row_number() over () line from read_csv('docs/c3_class_vocabulary.csv', header = true, all_varchar = true))
select line, fund, source, text_printed, positions, concat_ws('/', coalesce(category, '-'), coalesce(lien, '-'), coalesce(instrument_type, '-')) ours,
       under_category, unsure_other, differs_from_production, difference
from s where lower(unsure) = 'true' or differs_from_production = 'yes' order by line
