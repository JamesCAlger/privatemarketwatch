-- Text slice I task I4: what int_industry_freshness compares, per fund (same definitions as the model). issuer_pairs: an issuer
-- (case-folded) printed in two consecutive quarters of the fund (gap at most 3 months); compared: with an industry_text on both
-- sides; skipped_no_text: no industry_text on one side or both (not compared); unchanged / changed: the compared pairs whose key
-- sets are equal / differ; positions_no_issuer: published positions with no issuer (never compared).
with pos as (
    select cik, report_date, lower(trim(issuer)) as issuer_key
        , case when industry_text is not null
            then regexp_replace(regexp_replace(regexp_replace(lower(industry_text), '\(?\s*continued\s*\)?', '', 'g'),
                 '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g') end as industry_key
    from main.int_industry_read
    where nullif(trim(issuer), '') is not null
)
, q as (
    select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prev
    from (select distinct cik, report_date from pos)
)
, s as (
    select cik, report_date, issuer_key
        , coalesce(list(distinct industry_key order by industry_key) filter (where industry_key is not null), []) as keys
    from pos group by 1, 2, 3
)
, pairs as (
    select q.cik, len(a.keys) > 0 and len(b.keys) > 0 as compared, a.keys = b.keys as same
    from q
    join s b on b.cik = q.cik and b.report_date = q.report_date
    join s a on a.cik = q.cik and a.report_date = q.prev and a.issuer_key = b.issuer_key
    where q.prev is not null and date_diff('month', q.prev, q.report_date) <= 3
)
, noissuer as (
    select cik, count(*) as positions_no_issuer from main.int_industry_read where nullif(trim(issuer), '') is null group by 1
)
select p.cik, count(*) as issuer_pairs
    , count(*) filter (where compared) as compared
    , count(*) filter (where not compared) as skipped_no_text
    , count(*) filter (where compared and same) as unchanged
    , count(*) filter (where compared and not same) as changed
    , coalesce(any_value(n.positions_no_issuer), 0) as positions_no_issuer
from pairs p
left join noissuer n on n.cik = p.cik
group by p.cik
order by p.cik
