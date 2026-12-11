-- Key of int_footnote_table_list. Returns the duplicated keys.
select accession, table_index, count(*) as n
from {{ ref('int_footnote_table_list') }}
group by 1, 2
having count(*) > 1
