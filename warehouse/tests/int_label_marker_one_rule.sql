-- Text slice L task L1: a fund has at most one marker rule on any filing date (two would make int_label repeat a
-- context, or pick between them). Ceiling 0. Checked on the filings' period ends, not on rule dates alone, so a rule
-- whose dates overlap another's on a quarter the fund never filed is not counted.
select l.cik, l.report_date, count(distinct r.rule_id) as marker_rules
from (select distinct cik, report_date from {{ ref('int_label') }}) l
join {{ ref('stg_reading_rule') }} r
    on r.cik = l.cik and r.action = 'label_marker'
    and (r.valid_from is null or l.report_date >= r.valid_from)
    and (r.valid_to is null or l.report_date <= r.valid_to)
group by 1, 2
having count(distinct r.rule_id) > 1
