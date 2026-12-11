-- Composite key of text_block must be unique. Returns the duplicated keys.
select accession, block_index, count(*) as n
from {{ ref('stg_filed_text_block') }}
group by 1,2
having count(*) > 1
