-- Slice I task I6: the outcomes of the industry corrections (int_correction_application field extracted_industry) by fund, store, key
-- resolution and outcome|reason. The ceilings of var industry_correction_outcome_max and baseline section 14. Read only.
select cik, store, key_resolution, outcome || '|' || coalesce(reason, '') as outcome_key, count(*) as corrections
from int_correction_application
where field = 'extracted_industry'
group by all
order by cik, store, key_resolution, outcome_key
