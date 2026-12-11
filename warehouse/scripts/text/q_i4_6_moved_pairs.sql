-- Text slice I task I4: issuer rows (issuer_moved and issuer_split_or_merged) grouped by fund, quarter and the before and after
-- texts, largest first: shows where one old text went to several new texts (a list re-mapping, not a rename).
select cik, report_date, change_kind, industry_before, industry_after, count(*) as issuers
    , count(*) filter (where label_changed) as label_changed
from main.int_industry_freshness
where change_kind <> 'fund_rename'
group by 1, 2, 3, 4, 5
order by issuers desc, cik, report_date
limit 40
