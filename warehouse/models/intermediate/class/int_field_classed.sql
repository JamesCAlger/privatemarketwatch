-- Text slice C task C9 (2026-11-29): the corrected value of every field of every position, with the values set on the corrected side:
-- signed class rules and the spread reading rules (slice 6 S4a). One row per (accession, context_id, field) of int_field_corrected.
-- Two kinds of rule set a value here, and rule_kind says which:
--   class_rule    a class-dependent candidate change (int_class_value_candidate), applied ONLY where its rule key is signed by the owner
--                 (seed class_value_rule_signed). On 2026-12-14 the owner signed R2a and R2b (docs/HANDOFF.md).
--   reading_rule  slice 6 S4a (2026-12-14, owner approval of docs/s4_reasons_design.md Part A and B.6): a fund's declared reading that
--                 needs the printed page, which int_field_rule cannot read (int_text_rate_read reads int_field_normalised: a cycle). No
--                 signature key: the owner approved the design itself, so these rows are NOT gated by class_value_rule_signed and never
--                 appear in it. Two, both on the spread:
--                   int_spread_printed_total    spread = the tagged spread or the tagged spread plus the tagged PIK, whichever equals
--                                               the printed total margin; reason printed_total where decided. Where it leaves the
--                                               spread unresolved its own reason is kept (published_reason; applied false).
--                   int_spread_pik_only_absent  the spread of a PIK-only coupon row with no printed reference rate is empty, status
--                                               absent in int_observation_field; reason pik_only_no_margin.
--                 Slice 6 S6a (2026-12-14, owner ruling "page against tag"), on the all-in rate and its cash leg:
--                   int_rate_page_over_tag      interest_rate = the page number read by an accepted rule from a schedule column, where
--                                               a rate_printed_wins rule covers the row or the page chooses between two disagreeing
--                                               tags; interest_rate_cash = that less the PIK rate (else the page). Only its decided rows
--                                               are carried (reason printed_wins_over_tag or page_chooses_tag); rule = the text rule
--                                               that read the page number. int_observation_field then gives the kind all_in.
--                 Slice 6 (2026-12-15, owner ruling of 2026-12-14 after the S4 and S5 build), on the all-in rate and its cash leg:
--                   int_rate_margin_reading_absent  where the signed R2b set the spread and the page prints no all-in rate, both
--                                               fields are empty, status absent in int_observation_field (and the kind has no value);
--                                               reason margin_reading_no_all_in; rule = the fund's pik_only_is_margin rule. A slice 8
--                                               item (a derived all-in rate), not a finding.
--                 A position and field has at most one of the two kinds (test int_field_classed_reading_rule_applied): a signed class
--                 rule would take precedence, but none overlaps today.
--   value            the signed candidate's value_after; else the reading rule's value where it decides; else the corrected value
--   value_before     the corrected value
--   rule             the candidate's rule key (null where the position and field have no candidate); for a reading rule, the fund's
--                    reading rule id (stg_reading_rule)
--   rule_kind        class_rule, reading_rule, or null
--   reason           class_rule: candidate_signed or candidate_not_signed. reading_rule: printed_total, pik_only_no_margin,
--                    printed_wins_over_tag, page_chooses_tag or margin_reading_no_all_in where applied; printed_total_not_read, pik_above_printed_total, printed_total_differs or not_debt where the spread
--                    total rule leaves the spread unresolved. Null elsewhere.
--   published_reason the reason int_field_classed gives the published value, where it gives one: reason where applied, and the spread
--                    total rule's reason where it leaves the spread unresolved; null elsewhere (the corrected reason stands). Read by
--                    int_observation_field, which takes it in place of the corrected reason.
--   applied          true where a signed candidate or a deciding reading rule set the row (whether or not the value changes; a
--                    candidate is a row only where it would change the value, so for class rules the two coincide; comment
--                    corrected in the final fix wave, minor M10)
-- Read by int_observation_field (slice 6 S2), the warehouse's own observation table. The comparison models (cmp_amount, cmp_rate,
-- cmp_row_set) still read int_field_corrected, so they do not see a value set here. A rate set here carries no rate kind: a consumer
-- that takes a signed R2a or R3 interest_rate must take its kind as all_in.
with candidate as (
    select accession, context_id, field, rule, value_after
    from {{ ref('int_class_value_candidate') }}
)

, signed as (
    select distinct rule_key from {{ ref('class_value_rule_signed') }} where rule_key is not null
)

, reading as (
    select accession, context_id, 'spread' as field, reading_rule_id as rule, value, decision <> 'unresolved' as decides
        , case when decision <> 'unresolved' then 'printed_total' else reason end as reason
    from {{ ref('int_spread_printed_total') }}
    union all
    select accession, context_id, 'spread', reading_rule_id, null::double, true, reason
    from {{ ref('int_spread_pik_only_absent') }}
    -- slice 6 S6a: only the decided rows; a row the page rule does not apply keeps the corrected value and reason untouched
    union all
    select r.accession, r.context_id, x.field, r.reading_rule_id, x.value, true, r.reason
    from {{ ref('int_rate_page_over_tag') }} r
    cross join lateral (values ('interest_rate', r.interest_rate), ('interest_rate_cash', r.interest_rate_cash)) x(field, value)
    where r.decision = 'page'
    -- slice 6, 2026-12-15: R2b set the spread and no all-in rate is printed; both rate fields empty (absent)
    union all
    select m.accession, m.context_id, x.field, m.reading_rule_id, null::double, true, m.reason
    from {{ ref('int_rate_margin_reading_absent') }} m
    cross join (values ('interest_rate'), ('interest_rate_cash')) x(field)
)

, joined as (
    select
        f.accession
        , f.context_id
        , f.field
        , f.cik
        , f.report_date
        , f.value as value_before
        , c.rule as class_rule
        , c.value_after
        , s.rule_key is not null as class_applied
        , g.rule as reading_rule
        , g.value as reading_value
        , g.reason as reading_reason
        , coalesce(g.decides, false) and c.rule is null as reading_applied
    from {{ ref('int_field_corrected') }} f
    left join candidate c on c.accession = f.accession and c.context_id = f.context_id and c.field = f.field
    left join signed s on s.rule_key = c.rule
    left join reading g on g.accession = f.accession and g.context_id = f.context_id and g.field = f.field
)

select
    accession
    , context_id
    , field
    , cik
    , report_date
    , case when class_applied then value_after when reading_applied then reading_value else value_before end as value
    , value_before
    , coalesce(class_rule, reading_rule) as rule
    , case when class_rule is not null then 'class_rule' when reading_rule is not null then 'reading_rule' end as rule_kind
    , case
        when class_rule is not null and class_applied then 'candidate_signed'
        when class_rule is not null then 'candidate_not_signed'
        else reading_reason
      end as reason
    , case
        when class_applied then 'candidate_signed'
        when class_rule is null then reading_reason
      end as published_reason
    , class_applied or reading_applied as applied
from joined
