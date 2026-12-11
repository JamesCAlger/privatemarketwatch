-- Slice I measure 6: industry and sector corrections by field, store, fund and screen outcome.
select field, store, cik, screen_outcome, screen_reason, count(*) n, count(distinct coalesce(value_text, value)) values_
from int_correction_screen
where field ilike '%industry%' or field ilike '%gics%' or field ilike '%sector%'
group by all order by field, cik, n desc
