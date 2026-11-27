-- Text slice L task L3: outcomes per fund (all labels, and published positions), unparsed by reason. Read-only.
select right(cik, 4) || ' pub=' || is_published || ' ' || outcome || ' ' || coalesce(unparsed_reason, '-') || ' ' || count(*) as r
from int_label_outcome group by cik, is_published, outcome, unparsed_reason order by cik, is_published, outcome, unparsed_reason
