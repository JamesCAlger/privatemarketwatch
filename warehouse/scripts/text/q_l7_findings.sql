-- Text slice L task L7: findings by constraint and fund (all quarters), the held rows and the held rows by constraint. Read-only.
select constraint_name, right(cik, 4) as fund, count(*) as findings, sum(positions) as positions, sum(n_fair_value_not_positive) as fv_not_positive
    , list(reasons) as reasons
from int_text_name_finding group by 1, 2 order by 1, 2;
