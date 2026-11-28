-- Text slice L task L5: agreement at the latest quarter (2026-03-31) per fund and part. Read-only.
select right(cik, 4) as fund, part, positions, compared, agree, round(share_agree, 2) as share, case_only, punctuation_only, label_longer, page_longer, different, page_only, label_only
from int_text_name_agreement where report_date = date '2026-03-31' order by part, 1
