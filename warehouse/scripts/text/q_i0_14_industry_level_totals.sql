-- Slice I task I0 (a, b, e), the sum check: per fund, published positions split by what sits at the fund's industry level
-- (Apollo 1, the others 0): an industry text, a non-industry text by kind (the pattern of q_i0_13), a borderline text, or no
-- heading at that level (no row in int_position_heading at the level, including the positions placed after corrections,
-- which int_position_heading does not hold). published is counted apart from the join; sum_check is published minus the
-- parts and must be 0 (a duplicated heading row would make it negative).
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, h as (
    select h.accession, h.context_id
        , lower(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g'))) as t
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, k as (
    select p.cik,
        case
            when h.t is null then 'no_heading'
            when h.t like '%commitment%' then 'commitments'
            when h.t like '%joint venture%' then 'joint_venture'
            when h.t like '%structured finance%' then 'structured_finance'
            when h.t like '%cash%' then 'cash'
            when regexp_matches(h.t, 'asset backed|asset based|special purpose|fund finance|investment fund|^financing$') then 'borderline'
            else 'industry'
        end as kind
    from pos p left join h using (accession, context_id)
)
select cik, (select count(*) from pos where pos.cik = k.cik) as published,
    count(*) filter (where kind = 'industry') as industry,
    count(*) filter (where kind = 'borderline') as borderline,
    count(*) filter (where kind = 'commitments') as commitments,
    count(*) filter (where kind = 'joint_venture') as joint_venture,
    count(*) filter (where kind = 'structured_finance') as structured_finance,
    count(*) filter (where kind = 'cash') as cash,
    count(*) filter (where kind = 'no_heading') as no_heading,
    (select count(*) from pos where pos.cik = k.cik) - count(*) filter (where kind in ('industry', 'borderline', 'commitments', 'joint_venture', 'structured_finance', 'cash', 'no_heading')) as sum_check
from k group by 1 order by 1
