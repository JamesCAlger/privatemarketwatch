-- Slice 6 S4 design, part A: the published positions whose spread is unresolved, split by the rate population that
-- int_field_rule gives them (macro field_rule: spread_with_pik = a spread tag above zero and a PIK tag above zero;
-- pik_tag_only = a PIK tag, no rate tag, no spread tag). Tag values from int_field_corrected.value_filed (as filed),
-- the PIK rate as published. Per fund. Read-only.
with u as (
    select accession, context_id, cik, report_date
    from main.int_observation_field
    where field = 'spread' and status_class = 'unresolved'
), f as (
    select accession, context_id
         , any_value(value_filed) filter (where field = 'spread') as spread_filed
         , any_value(value_filed) filter (where field = 'pik_rate') as pik_filed
         , any_value(value) filter (where field = 'pik_rate') as pik_pub
         , any_value(status) filter (where field = 'interest_rate') as rate_status
         , any_value(reason) filter (where field = 'interest_rate') as rate_reason
    from main.int_field_corrected
    where field in ('spread', 'pik_rate', 'interest_rate')
    group by all
)
select u.cik
     , case when f.spread_filed > 0 and f.pik_filed > 0 then 'spread_with_pik'
            when f.spread_filed is null and f.pik_filed > 0 then 'pik_tag_only'
            else 'other' end as population
     , f.rate_status, f.rate_reason
     , count(*) as positions
     , round(min(f.pik_pub / nullif(f.pik_filed, 0)), 3) as pik_scale_min
     , round(max(f.pik_pub / nullif(f.pik_filed, 0)), 3) as pik_scale_max
from u join f using (accession, context_id)
group by all
order by 1, 2, 3, 4
