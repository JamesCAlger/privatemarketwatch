-- Slice I task I2 (4): positions with no industry_text, by fund, status and not-industry kind (and the section text), with
-- the fill source counts: compare with the plan's owner-answer-4 table (q_i0_8).
select cik, status, not_industry_kind, lower(heading_text) as section, count(*) as positions
    , count(*) filter (where industry_fill_source = 'issuer_same_filing') as same_filing
    , count(*) filter (where industry_fill_source = 'issuer_other_filing') as other_filing
    , count(*) filter (where industry_fill_source = 'production') as production
    , count(*) filter (where industry_filled is null) as empty
    , count(*) filter (where fill_skipped is not null) as skipped_ambiguous
from int_industry_read
where industry_text is null
group by all order by 1, 2, 3, 5 desc
