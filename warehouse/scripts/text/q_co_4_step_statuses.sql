-- Owner rulings of 2026-11-30, ruling D, measure first: the category status, source and grade of the positions the fund-vehicle step
-- would move (page states fund_vehicle; category equity_unspecified, common_equity, preferred_equity), and their label category.
with fvp as (
    select distinct accession, context_id from int_text_class_source
    where field = 'issuer_kind' and value = 'fund_vehicle' and source in ('cell', 'heading')
)
select r.cik, r.value, r.status, r.source, r.grade, coalesce(r.label_value, '') as label_value, coalesce(r.label_check, '') as label_check
    , count(*) as positions
from int_text_class_read r join fvp using (accession, context_id)
where r.field = 'category' and r.is_published and r.value in ('equity_unspecified', 'common_equity', 'preferred_equity')
group by all order by all
