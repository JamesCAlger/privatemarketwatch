-- Text slice L measurement 1, 2026-11-26: per fund and quarter, published positions, distinct labels, and the share
-- carrying each separator, to date the format changes. Same feature definitions as q_l0_label_formats.sql. Read-only.
with p as (
    select pp.cik, pp.report_date, cf.identifier_label as label
    from int_page_position pp
    join int_context_feature cf using (accession, context_id)
    where pp.is_published
)
, f as (
    select *
        , regexp_matches(label, '(?i)\|\s*[^|]*(affiliat|controlled)[^|]*$') as aff
        , trim(regexp_replace(label, '(?i)\s*\|\s*[^|]*(affiliat|controlled)[^|]*$', '')) as l
    from p
)
select cik, report_date, count(*) as positions, count(distinct label) as labels
    , count(*) filter (where label is null) as no_label
    , count(*) filter (where aff) as aff
    , count(*) filter (where l like '%|%') as pipe
    , count(*) filter (where regexp_matches(l, '\s\d{1,2}$')) as num
    , count(*) filter (where l like '% - %') as dash
    , count(*) filter (where l like '%Investment Type%') as itype
    , count(*) filter (where regexp_matches(l, '(?i)interest rate|maturity')) as rate_text
from f group by 1, 2 order by 1, 2
