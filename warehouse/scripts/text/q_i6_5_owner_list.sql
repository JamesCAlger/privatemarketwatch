-- Slice I task I6, the owner list (CSV docs/i6_industry_corrections.csv, written by scripts/text/i6_export_list.py): every industry
-- correction (int_correction_application field extracted_industry, one row per correction and target) with the fund (cik), quarter,
-- store and key, the position's issuer and instrument after corrections (int_name_corrected), the heading printed at the fund's
-- industry level above it, how the fund's industry_heading rule reads that heading (heading_reading: industry, not_industry with
-- not_industry_kind, no_heading_at_level, no_rule, several_rules), the read's industry_text and industry_filled (int_industry_corrected,
-- equal to the read: nothing is applied), the correction's value, whether it equals the printed heading by page key (value_vs_heading),
-- and the outcome. Rows held for the owner (no_op held_for_owner) first.
-- owner_question, on held rows only, computed, never a decision:
--   heading read as not an industry  whether the typed value is to be the industry for positions under that heading; yes would be a
--                                    change to the fund's industry_heading rule (its not_industry entry), not row corrections
--   another industry printed          which of the two is the industry
--   no heading printed                whether the typed value is to be the industry of a row with no printed industry
--   withdrawal                        whether the position is to have no industry
-- Owner answer 5: no held correction is applied until the owner reads this list. Read only.
with a as (
    select correction_id, cik, store, key_resolution, report_date, accession, context_id, outcome, reason
        , outcome || '|' || coalesce(reason, '') as outcome_key
    from int_correction_application
    where field = 'extracted_industry'
)

, d as (
    select correction_id, accession, context_id, value_typed, heading_text_printed, heading_reading, not_industry_kind
        , value_before as industry_text, value_vs_heading, is_withdrawal
    from int_correction_industry
)

, n as (
    select accession, context_id
        , max(value) filter (where field = 'issuer') as issuer
        , max(value) filter (where field = 'instrument_text') as instrument
    from int_name_corrected
    group by 1, 2
)

select
    a.cik
    , a.report_date
    , a.store
    , a.key_resolution
    , a.accession
    , a.context_id
    , n.issuer
    , n.instrument
    , d.heading_text_printed as heading_printed
    , d.heading_reading
    , d.not_industry_kind
    , ic.industry_text
    , ic.industry_filled
    , d.value_typed as correction_value
    , d.value_vs_heading
    , a.outcome
    , a.reason
    , case
        when a.outcome_key <> 'no_op|held_for_owner' then null
        when d.is_withdrawal then 'The correction withdraws the printed industry "' || coalesce(d.industry_text, '') || '". Is the position to have no industry?'
        when d.heading_reading = 'not_industry' then 'The fund''s industry_heading rule reads the printed heading "' || d.heading_text_printed
            || '" as not an industry (' || d.not_industry_kind || '). Is "' || d.value_typed
            || '" to be the industry of the positions under it? Yes would be a change to that rule (its not_industry entry), not row corrections.'
        when d.industry_text is not null then 'The page prints "' || d.industry_text || '"; the correction says "' || d.value_typed
            || '". Which is the industry?'
        else 'No industry is printed above the row (' || coalesce(d.heading_reading, 'not read') || '); the correction says "' || d.value_typed
            || '". Is it to be the industry?'
      end as owner_question
    , a.correction_id
from a
left join d on d.correction_id = a.correction_id and d.accession = a.accession and d.context_id = a.context_id
left join n on n.accession = a.accession and n.context_id = a.context_id
left join int_industry_corrected ic on ic.accession = a.accession and ic.context_id = a.context_id
order by case when a.outcome_key = 'no_op|held_for_owner' then 0 else 1 end, a.cik, a.report_date, a.accession, a.context_id, a.correction_id
