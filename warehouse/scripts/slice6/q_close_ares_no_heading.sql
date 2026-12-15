-- Slice 6 close (2026-12-15): the 10 positions of one fund with no heading at the level whose industry is borrowed from
-- another filing. Column list first, then the rows. Read-only.
select r.*
from main.int_industry_read r
where r.cik = '0001287750'
  and r.status = 'no_heading_at_level'
  and r.industry_fill_source = 'issuer_other_filing'
limit 10
