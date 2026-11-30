-- C5: where the label's instrument part sits in int_text_name_read (rows by part, source, status; other_value filled)
select part, source, status, count(*) n, count(other_value) filter (where other_value is not null) with_other, count(*) filter (where value = other_value) equal
from int_text_name_read where part in ('issuer','instrument_text') group by all order by 1,2,3
