-- Slice I measure 3: on the industry level per fund (Apollo 1, others 0), the commonest (heading, production) pairs
-- that differ, plus positions with no heading at that level.
with pos as (
    select r.accession, r.context_id, r.cik from int_row_corrected r where r.is_published
)
, prod as (
    select accession_number as accession, src_context_id as context_id, lower(trim(extracted_industry)) as ind
    from stg_holdings
)
, h as (
    select accession, context_id, lower(trim(text)) as t, heading_level from int_position_heading
)
, j as (
    select p.cik, coalesce(h.t, '(no heading)') as heading, coalesce(pr.ind, '(none)') as prod
    from pos p
    left join h on h.accession = p.accession and h.context_id = p.context_id
        and h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
    left join prod pr on pr.accession = p.accession and pr.context_id = p.context_id
)
, agg as (
    select cik, heading, prod, count(*) n,
        row_number() over (partition by cik order by count(*) desc) rk
    from j where heading <> prod group by 1, 2, 3
)
select cik, rk, n, left(heading, 60) heading, left(prod, 60) prod from agg where rk <= 8 order by cik, rk
