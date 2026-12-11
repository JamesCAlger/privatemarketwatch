-- Text slice I task I4: the ten largest issuer_moved rows by positions (before plus after), all funds.
select cik, report_date, issuer, industry_before, industry_after, positions_before, positions_after, label_changed
from main.int_industry_freshness
where change_kind = 'issuer_moved'
order by positions_before + positions_after desc, cik, report_date, issuer_key
limit 10
