-- Slice 6 S5 industry rulings (2026-12-15): every kind of non-industry heading across all funds, with the published positions
-- under it, how many carry a filled industry, and by which fill source. Answers "what else carries those two kinds". Read-only.
select coalesce(not_industry_kind, '-') as not_industry_kind, status, cik
     , count(*) as positions
     , count(industry_filled) as filled
     , count(*) filter (where industry_fill_source = 'issuer_same_filing') as same_filing
     , count(*) filter (where industry_fill_source = 'issuer_other_filing') as other_filing
     , any_value(heading_text_printed) as example_heading
from main.int_industry_read
where not_industry_kind is not null or status in ('not_industry', 'label_not_industry')
group by all
order by 1, 2, 3
