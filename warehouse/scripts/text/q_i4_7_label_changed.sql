-- Text slice I task I4: label_changed per fund and change_kind (true, false, null = no label part in either quarter).
select cik, change_kind, count(*) filter (where label_changed) as label_changed_true
    , count(*) filter (where not label_changed) as label_changed_false
    , count(*) filter (where label_changed is null) as no_label_part
from main.int_industry_freshness
group by 1, 2
order by 1, 2
