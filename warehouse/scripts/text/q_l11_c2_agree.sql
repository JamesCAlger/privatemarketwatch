-- L11: page against label per fund and part, all quarters
select cik, part, sum(positions) as positions, sum(compared) as compared, sum(agree) as agree, sum(compared) - sum(agree) as differ, sum(page_only) as page_only, sum(label_only) as label_only
from int_text_name_agreement group by 1, 2 order by 2, 1
