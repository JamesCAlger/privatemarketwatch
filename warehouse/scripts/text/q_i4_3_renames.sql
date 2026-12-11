-- Text slice I task I4: the fund renames found (one row each), to set against the known vocabulary changes of baseline section 1.
select cik, report_date, industry_before, industry_after, issuers, issuers_carrying_before, positions_before, positions_after
    , label_changed
from main.int_industry_freshness
where change_kind = 'fund_rename'
order by cik, report_date, industry_before
