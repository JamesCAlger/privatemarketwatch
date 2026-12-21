-- Text slice I task I6 (2026-12-07): the industry corrections (extracted_industry, seed correction_field step industry) as a TEST SET for
-- the industry read (spec 19-T11), then decided. One row per correction target that passes int_correction_screen at step industry, same
-- grain as the screen (correction_id, accession, context_id). int_correction_application takes the outcome of each row from here
-- (pattern of int_correction_class, task C10, and int_correction_name, task L8).
--
-- A correction is compared with the PRINTED industry of the read (industry_text of macro industry_printed_read: the same definition
-- int_industry_read uses, nothing filled). Lineage: int_industry_read cannot be read here; its fill reads int_name_corrected, which reads
-- int_correction_application, which reads this model. The printed part reads no correction outcome. industry_filled is not compared (it
-- needs the corrected names): int_industry_corrected and docs/i6_industry_corrections.csv show it beside the correction.
-- The comparison is by page key (macro page_heading_key, the key the read's headings carry): case, '(continued)', bracketed marks and
-- spacing are not differences. "Software (Continued)" reproduces "software".
--
-- value_before     the read's industry_text (null where nothing that is an industry is printed above the row)
-- value_after      what was typed (white space made one space); null for a withdrawal
-- heading_text_printed, heading_reading, not_industry_kind  the heading the page prints at the rule's level and how the fund's
--                  industry_heading rule reads it (industry, not_industry with its kind, no_heading_at_level, no_rule, several_rules), so a
--                  reader sees why a position has no industry_text
-- value_vs_heading equal where the correction's key equals the key of the printed heading at the level (heading_text_printed), differs
--                  where it does not, no_heading where none is printed, null for a withdrawal. Shown, not decided on: a heading the rule reads as not an industry
--                  gives no industry_text, so a correction equal to it is still held.
-- outcome / reason, the first that holds:
--   rejected  target_not_position   the target is not a position after corrections (int_row_corrected), as slice 5
--   no_op     target_not_published  the target is a position but not published (a JV or subsidiary schedule row): the industry is read for
--                                   published positions only (as the class step, ruling 35)
--   no_op     already_absent        a withdrawal where the read has no industry_text
--   no_op     reproduced_by_read    the correction's key equals the key of the read's industry_text. Consistency between the page and a typed
--                                   correction, not evidence that the correction is right. Nothing is retired: production still applies it.
--   no_op     value_not_an_industry the position sits under a heading the fund's industry_heading rule reads as not an industry, and the
--                                   correction's key is the key of a text the fund's rules list as not an industry (any rule of the fund,
--                                   any date: "Structured Finance" typed under "Structured Finance Investments"). Owner rulings 2026-12-09:
--                                   structured finance, and fund, vehicle or financing texts, are not industries; such a position has no
--                                   industry unless the underlying company's is known. Applied to nothing; not held: the owner has ruled.
--                                   A correction that gives a real industry to a position under such a heading is still held.
--   no_op     held_for_owner        any other: the correction differs from the printed industry, or the read has none (the heading is a
--                                   not_industry entry, or no heading is printed), or it withdraws a printed industry. Owner answer 5
--                                   (2026-12-02): listed with both values (docs/i6_industry_corrections.csv) and applied to nothing until
--                                   the owner reads the list. Releasing it later is a change of this outcome to applied (int_industry_corrected
--                                   already takes the correction's value on an applied outcome), or a change of the fund's industry_heading
--                                   rule, never a rewrite.
-- Conflict (PR 42 review fix 3, 2026-12-18; decided at the screen before): after the outcomes above, the corrections of one position
-- that are not rejected expected_value_differs and have different page keys are all rejected conflict (macro text_correction_conflict).
-- A stale warehouse correction does not count, so it cannot reject a valid one.
-- Agreement with the page is consistency, not correctness: the page and a typed correction can both be wrong, and no page was read by a
-- person.
with target as (
    select
        s.correction_id
        , s.store
        , s.cik
        , s.accession
        , s.context_id
        , s.report_date
        , s.field
        , s.field_row
        , s.is_withdrawal
        , s.expected_value
        , case when not s.is_withdrawal then nullif(trim(regexp_replace(s.value, '\s+', ' ', 'g')), '') end as value_typed
        , {{ text_correction_conflict_key('industry') }} as conflict_key
    from {{ ref('int_correction_screen') }} s
    where s.step = 'industry' and s.screen_outcome is null
)

, printed as (
    {{ industry_printed_read() }}
)

, joined as (
    select
        t.*
        , r.accession is not null as is_position_after
        , coalesce(r.is_published, false) as is_published
        , p.industry_text
        , p.industry_source
        , p.heading_text_printed
        , p.heading_reading
        , p.not_industry_kind
        , p.read_by
        , p.rule_id
        , {{ page_heading_key('t.value_typed') }} as value_key
        , case when p.industry_text is not null then {{ page_heading_key('p.industry_text') }} end as industry_key
        , case when p.heading_text_printed is not null then {{ page_heading_key('p.heading_text_printed') }} end as printed_heading_key
        , exists (
            select 1 from {{ ref('int_industry_heading_not_industry') }} n
            where n.cik = t.cik and n.heading_key = {{ page_heading_key('t.value_typed') }}
          ) as value_names_not_industry
    from target t
    left join {{ ref('int_row_corrected') }} r on r.accession = t.accession and r.context_id = t.context_id
    left join printed p on p.accession = t.accession and p.context_id = t.context_id
)

, decided as (
select
    correction_id
    , store
    , cik
    , accession
    , context_id
    , report_date
    , field
    , field_row
    , is_withdrawal
    , value_typed
    , expected_value
    , industry_text as value_before
    , value_typed as value_after
    , industry_source
    , heading_text_printed
    , heading_reading
    , not_industry_kind
    , read_by
    , rule_id
    , case
        when is_withdrawal then null
        when printed_heading_key is null then 'no_heading'
        when value_key = printed_heading_key then 'equal'
        else 'differs'
      end as value_vs_heading
    , case
        when not is_position_after then 'rejected|target_not_position'
        when not is_published then 'no_op|target_not_published'
        -- a null industry_text is the read's value: no printed industry (a fill from another filing is not the read, and an industry correction is never applied). No undecided state.
        when store = 'warehouse' and coalesce(industry_text, '(empty)') is distinct from expected_value
            then 'rejected|expected_value_differs'
        when is_withdrawal and industry_text is null then 'no_op|already_absent'
        when not is_withdrawal and value_key = industry_key then 'no_op|reproduced_by_read'
        when not is_withdrawal and heading_reading = 'not_industry' and value_names_not_industry then 'no_op|value_not_an_industry'
        else 'no_op|held_for_owner'
      end as outcome_key
    , conflict_key
from joined
)

, conflicted as (
    {{ text_correction_conflict('decided', "(select accession, context_id from " ~ ref('int_row_corrected') ~ ")") }}
)

select * exclude (conflict_key) from conflicted
