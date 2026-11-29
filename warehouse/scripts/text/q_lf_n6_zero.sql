-- Text slice L final fix wave (2026-11-28): copied from the final review's query b4_n6_zero_fv.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
-- Ruling 29(a): N6 passes decided only by zero facts, split by fair value (same definition as scripts/text/q_l7f_zero_facts.sql)
with tag as (
    select accession, context_id
        , bool_or(field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and status = 'normalised' and value is not null and value <> 0) as tag_nonzero_any
        , max(value) filter (where field = 'fair_value' and status = 'normalised') as fv
    from int_field_normalised group by 1, 2
), rd as (
    select accession, context_id
        , coalesce(all_in_rate, 0) <> 0 or coalesce(cash_rate, 0) <> 0 or coalesce(pik_rate, 0) <> 0 or coalesce(spread, 0) <> 0
          or coalesce(spread_cash, 0) <> 0 or coalesce(pik_spread, 0) <> 0 as read_nonzero_any
    from int_text_rate_read
)
select c.cik, c.fair_value_not_positive, (t.fv is null) as fv_missing, count(*) n, min(c.value) ex
from int_text_name_constraint c
left join tag t using (accession, context_id) left join rd r using (accession, context_id)
where c.constraint_name = 'N6_debt_instrument_facts' and c.result = 'pass'
  and not coalesce(t.tag_nonzero_any, false) and not coalesce(r.read_nonzero_any, false)
group by all order by 1,2
