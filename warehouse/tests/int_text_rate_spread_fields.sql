-- Text slice L task L0 (owner 2026-11-27): the spread is three fields. spread (total) = spread_cash + pik_spread where
-- both are read; with one leg only, spread equals it and the other leg is NULL, never zero; every value carries its rule
-- id and grade; spread's grade is the weaker (higher rank) of its legs'. Returns every position that breaks one.
-- Passing means the fields agree with each other, not that any margin is right.
with r as (
    select *
        , case spread_cash_grade when 'checked' then 1 when 'matches_few_rows' then 2 when 'owner' then 3 when 'untested' then 4 end as rc
        , case pik_spread_grade when 'checked' then 1 when 'matches_few_rows' then 2 when 'owner' then 3 when 'untested' then 4 end as rp
        , case spread_grade when 'checked' then 1 when 'matches_few_rows' then 2 when 'owner' then 3 when 'untested' then 4 end as rt
    from {{ ref('int_text_rate_read') }}
)
select accession, context_id, 'sum_of_legs' as problem from r
where spread_cash is not null and pik_spread is not null and (spread is null or abs(spread - (spread_cash + pik_spread)) > {{ var('text_legs_tolerance') }})
union all
select accession, context_id, 'cash_only_total_differs' from r
where spread_cash is not null and pik_spread is null and spread is distinct from spread_cash and spread_status <> 'other_leg_not_applied'
union all
select accession, context_id, 'pik_only_total_differs' from r
where pik_spread is not null and spread_cash is null and spread is distinct from pik_spread and spread_status <> 'other_leg_not_applied'
union all
select accession, context_id, 'total_without_legs' from r
where spread is not null and spread_cash is null and pik_spread is null
union all
select accession, context_id, 'leg_value_without_applied_status' from r
where (spread_cash is not null and spread_cash_status not in ('read_no_tag', 'read_equals_tag', 'printed_wins_over_tag'))
   or (pik_spread is not null and pik_spread_status not in ('read_no_tag', 'read_equals_tag', 'printed_wins_over_tag'))
union all
select accession, context_id, 'missing_rule_or_grade' from r
where (spread is not null and (spread_rule_id is null or spread_grade is null))
   or (spread_cash is not null and (spread_cash_rule_id is null or spread_cash_grade is null))
   or (pik_spread is not null and (pik_spread_rule_id is null or pik_spread_grade is null))
   or (spread is null and (spread_rule_id is not null or spread_grade is not null))
union all
select accession, context_id, 'grade_not_weaker_of_legs' from r
where spread is not null and rt is distinct from greatest(rc, rp)
