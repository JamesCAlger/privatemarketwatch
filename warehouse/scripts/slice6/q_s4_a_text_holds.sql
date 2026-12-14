-- Slice 6 S4 design, part A: the spread_with_pik positions (published, spread unresolved, a spread tag and a PIK tag
-- both above zero), per fund: what int_text_rate_read holds (spread_status), and how its printed total margin
-- compares with the tag spread (T) and with the tag spread plus the tag PIK (T+P). Tolerance 0.011 (production's
-- _MARGIN_TOL). Also: the class read (asset_category) and whether a reference rate is read. Read-only.
with u as (
    select accession, context_id, cik, report_date
    from main.int_observation_field
    where field = 'spread' and status_class = 'unresolved'
), f as (
    select accession, context_id
         , any_value(value_filed) filter (where field = 'spread') * 100 as t_spread
         , any_value(value) filter (where field = 'pik_rate') as t_pik
         , any_value(value_filed) filter (where field = 'pik_rate') as pik_filed
    from main.int_field_corrected
    where field in ('spread', 'pik_rate')
    group by all
), pop as (
    select u.*, f.t_spread, f.t_pik
    from u join f using (accession, context_id)
    where f.t_spread > 0 and f.pik_filed > 0
), x as (
    select p.*, t.spread_status, t.spread, t.spread_cash, t.pik_spread, t.reference_rate, t.reference_rate_status
         , c.value as asset_category
         , case when t.spread is null then 'no printed total'
                when abs(t.spread - (p.t_spread + p.t_pik)) <= 0.011 and abs(t.spread - p.t_spread) > 0.011 then 'total = T+P'
                when abs(t.spread - p.t_spread) <= 0.011 and abs(t.spread - (p.t_spread + p.t_pik)) > 0.011 then 'total = T'
                when abs(t.spread - p.t_spread) <= 0.011 then 'total = T and T+P (PIK ~0)'
                else 'total = neither' end as compare
    from pop p
    left join main.int_text_rate_read t using (accession, context_id)
    left join main.int_observation_field c
        on c.accession = p.accession and c.context_id = p.context_id and c.field = 'asset_category'
)
select cik, coalesce(spread_status, '(no text row)') as spread_status, compare
     , asset_category = 'LOAN' as is_loan, reference_rate is not null as ref_read
     , count(*) as positions
from x
group by all
order by 1, 2, 3, 4, 5
