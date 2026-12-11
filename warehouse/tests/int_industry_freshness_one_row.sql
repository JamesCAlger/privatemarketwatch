-- Text slice I task I4: one row per (cik, report_date, issuer_key) for issuer rows and per (cik, report_date, before industry key)
-- for fund_rename rows (one after industry per before industry). Error, ceiling 0.
select cik, report_date, change_kind, coalesce(issuer_key, 'rename:' || industry_keys_before) as item, count(*) as n
from {{ ref('int_industry_freshness') }}
group by 1, 2, 3, 4
having count(*) > 1
