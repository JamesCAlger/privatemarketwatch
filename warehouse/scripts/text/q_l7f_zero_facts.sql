-- Text slice L task L7 fix round 1, item 4: a tagged or read ZERO counts as present in N6 and N7. How many results does a zero decide?
--   N6 pass decided by zero: the row passes N6 and every principal, rate and spread fact it has (tagged or read) is zero.
--   N7 fail decided by zero: the row fails N7 and every spread fact it has (tagged or read) is zero.
-- Read-only, per fund.
with tag as (
    select accession, context_id
        , bool_or(field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and status = 'normalised' and value is not null and value <> 0) as tag_nonzero_any
        , bool_or(field = 'spread' and status = 'normalised' and value is not null and value <> 0) as tag_nonzero_spread
    from int_field_normalised group by 1, 2
)
, rd as (
    select accession, context_id
        , coalesce(all_in_rate, 0) <> 0 or coalesce(cash_rate, 0) <> 0 or coalesce(pik_rate, 0) <> 0 or coalesce(spread, 0) <> 0
          or coalesce(spread_cash, 0) <> 0 or coalesce(pik_spread, 0) <> 0 as read_nonzero_any
        , coalesce(spread, 0) <> 0 or coalesce(spread_cash, 0) <> 0 or coalesce(pik_spread, 0) <> 0 as read_nonzero_spread
    from int_text_rate_read
)
select right(c.cik, 4) as fund
    , count(*) filter (where c.constraint_name = 'N6_debt_instrument_facts' and c.result = 'pass') as n6_pass
    , count(*) filter (where c.constraint_name = 'N6_debt_instrument_facts' and c.result = 'pass'
                       and not coalesce(t.tag_nonzero_any, false) and not coalesce(r.read_nonzero_any, false)) as n6_pass_decided_by_zero
    , count(*) filter (where c.constraint_name = 'N7_equity_instrument_no_spread' and c.result = 'fail') as n7_fail
    , count(*) filter (where c.constraint_name = 'N7_equity_instrument_no_spread' and c.result = 'fail'
                       and not coalesce(t.tag_nonzero_spread, false) and not coalesce(r.read_nonzero_spread, false)) as n7_fail_decided_by_zero
from int_text_name_constraint c
left join tag t on t.accession = c.accession and t.context_id = c.context_id
left join rd r on r.accession = c.accession and r.context_id = c.context_id
where c.constraint_name in ('N6_debt_instrument_facts', 'N7_equity_instrument_no_spread')
group by 1 order by 1;
