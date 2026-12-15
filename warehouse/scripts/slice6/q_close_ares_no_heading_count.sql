-- Slice 6 close (2026-12-15): count by date and borrowed industry of one fund's no-heading rows filled from another filing.
-- Read-only.
select r.report_date, r.industry_filled, count(*) as positions
from main.int_industry_read r
where r.cik = '0001287750'
  and r.status = 'no_heading_at_level'
  and r.industry_fill_source = 'issuer_other_filing'
group by all
order by 1, 2
