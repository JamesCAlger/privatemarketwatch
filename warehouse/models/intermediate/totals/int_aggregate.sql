-- Totals slice T2: one row per aggregate context, every row of int_source_row with role aggregate (rules 4, 5, 6 and
-- 10). Owner decision: one role value aggregate; what an aggregate totals, and whether it is a total or a subtotal, lives
-- here, in rows for aggregates only; the row table gets no new column. Decides no role and changes no amount.
--
-- recognised_by: tag (rule 10, a context with no identifier whose axes are in seed aggregate_axis), label (rules 4 and
--   5; label_kind is the kind of label from the role_pattern id: total, net_assets, affiliation_heading, cash_bucket),
--   sum (rule 6, the label starts other rows' labels and its fair value is their sum), fund_rule (rule 11, read-layer
--   defects 1b: a fund rule aggregate_without_term_fact; level total where the rule's parameter matches the label,
--   int_role_fund_aggregate.is_total, else subtotal).
-- level: rule 10 from the kinds: none (no dimension) -> total, one kind -> subtotal, two or more -> cross_subtotal.
--   Rules 4 to 6 from what the row states: rule 6 -> subtotal (it sums the rows its label starts, one label key);
--   affiliation_heading -> subtotal; net_assets -> total; a total label whose segment names the whole schedule (total
--   investments, total portfolio investments, optionally at fair value) -> total, any other total label -> subtotal;
--   cash_bucket -> unknown (the label does not say whether the bucket totals other rows).
-- kinds, members (rule 10 only): the seed kinds, sorted, and the members as kind=member, sorted; member is the local
--   name (prefix dropped: filers move a member between us-gaap and us-gaap-supplement). A fund total: kinds [none],
--   members []. label_text (rules 4 to 6 only): the identifier label.
-- fair_value: the context's single fair value (int_context_feature). Where its fair-value facts carry two numbers
--   (controller ruling R4): the fact with the finer precision (larger decimals; INF is finest) is taken, the other kept
--   in fair_value_other (status finer_precision); never averaged. Equal precision and different numbers: null, status
--   conflict. No non-nil fact: null, status none. fair_value_decimals: the decimals of the value taken.
-- term_facts (controller ruling R3): the other position-like facts the context carries, sorted, not interpreted:
--   concept_map fields cost, maturity, ownership_percent, pik_rate, principal_amount, rate, shares, spread (a nil fact
--   counts, as in int_context_feature), and concepts read as a term fact through a fund rule concept_is_term_fact, as
--   fund_rule:<local name> (one such rule reads a us-gaap concept). Share of net assets is not a term fact here
--   (totals carry it).
-- twin_of (rule 10 only): twins are aggregates of one accession and date with the same kinds and the same non-zero fair
--   value whose members differ in exactly one member on each side, and both differing members are on the class axis
--   (controller ruling 9, 2026-11-30: a twin is one amount under two member names of the class or investment-type
--   axis; every twin observed in the five funds differs there). The twin kept is the earliest by ordinal: the order the
--   filing states the context in (its first fair-value fact's fact_index; context ids are not ordered for every filer),
--   then the context id. Every later twin names the earliest twin it pairs with. A twin is never summed twice by any
--   later model: a model that sums aggregates takes only rows with twin_of null. Not twins: an equal zero (says
--   nothing); members that differ on two or more axes; a difference on the industry, issuer or affiliation axis,
--   whatever the values (two equal industry or issuer totals are two totals; one fund prints issuer subtotals rounded
--   to 0.1 million and 874 pairs of different issuers share a value). Among rows with twin_of null, (accession,
--   block_key) is unique (tests/int_aggregate_block_key_unique.sql), so no total is summed twice.
-- part_of: null. No rule says one member is a part of another; candidate pairs are listed by
--   scripts/totals/q_t2_6_part_of_candidates.sql, never set here.
-- block_key (ruling 1): cik|report_date|level|what it totals (members joined by ',', 'none' for the fund total, or
--   'label:' and the label lowercased with every run of other than a-z and 0-9 made one space, then for rules 4 to
--   6 the context's other members as axis=member, local names, sorted, after a '|' (ruling 10: the fund's cash bucket
--   and a JV's cash bucket share a label and differ by the legal-entity member)). Not the accession, so it survives a re-filed quarter.
--   Twins carry different keys. T6 adds the schedule and the printed row.
with agg as (
    select s.accession, s.context_id, s.cik, s.report_date, s.role_rule, s.rule_id
    from {{ ref('int_source_row') }} s
    where s.role = 'aggregate'
)

, axis_kind as (
    select axis, kind from {{ ref('aggregate_axis') }}
    where kind in ('class', 'industry', 'affiliation', 'issuer')
)

, member as (
    select
        m.accession
        , m.context_id
        , list(distinct a.kind order by a.kind) as kinds
        , list(a.kind || '=' || regexp_replace(m.member, '^.*:', '') order by a.kind || '=' || regexp_replace(m.member, '^.*:', ''))
            as members
    from {{ ref('stg_filed_context_member') }} m
    semi join agg g on g.accession = m.accession and g.context_id = m.context_id and g.role_rule = 10
    join axis_kind a on a.axis = regexp_replace(m.axis, '^.*:', '') and {{ aggregate_axis_standard_prefix('m.axis') }}
    group by 1, 2
)

, fv_fact as (
    select
        f.accession
        , f.context_id
        , f.value_numeric
        , f.fact_index
        , coalesce(try_cast(f.decimals as integer), case when upper(f.decimals) = 'INF' then 99 end) as decimals
    from {{ ref('stg_filed_fact') }} f
    semi join agg g on g.accession = f.accession and g.context_id = f.context_id
    join {{ ref('concept_map') }} cm
        on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
    where not coalesce(f.is_nil, false) and f.value_numeric is not null
)

, fv_finest as (
    select accession, context_id, max(decimals) as finest_decimals
    from fv_fact
    group by 1, 2
)

, fv as (
    select
        f.accession
        , f.context_id
        , count(distinct f.value_numeric) as distinct_values
        , count(distinct f.value_numeric) filter (where f.decimals is not distinct from x.finest_decimals) as finest_values
        , min(f.value_numeric) filter (where f.decimals is not distinct from x.finest_decimals) as finest_value
        , any_value(x.finest_decimals) as finest_decimals
        , min(f.fact_index) as first_fact_index
        -- the value at the next coarser precision (the other fact); with more than two values, the finest of the rest
        , arg_max(f.value_numeric, coalesce(f.decimals, -99))
            filter (where f.decimals is distinct from x.finest_decimals) as other_value
    from fv_fact f
    join fv_finest x on x.accession = f.accession and x.context_id = f.context_id
    group by 1, 2
)

, filer_term as (
    -- concepts read as a term fact through a fund rule (concept_is_term_fact), matched as int_context_feature matches them
    select f.accession, f.context_id, list(distinct 'fund_rule:' || f.concept_local) as names
    from {{ ref('stg_filed_fact') }} f
    join agg g on g.accession = f.accession and g.context_id = f.context_id
    join {{ ref('stg_reading_rule') }} r
        on r.action = 'concept_is_term_fact'
        and r.cik = g.cik
        and f.concept_namespace glob r.sel_concept_namespace
        and r.sel_concept_local = f.concept_local
        and (r.sel_accession is null or r.sel_accession = f.accession)
        and (r.valid_from is null or r.valid_from <= g.report_date)
        and (r.valid_to is null or r.valid_to >= g.report_date)
    group by 1, 2
)

, standard_term as (
    select f.accession, f.context_id, list(distinct cm.field) as names
    from {{ ref('stg_filed_fact') }} f
    semi join agg g on g.accession = f.accession and g.context_id = f.context_id
    join {{ ref('concept_map') }} cm
        on cm.field not in ('fair_value', 'pct_of_net_assets')
        and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
    group by 1, 2
)

, described as (
    select
        g.accession
        , g.context_id
        , g.cik
        , g.report_date
        , g.role_rule
        , g.rule_id
        , case when g.role_rule = 10 then 'tag' when g.role_rule in (4, 5) then 'label' when g.role_rule = 6 then 'sum'
            when g.role_rule = 11 then 'fund_rule' end
            as recognised_by
        , fa.is_total as fund_rule_is_total
        , case when g.role_rule in (4, 5) then regexp_replace(g.rule_id, '^r[0-9]+_', '') end as label_kind
        , case when g.role_rule = 10 then coalesce(m.kinds, ['none']) end as kinds
        , case when g.role_rule = 10 then coalesce(m.members, []::varchar[]) end as members
        , case when g.role_rule <> 10 then cf.identifier_label end as label_text
        -- rules 4 to 6: the context's other members (not the identifier), axis=member, local names, sorted (ruling 10)
        , case when g.role_rule <> 10 then list_sort(list_transform(
            range(1, len(cf.other_axes) + 1)
            , i -> regexp_replace(cf.other_axes[i], '^.*:', '') || '=' || regexp_replace(cf.other_members[i], '^.*:', ''))) end as label_members
        , cf.fair_value as feature_fair_value
        , f.distinct_values
        , f.finest_values
        , f.finest_value
        , f.finest_decimals
        , f.other_value
        , list_sort(list_distinct(list_concat(coalesce(st.names, []), coalesce(ft.names, [])))) as term_facts
        , f.first_fact_index as ordinal
    from agg g
    join {{ ref('int_context_feature') }} cf on cf.accession = g.accession and cf.context_id = g.context_id
    left join member m on m.accession = g.accession and m.context_id = g.context_id
    left join fv f on f.accession = g.accession and f.context_id = g.context_id
    left join standard_term st on st.accession = g.accession and st.context_id = g.context_id
    left join filer_term ft on ft.accession = g.accession and ft.context_id = g.context_id
    left join {{ ref('int_role_fund_aggregate') }} fa
        on g.role_rule = 11 and fa.accession = g.accession and fa.context_id = g.context_id
)

, valued as (
    select
        *
        , case
            when role_rule = 10 and len(kinds) = 1 and kinds[1] = 'none' then 'total'
            when role_rule = 10 and len(kinds) = 1 then 'subtotal'
            when role_rule = 10 then 'cross_subtotal'
            when role_rule = 6 then 'subtotal'
            when role_rule = 11 and fund_rule_is_total then 'total'
            when role_rule = 11 then 'subtotal'
            when label_kind = 'net_assets' then 'total'
            when label_kind = 'affiliation_heading' then 'subtotal'
            when label_kind = 'total' and len(list_filter(
                string_split(lower(label_text), '|')
                , s -> regexp_full_match(trim(regexp_replace(s, '\s+', ' ', 'g')), 'total (portfolio )?investments( at fair value)?')
            )) > 0 then 'total'
            when label_kind = 'total' then 'subtotal'
            else 'unknown'
          end as level
        , case
            when feature_fair_value is not null then feature_fair_value
            when finest_values = 1 then finest_value
          end as fair_value
        , case
            when feature_fair_value is not null then 'single'
            when coalesce(distinct_values, 0) = 0 then 'none'
            when finest_values > 1 then 'conflict'
            else 'finer_precision'
          end as fair_value_status
    from described
)

, twin_candidate as (
    select
        accession, report_date, context_id, kinds, members, fair_value
        -- the order the filing states the contexts in: first fair-value fact, then the context id
        , lpad(cast(coalesce(ordinal, 999999999) as varchar), 10, '0') || '|' || context_id as order_key
    from valued
    where role_rule = 10 and fair_value is not null and fair_value <> 0
)

, twin_pair as (
    -- b is a twin of a when a comes first by ordinal and the two differ in exactly one member, not on the issuer axis
    select
        b.accession
        , b.context_id
        , arg_min(a.context_id, a.order_key) as twin_of
    from twin_candidate b
    join twin_candidate a
        on a.accession = b.accession and a.report_date = b.report_date
        and a.kinds = b.kinds and a.fair_value = b.fair_value
        and a.order_key < b.order_key
    -- two-sided: each side has exactly one member the other lacks, and both are on the class axis
    where len(list_filter(b.members, x -> not list_contains(a.members, x))) = 1
      and len(list_filter(a.members, x -> not list_contains(b.members, x))) = 1
      and starts_with(list_filter(b.members, x -> not list_contains(a.members, x))[1], 'class=')
      and starts_with(list_filter(a.members, x -> not list_contains(b.members, x))[1], 'class=')
    group by 1, 2
)

, twinned as (
    select v.*, p.twin_of
    from valued v
    left join twin_pair p on p.accession = v.accession and p.context_id = v.context_id
)

select
    accession
    , context_id
    , cik
    , report_date
    , role_rule
    , rule_id
    , recognised_by
    , label_kind
    , level
    , kinds
    , members
    , label_text
    , fair_value
    , case when fair_value is not null and fair_value = finest_value then finest_decimals end as fair_value_decimals
    , case when fair_value_status = 'finer_precision' then other_value end as fair_value_other
    , fair_value_status
    , term_facts
    , twin_of
    , cast(null as varchar) as part_of
    , cik || '|' || cast(report_date as varchar) || '|' || level || '|'
        || case
            when role_rule = 10 and len(members) = 0 then 'none'
            when role_rule = 10 then array_to_string(members, ',')
            else 'label:' || trim(regexp_replace(lower(coalesce(label_text, '')), '[^a-z0-9]+', ' ', 'g'))
                || case when len(label_members) > 0 then '|' || array_to_string(label_members, ',') else '' end
          end as block_key
from twinned
