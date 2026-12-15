-- Slice 6 S4 design, part A side check: published positions with a spread VALUE (not unresolved) and a PIK rate above
-- zero, in every fund, and how the published spread (S) compares with the printed total margin that
-- int_text_rate_read holds (M; statuses sum_of_legs, cash_leg_only, pik_leg_only). Shows whether funds that do not
-- declare printed_margin_cash_plus_pik publish a cash leg where the page prints a larger total. Tolerance 0.011.
-- Read-only.
with o as (
    select accession, context_id, cik
         , any_value(value_num) filter (where field = 'spread') as s
         , any_value(status_class) filter (where field = 'spread') as s_class
         , any_value(value_num) filter (where field = 'pik_rate') as p
    from main.int_observation_field
    where field in ('spread', 'pik_rate')
    group by all
)
select o.cik
     , coalesce(t.spread_status, '(no text row)') as spread_status
     , case when t.spread is null then 'no printed total'
            when abs(t.spread - o.s) <= 0.011 then 'M = S'
            when abs(t.spread - (o.s + o.p)) <= 0.011 then 'M = S+P'
            else 'M = neither' end as compare
     , count(*) as positions
from o
left join main.int_text_rate_read t using (accession, context_id)
where o.s_class = 'has_value' and o.s > 0 and o.p > 0
group by all
order by 1, 2, 3
