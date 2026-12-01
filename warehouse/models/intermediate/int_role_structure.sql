-- Decides rules 0 to 3 and 10 of the row roles (spec intermediate_spine.md 6.2) for every context of every parsed filing
-- of the five funds: superseded, not_schedule, aggregate (rule 10), comparative, or null when the context goes on to the
-- later rules.
--
--   0  the filing is not the one selected for its quarter (int_filing_selected), including a refused quarter -> superseded
--   1  no investment identifier member -> not_schedule. Exception: a cash context goes on, so that rule 8 can reach it
--      (the spec lists rule 8 after rule 1; read literally, rule 8 could never fire). A cash context has a member on
--      the cash and cash equivalents axis, no investment identifier member, and every other member on an axis listed
--      for rule 8 in seeds/role_pattern.csv (the issuer affiliation axis; fix round 2: one fund files its money-market
--      funds on the cash axis plus the affiliation axis).
--  10  (totals slice T1, decided in rule 1's place, before rule 2) a context rule 1 catches is aggregate instead when
--      ALL hold: it carries the investment fair value read through seed concept_map (int_context_feature
--      fair_value_source 'standard'; a filer concept does not count), its instant is the filing's period end, and every
--      dimension on it is on an axis of seed aggregate_axis whose kind is class, industry, affiliation or issuer (matched
--      on the axis local name under the prefix us-gaap or us-gaap-supplement, macro aggregate_axis_standard_prefix;
--      totals slice T2: a filer-extension axis with the same local name does not qualify). A context with no dimension at all qualifies when the seed has a row of kind
--      none (the fund total). Rows of kind excluded name axes kept out on purpose, with the reason. The seed is the only
--      place these axes are named for rule 10 (seed role_pattern also names the affiliation axis, for rule 8). Every other context rule 1 catches stays not_schedule. Two fair-value facts with
--      different numbers do not stop it (controller ruling R0b): the row is aggregate, the value is not decided here.
--   2  the instant is not the filing's period end (an earlier instant, or a duration context) -> comparative
--   3  no fair value -> not_schedule. Fair-value facts that carry two different numbers -> unresolved.
with filing as (
    select
        c.accession
        , c.cik
        , c.report_date
        , s.accession as selected_accession
        , s.refusal_reason
    from {{ ref('int_filing_candidate') }} c
    join {{ ref('int_filing_selected') }} s on s.cik = c.cik and s.report_date = c.report_date
)

, member as (
    select
        m.accession
        , m.context_id
        , m.axis like '%:CashAndCashEquivalentsAxis' as is_cash_axis
        , m.axis like '%:InvestmentIdentifierAxis' as is_identifier_axis
        , exists (
            select 1 from {{ ref('role_pattern') }} p
            where p.rule_number = 8 and p.applies_to = 'axis'
              and regexp_matches(lower(regexp_replace(m.axis, '^.*:', '')), p.pattern)
          ) as is_cash_companion_axis
    from {{ ref('stg_filed_context_member') }} m
)

, cash_axis as (
    select accession, context_id
    from member
    group by 1, 2
    having bool_or(is_cash_axis)
       and not bool_or(is_identifier_axis)
       and bool_and(is_cash_axis or is_cash_companion_axis)
)

, aggregate_axis as (
    select axis, kind from {{ ref('aggregate_axis') }}
    where kind in ('class', 'industry', 'affiliation', 'issuer')
)

-- rule 10: contexts with at least one dimension, every one on an aggregate axis of the seed
, aggregate_dimensioned as (
    select m.accession, m.context_id, string_agg(distinct a.kind, '+' order by a.kind) as kinds
    from {{ ref('stg_filed_context_member') }} m
    left join aggregate_axis a on a.axis = regexp_replace(m.axis, '^.*:', '')
        and {{ aggregate_axis_standard_prefix('m.axis') }}
    group by 1, 2
    having bool_and(a.axis is not null)
)

, with_member as (
    select distinct accession, context_id from {{ ref('stg_filed_context_member') }}
)

, fund_total_listed as (
    select count(*) > 0 as listed from {{ ref('aggregate_axis') }} where kind = 'none'
)

, featured as (
    select
        cf.*
        , ca.context_id is not null as is_cash_axis
        , not cf.has_identifier_member and ca.context_id is null as is_rule_1
        , coalesce(
            cf.fair_value_source = 'standard'
            and cf.fair_value_fact_count > 0
            and cf.is_filing_period_end
            and (
                ad.context_id is not null
                or (wm.context_id is null and (select listed from fund_total_listed))
            ), false) as is_aggregate_axis_total
        , case when wm.context_id is null then 'none' else ad.kinds end as aggregate_kinds
    from {{ ref('int_context_feature') }} cf
    left join cash_axis ca on ca.accession = cf.accession and ca.context_id = cf.context_id
    left join aggregate_dimensioned ad on ad.accession = cf.accession and ad.context_id = cf.context_id
    left join with_member wm on wm.accession = cf.accession and wm.context_id = cf.context_id
)


select
    cf.accession
    , cf.context_id
    , f.cik
    , f.report_date
    , cf.is_cash_axis
    , case
        when f.selected_accession is distinct from cf.accession then 'superseded'
        when cf.is_rule_1 and cf.is_aggregate_axis_total then 'aggregate'
        when cf.is_rule_1 then 'not_schedule'
        when not cf.is_filing_period_end then 'comparative'
        when cf.fair_value_fact_count = 0 then 'not_schedule'
        when cf.fair_value is null then 'unresolved'
      end as role
    , case
        when f.selected_accession is distinct from cf.accession then 0
        when cf.is_rule_1 and cf.is_aggregate_axis_total then 10
        when cf.is_rule_1 then 1
        when not cf.is_filing_period_end then 2
        when cf.fair_value is null then 3
      end as role_rule
    , case
        when f.selected_accession is distinct from cf.accession and f.refusal_reason is not null
            then 'quarter refused: ' || f.refusal_reason
        when f.selected_accession is distinct from cf.accession
            then 'filing not selected; selected ' || f.selected_accession
        when cf.is_rule_1 and cf.is_aggregate_axis_total
            then 'no investment identifier member; investment fair value at the period end, aggregate kind '
                || cf.aggregate_kinds || ' (seed aggregate_axis)'
        when cf.is_rule_1 then 'no investment identifier member'
        when not cf.is_filing_period_end and cf.period_type = 'instant' then 'instant is not the period end'
        when not cf.is_filing_period_end then 'not an instant at the period end'
        when cf.fair_value_fact_count = 0 then 'no fair value fact'
        when cf.fair_value is null then 'fair value facts carry no single number'
      end as reason
from featured cf
join filing f on f.accession = cf.accession
