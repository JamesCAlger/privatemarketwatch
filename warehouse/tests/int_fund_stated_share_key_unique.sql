-- Key of int_fund_stated_share. Returns the duplicated keys.
select accession, measure, count(*) as n
from {{ ref('int_fund_stated_share') }}
group by 1, 2
having count(*) > 1
