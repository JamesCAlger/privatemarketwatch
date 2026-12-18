-- Text slice I task I6 (2026-12-07): the industry of every published position AFTER the industry corrections. One row per position
-- published after corrections (int_industry_read: accession, context_id). Later tasks read this model for the industry after corrections.
-- Owner answer 5 (2026-12-02): a correction that differs from the printed industry is listed with both values and applied to nothing
-- until the owner reads the list (docs/i6_industry_corrections.csv). So today NO correction changes an industry: industry_text and
-- industry_filled equal the read's on every row (test int_industry_corrected_equals_read, to be relaxed when the owner releases
-- corrections). The correction stands beside the read.
-- Applying a listed correction later is a change of its outcome in int_correction_industry to applied (this model then takes the
-- correction's value), or a change of the fund's industry_heading rule (the read changes), never a rewrite of this model.
-- Lineage: it reads int_industry_read (the read, graded) and int_correction_industry (the decisions); neither reads it.
--   industry_text          after corrections: the correction's value where its outcome is applied (none today), else the read's
--                          industry_text
--   industry_filled        after corrections: the correction's value where applied (none today), else the read's industry_filled
--   industry_text_read, industry_filled_read  the read (int_industry_read) before any industry correction
--   correction_id          the industry correction of this position: one whose outcome is not rejected first, then the lowest id
--                          (Part 2 Task 3 fix round 1: a rejected correction never hides a valid one; where all are rejected, the
--                          lowest id); correction_value and correction_outcome are that correction's; null where none
--   correction_count       how many industry corrections of the position reach int_correction_industry (0 where none)
--   correction_value       the correction's typed value
--   correction_outcome     reproduced (no_op reproduced_by_read), held (no_op held_for_owner), absent (no_op already_absent),
--                          rejected (a rejected correction: a conflict or an old value that is not the read's), applied (none today);
--                          null where the position has no correction
--   differs_from_read      industry_text is distinct from industry_text_read (false on every row today)
--   industry_rule_id, industry_filled_rule_id  slice 6 S2 follow-up (2026-12-14): the rule that gave industry_text and industry_filled
--                          (int_industry_read, same names); null where an applied correction sets the value (correction_id names it).
--                          New columns only.
--   industry_fill_source, fill_from_accession  slice 6 S5 (2026-12-15, owner rulings on industry fills): where industry_filled was
--                          borrowed from (int_industry_read: issuer_same_filing or issuer_other_filing, and the filing); printed for a
--                          printed industry; null where an applied correction sets the value or nothing is filled. int_observation_field
--                          reads industry_fill_source for the status of a filled value (filled_from_issuer).
--   industry_bucket        slice 6 S5 (2026-12-15): the bucket a row under a heading whose kind may not be filled is reported under
--                          (seed industry_heading_kind_fill, from int_industry_read); null elsewhere and where an applied correction
--                          sets the value. New columns only.
-- A correction on a target that is not a published position has no row here (the model starts from the published positions);
-- int_correction_industry gives it rejected target_not_position or no_op target_not_published. Nothing here says a value is right:
-- agreement of the page with a correction is consistency, not correctness.
with rd as (
    select * from {{ ref('int_industry_read') }}
)

, corr as (
    select
        accession
        , context_id
        -- a correction whose outcome is not rejected is picked first, then the lowest id (fix round 1: a stale rejected correction
        -- with a lower id must not hide a valid one)
        , arg_min(correction_id, (split_part(outcome_key, '|', 1) = 'rejected', correction_id)) as correction_id
        , count(*) as correction_count
        , arg_min(value_after, (split_part(outcome_key, '|', 1) = 'rejected', correction_id)) as value_after
        , arg_min(outcome_key, (split_part(outcome_key, '|', 1) = 'rejected', correction_id)) as outcome_key
    from {{ ref('int_correction_industry') }}
    group by 1, 2
)

, decided as (
    select
        r.accession
        , r.context_id
        , r.cik
        , r.report_date
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then c.value_after else r.industry_text end as industry_text
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then c.value_after else r.industry_filled end as industry_filled
        , r.industry_text as industry_text_read
        , r.industry_filled as industry_filled_read
        , r.grade
        , r.status
        , r.not_industry_kind
        , r.heading_text_printed
        , c.correction_id
        , coalesce(c.correction_count, 0) as correction_count
        , c.value_after as correction_value
        , case
            when c.outcome_key is null then null
            when split_part(c.outcome_key, '|', 1) = 'applied' then 'applied'
            when c.outcome_key = 'no_op|reproduced_by_read' then 'reproduced'
            when c.outcome_key = 'no_op|held_for_owner' then 'held'
            when c.outcome_key = 'no_op|value_not_an_industry' then 'not_an_industry'
            when c.outcome_key = 'no_op|already_absent' then 'absent'
            -- Part 2 Task 3 (notes item 8): a rejected correction (conflict, expected_value_differs) is not a held one
            when split_part(c.outcome_key, '|', 1) = 'rejected' then 'rejected'
          end as correction_outcome
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then null else r.industry_rule_id end as industry_rule_id
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then null else r.industry_filled_rule_id end
            as industry_filled_rule_id
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then null else r.industry_fill_source end as industry_fill_source
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then null else r.fill_from_accession end as fill_from_accession
        , case when split_part(c.outcome_key, '|', 1) = 'applied' then null else r.industry_bucket end as industry_bucket
    from rd r
    left join corr c on c.accession = r.accession and c.context_id = r.context_id
)

select
    * exclude (industry_rule_id, industry_filled_rule_id, industry_fill_source, fill_from_accession, industry_bucket)
    , industry_text is distinct from industry_text_read as differs_from_read
    , industry_rule_id
    , industry_filled_rule_id
    , industry_fill_source
    , fill_from_accession
    , industry_bucket
from decided
