-- Slice 6 S4a (2026-12-14; design note A.7 item 5): the spread reading rules hold their own contract. Error, ceiling 0. Fails on:
--   a decided printed-total value that is not exactly the tagged spread T (decision tag_spread) or exactly T + P (tag_spread_plus_pik):
--   the page chooses between the two tagged numbers and never supplies a number of its own;
--   a decided row with no value, or an undecided row with a value;
--   a position with two rules of the same reading action in force on its report date (the models take the lowest rule id; two would be
--   a choice nobody made);
--   a position in both int_spread_printed_total and int_spread_pik_only_absent (the two populations are disjoint by construction:
--   one has a spread tag, the other none).
with total as (select * from {{ ref('int_spread_printed_total') }})
, coupon as (select * from {{ ref('int_spread_pik_only_absent') }})
, rule_in_force as (
    select x.accession, x.context_id, g.action, count(distinct g.rule_id) as n
    from (
        select accession, context_id, cik, report_date, 'printed_margin_cash_plus_pik' as action from total
        union all
        select accession, context_id, cik, report_date, 'pik_only_is_coupon' from coupon
    ) x
    join {{ ref('stg_reading_rule') }} g
        on g.cik = x.cik and g.action = x.action
        and (g.valid_from is null or g.valid_from <= x.report_date) and (g.valid_to is null or g.valid_to >= x.report_date)
    group by all
)

select accession, context_id, 'decided value is not T or T + P' as problem
from total
where (decision = 'tag_spread' and value is distinct from t_spread)
   or (decision = 'tag_spread_plus_pik' and value is distinct from t_spread + pik_rate)
union all
select accession, context_id, 'decided without a value, or a value without a decision'
from total
where (decision <> 'unresolved') <> (value is not null)
union all
select accession, context_id, 'two reading rules of one action in force'
from rule_in_force
where n > 1
union all
select t.accession, t.context_id, 'position in both spread reading rules'
from total t
semi join coupon c on c.accession = t.accession and c.context_id = t.context_id
