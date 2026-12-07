-- Slice I task I2 (5): held rows and findings per fund and constraint.
select h.cik, h.constraint_name, count(*) as held_rows
    , (select count(*) from int_industry_finding f where f.cik = h.cik and f.constraint_name = h.constraint_name) as findings
from int_industry_held h
group by all order by 1, 2
