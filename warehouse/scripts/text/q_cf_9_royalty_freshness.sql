-- Final fix wave (ruling 49): the BCRED freshness kind 2 rows (label class changed, printed pair the same), to see which row the Royalty
-- Equity change added.
select cik, report_date, kind, field, key_text, values_before, values_after, key_is_unique
from int_text_class_freshness
where cik = '0001803498' and kind = 'label_class_changed_page_same'
order by report_date
