-- Text slice L task L5: per fund, quarter and part (issuer, instrument_text), how many published positions have a value from
-- the page and the label, and how many agree. Reported, not gated (owner 2026-11-27: no pass mark).
--   compared       positions with both a page value and a label value; agree, share_agree = agree / compared (percent)
--   case_only .. different   the disagreements by kind
--   page_only, label_only    positions with one source only
--   prev_share_agree, drop_points   the previous quarter's share of the fund and part, and the fall in points
--   changed        drop_points > 2 (the "changed" signal: a measurement only, no test fails on it)
-- Agreement is consistency, not correctness.
with base as (
    select cik, report_date, part
        , count(*) as positions
        , count(*) filter (where status in ('agree', 'differ')) as compared
        , count(*) filter (where status = 'agree') as agree
        , count(*) filter (where difference_kind = 'case_only') as case_only
        , count(*) filter (where difference_kind = 'punctuation_only') as punctuation_only
        , count(*) filter (where difference_kind = 'label_longer') as label_longer
        , count(*) filter (where difference_kind = 'page_longer') as page_longer
        , count(*) filter (where difference_kind = 'different') as different
        , count(*) filter (where status = 'page_only') as page_only
        , count(*) filter (where status = 'label_only') as label_only
        , count(*) filter (where source = 'page') as source_page
        , count(*) filter (where source = 'label') as source_label
        , count(*) filter (where grade = 'checked') as grade_checked
        , count(*) filter (where grade = 'matches_few_rows') as grade_matches_few_rows
        , count(*) filter (where grade = 'owner') as grade_owner
        , count(*) filter (where grade = 'untested') as grade_untested
    from {{ ref('int_text_name_read') }}
    where is_published and part in ('issuer', 'instrument_text')
    group by 1, 2, 3
)

, shared as (
    select *, case when compared > 0 then 100.0 * agree / compared end as share_agree from base
)

select
    s.*
    , lag(share_agree) over (partition by cik, part order by report_date) as prev_share_agree
    , lag(share_agree) over (partition by cik, part order by report_date) - share_agree as drop_points
    , coalesce(lag(share_agree) over (partition by cik, part order by report_date) - share_agree > 2, false) as changed
from shared s
