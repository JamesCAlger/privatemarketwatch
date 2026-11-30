-- C5: why kind 4 is empty. Printed pairs with a label instrument part (source label) on some position, and pairs whose label part takes more than one value across all quarters.
with nm as (select accession, context_id,
  max(nullif(trim(value), '')) filter (where part = 'issuer' and source = 'page') as i,
  max(nullif(trim(value), '')) filter (where part = 'instrument_text' and source = 'page') as n,
  max(nullif(trim(value), '')) filter (where part = 'instrument_text' and source = 'label') as lb from int_text_name_read group by 1, 2),
k as (select i || ' | ' || n as t, count(*) as pos, count(distinct lb) as label_values, count(lb) as with_label from nm where i is not null and n is not null group by 1)
select count(*) as pairs, count(*) filter (where with_label > 0) as pairs_with_label_part, count(*) filter (where label_values > 1) as pairs_label_part_varies, count(*) filter (where label_values > 1 and pos > 1) as varies_multi
from k
