-- Slice I task I5: the texts the drafting script (scripts/text/i5_draft_gics_rules.py) drafts industry_gics rows for. Per fund
-- and distinct industry_filled of int_industry_read (published positions, all quarters, printed or filled), the positions and
-- the first report date (the drafted rule's valid_from). No production value is read here. Read only.
select cik, industry_filled as text, count(*) as positions, cast(min(report_date) as varchar) as first_report_date
from int_industry_read
where industry_filled is not null
group by cik, industry_filled
order by cik, industry_filled
