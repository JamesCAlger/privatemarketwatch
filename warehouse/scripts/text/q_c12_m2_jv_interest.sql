-- C12: the open owner question "does an LP or equity interest inside a joint-venture section agree with fund interest?". Held rows where
-- the category of a joint-venture heading (fund_interest) and an equity cell differ, per fund and direction; and superseded section rows
-- whose superseded heading is fund_interest (sub-section headings under a joint-venture section). Read side, all quarters.
select 'cell_differs_from_heading' as part, cik, value as published, held_value as held, count(distinct accession || '|' || context_id) as positions
from int_text_class_held
where constraint_name = 'cell_differs_from_heading' and field = 'category' and (value = 'fund_interest' or held_value = 'fund_interest')
group by all
union all
select 'superseded_by_or_of_fund_interest', cik, value, held_value, count(distinct accession || '|' || context_id)
from int_text_class_held
where constraint_name = 'superseded_section_heading' and (value = 'fund_interest' or held_value = 'fund_interest')
group by all
order by 1, 2
