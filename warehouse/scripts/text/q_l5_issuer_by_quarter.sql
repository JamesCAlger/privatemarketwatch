-- Text slice L task L5: issuer disagreements (held rows, part issuer) per fund for the latest quarter and over all quarters,
-- and the whole-context count of disagreements by exact text only (case and punctuation counted). Read-only.
select right(cik, 4) as fund, count(*) as all_quarters
    , count(*) filter (where report_date = date '2026-03-31') as q_2026_03_31
    , count(*) filter (where report_date = date '2025-12-31') as q_2025_12_31
    , count(*) filter (where difference_kind = 'different') as kind_different
    , count(*) filter (where difference_kind in ('different', 'label_longer', 'page_longer')) as not_case_or_punct
from int_text_name_held where part = 'issuer' group by 1 order by 1
