-- Text slice L task L5: the "changed" signal, fund, quarter and part where the agreement share fell by more than 2 points
-- against the previous quarter. A listed measurement, no test fails on it. Read-only.
select right(cik, 4) as fund, report_date, part, compared, agree, round(share_agree, 2) as share, round(prev_share_agree, 2) as prev, round(drop_points, 2) as drop_pts
from int_text_name_agreement where changed order by 1, 2, 3
