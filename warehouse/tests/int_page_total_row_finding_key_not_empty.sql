-- Totals slice T3 fix round 1 (review item 2): no finding key is empty or ends with ':' (a printed or identifier label
-- of punctuation only falls through to the next branch of the key). An empty key would merge every such row of one
-- fund, date and schedule into one finding. Error, ceiling 0.
select finding_id, finding_key
from {{ ref('int_page_total_row_finding') }}
where finding_key is null or finding_key = '' or finding_key like '%:'
