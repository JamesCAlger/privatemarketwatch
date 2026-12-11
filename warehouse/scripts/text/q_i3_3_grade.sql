-- Slice I task I3: published positions (int_industry_read) per fund by grade, industry_block_status and checked_by; and the
-- positions in at least one tied industry block (int_industry_block block_status ties), to compare with the plan's row 4.
-- checked says the rows under the heading sum to the filer's own subtotal and a label or member names the heading; it does not
-- say the heading names the company's industry.
with tied as (
    select distinct bm.accession, bm.member_context_id as context_id
    from int_block_member bm
    join int_industry_block b on b.accession = bm.accession and b.row_index = bm.row_index
    where b.block_status = 'ties' and bm.member_kind = 'position' and bm.is_published
)
, g as (
    select r.cik, r.grade, r.industry_block_status, coalesce(r.checked_by, '') as checked_by
        , count(*) as positions
        , count(t.context_id) as in_a_tied_industry_block
    from int_industry_read r
    left join tied t on t.accession = r.accession and t.context_id = r.context_id
    group by all
)
select g.*
    , sum(positions) over (partition by cik) as published
    , sum(in_a_tied_industry_block) over (partition by cik) as published_in_a_tied_industry_block
from g
order by cik, grade, industry_block_status, checked_by
