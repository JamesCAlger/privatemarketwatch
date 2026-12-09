-- Slice I measure 5: industry blocks per fund (innermost_kind industry), by status; filings with any; positions in a
-- tied industry block (share of published positions).
with b as (
    select cik, accession, status, member_count, innermost_kind from int_block_check where innermost_kind = 'industry'
)
, pos as (select cik, count(*) n from int_row_corrected where is_published group by 1)
, tied as (
    select b.cik, count(distinct (m.accession, m.member_context_id)) n
    from int_block_member m join int_block_check b using (accession, block_key)
    where b.innermost_kind = 'industry' and b.status = 'ties' and m.member_kind = 'position'
    group by 1
)
select b.cik, b.status, count(*) blocks, count(distinct b.accession) filings, sum(b.member_count) members,
       any_value(t.n) pos_in_tied_industry_block, any_value(p.n) published
from b left join tied t using (cik) left join pos p using (cik)
group by 1, 2 order by 1, 2
