-- Text slice C task C9 (2026-11-29): the published numbers that depend on the class, as CANDIDATE changes. Nothing here changes a value:
-- the owner signs a rule (seed class_value_rule_signed, empty today) before int_field_classed applies it. One row per published position,
-- field and candidate change. On the corrected side: it reads the corrected numbers (int_field_corrected) and the class of the position
-- after corrections (int_class_position); no read model reads it (pytests/test_text_models_no_production.py).
--
-- The rules are data (seed class_value_rule: rule key, field, effect, the family or category it applies to, the condition, a precedence);
-- no class word is written here. A position matches a rule where its category's family (seed class_category) or its category is the
-- rule's, it is not an excepted category, and the condition holds. Where several sub-rules of one rule match one position, the lowest
-- precedence wins (R1a before R1b before R1c before R1d), so a position sits in at most one sub-rule of each rule.
-- Conditions (facts read from the corrected values of the row):
--   principal_nonzero          the principal or the dollar principal is a value other than zero
--   principal_equals_shares    principal_nonzero, and the row's share count equals the principal (a unit count tagged as principal)
--   principal_with_rate        principal_nonzero, and a rate or spread is on the row (corrected interest_rate, interest_rate_cash, pik_rate,
--                              spread; or the text read's all-in, cash or PIK rate, spread, cash spread or PIK spread)
--   principal_from_share_count principal_nonzero, and this layer moved the principal from a share count (action par_tagged_as_units)
--   pik_only_coupon            the PIK-only reading is withheld on the row (interest_rate unresolved, reason text_not_read, a PIK rate
--                              above zero), int_text_rate_read reports the reference rate as not_printed (an absent, unresolved or
--                              conflicting read is insufficient), and the fund declares the coupon
--                              reading (pik_only_is_coupon) on the report date
--   pik_only_margin            the same withheld reading, a reference rate is printed on the row, and the fund declares the margin
--                              reading (pik_only_is_margin) on the report date
-- Effects: empty (value_after null), set_from_pik_rate (the corrected PIK rate), set_zero (0). A candidate that would not change the
-- value is not a row.
-- class_basis: label_only where the category came from the label fallback; unsure_rule where the vocabulary rule that gave the category
-- is on the owner's unsure list (int_class_text_rule.unsure_other); else page. A seed row of basis page matches only class_basis page; a row
-- of basis unsure (rule keys <key>_unsure_basis) only label_only and unsure_rule, so the two keys of one rule never share a position.
-- A candidate is only as good as the class read; agreement of the class with production is consistency, not correctness.
with rule as (
    select
        rule_key
        , rule as rule_name
        , field
        , effect
        , case when nullif(applies_family, '') is null then []::varchar[] else string_split(applies_family, ';') end as family_list
        , case when nullif(applies_category, '') is null then []::varchar[] else string_split(applies_category, ';') end as category_list
        , case when nullif(except_category, '') is null then []::varchar[] else string_split(except_category, ';') end as except_list
        , condition
        , precedence
        , basis
    from {{ ref('class_value_rule') }}
)

, pos as (
    select
        p.accession, p.context_id, p.cik, p.report_date, p.category, p.category_rule_id, c.family
        , case
            when p.category_source = 'label' then 'label_only'
            when t.unsure_other is not null then 'unsure_rule'
            else 'page'
          end as class_basis
    from {{ ref('int_class_position') }} p
    join {{ ref('class_category') }} c on c.value = p.category
    left join {{ ref('int_class_text_rule') }} t on t.rule_id = p.category_rule_id
)

, val as (
    select
        accession
        , context_id
        , any_value(value) filter (where field = 'principal_amount') as principal
        , any_value(value) filter (where field = 'principal_amount_usd') as principal_usd
        , any_value(action) filter (where field = 'principal_amount') as principal_action
        , any_value(value) filter (where field = 'shares') as shares
        , any_value(value) filter (where field = 'pik_rate') as pik_rate
        , bool_or(field in ('interest_rate', 'interest_rate_cash', 'pik_rate', 'spread') and value is not null) as tag_rate
        , bool_or(field = 'interest_rate' and status = 'unresolved' and reason = 'text_not_read') as rate_withheld
    from {{ ref('int_field_corrected') }}
    group by 1, 2
)

, reading as (
    -- the PIK-only readings a fund declares, by date (wrapper copies)
    select cik, action, valid_from, valid_to
    from {{ ref('stg_reading_rule') }}
    where action in ('pik_only_is_coupon', 'pik_only_is_margin')
)

, fact as (
    select
        p.*
        , v.principal
        , v.pik_rate
        , coalesce(v.principal, 0) <> 0 or coalesce(v.principal_usd, 0) <> 0 as principal_nonzero
        , v.shares is not null and v.principal is not null and abs(v.principal - v.shares) < 0.001 as principal_is_shares
        , coalesce(v.tag_rate, false)
          or coalesce(coalesce(r.all_in_rate, r.cash_rate, r.pik_rate, r.spread, r.spread_cash, r.pik_spread) is not null, false) as has_rate
        , coalesce(v.principal_action = 'par_tagged_as_units', false) as principal_from_count
        , coalesce(v.rate_withheld, false) and coalesce(v.pik_rate, 0) > 0 as pik_only
        , r.reference_rate is not null as reference_printed
        , r.reference_rate_status = 'not_printed' as no_reference_printed
        , exists (
            select 1 from reading g
            where g.cik = p.cik and g.action = 'pik_only_is_coupon'
              and (g.valid_from is null or g.valid_from <= p.report_date) and (g.valid_to is null or g.valid_to >= p.report_date)
          ) as coupon_declared
        , exists (
            select 1 from reading g
            where g.cik = p.cik and g.action = 'pik_only_is_margin'
              and (g.valid_from is null or g.valid_from <= p.report_date) and (g.valid_to is null or g.valid_to >= p.report_date)
          ) as margin_declared
    from pos p
    left join val v on v.accession = p.accession and v.context_id = p.context_id
    left join {{ ref('int_text_rate_read') }} r on r.accession = p.accession and r.context_id = p.context_id
)

, cond as (
    select
        *
        , principal_nonzero and principal_is_shares as c_principal_equals_shares
        , principal_nonzero and has_rate as c_principal_with_rate
        , principal_nonzero and principal_from_count as c_principal_from_share_count
        , pik_only and no_reference_printed and coupon_declared as c_pik_only_coupon
        , pik_only and reference_printed and margin_declared as c_pik_only_margin
    from fact
)

, matched as (
    select
        c.accession, c.context_id, c.cik, c.report_date, c.category, c.category_rule_id, c.family, c.class_basis, c.pik_rate
        , r.rule_key, r.rule_name, r.field, r.effect, r.condition, r.precedence
    from cond c
    join rule r
        on (len(r.family_list) = 0 or list_contains(r.family_list, c.family))
        and (len(r.category_list) = 0 or list_contains(r.category_list, c.category))
        and not list_contains(r.except_list, c.category)
        -- fix round 1 (controller ruling 32): a class on an unsure basis (label_only, unsure_rule) takes the rule's _unsure_basis key, so
        -- the owner can sign a rule without those positions
        and (r.basis = 'unsure') = (c.class_basis <> 'page')
    where case r.condition
            when 'principal_nonzero' then c.principal_nonzero
            when 'principal_equals_shares' then c.c_principal_equals_shares
            when 'principal_with_rate' then c.c_principal_with_rate
            when 'principal_from_share_count' then c.c_principal_from_share_count
            when 'pik_only_coupon' then c.c_pik_only_coupon
            when 'pik_only_margin' then c.c_pik_only_margin
            else false
          end
)

, chosen as (
    -- one sub-rule per position and rule: the lowest precedence among the matching sub-rules of that rule
    select *
    from matched
    qualify precedence = min(precedence) over (partition by accession, context_id, rule_name)
)

, valued as (
    select
        m.*
        , f.value as value_before
        , case m.effect
            when 'empty' then null
            when 'set_from_pik_rate' then m.pik_rate
            when 'set_zero' then 0.0
          end as value_after
    from chosen m
    join {{ ref('int_field_corrected') }} f on f.accession = m.accession and f.context_id = m.context_id and f.field = m.field
)

select
    accession
    , context_id
    , cik
    , report_date
    , rule_key as rule
    , rule_name
    , field
    , effect
    , value_before
    , value_after
    , condition as reason
    , class_basis
    , category
    , family
    , category_rule_id
from valued
where value_before is distinct from value_after
