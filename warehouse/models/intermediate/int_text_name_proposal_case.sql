-- Text slice L task L6 (2026-11-28), check (a): the proposal's OWN cases behave as stated. One row per usable proposal (run_id, unit_key,
-- run_order) that has at least one case. A match case must fit the pattern in full and every part the pattern names must equal the case's
-- text (a part the case does not list must be empty); a no_match case must not fit. Consistency with what the proposal says about itself:
-- not evidence that the cut is right.
-- n_match, n_match_ok, n_no_match, n_no_match_ok: counts of cases and of cases that behave.
with rule as (
    select run_id, unit_key, run_order, pattern, parts from {{ ref('int_text_name_proposal_rule') }} where usable
)

, case_row as (
    select
        r.run_id, r.unit_key, r.run_order, c.case_kind, c.case_index
        , regexp_full_match(c.label, r.pattern) as fits
        -- a no_match case has an empty parts_json: nullif keeps the JSON functions off it
        , coalesce({{ name_rule_part('c.label', 'r.pattern', 'r.parts', 'issuer') }}, '') = coalesce(json_extract_string(nullif(c.parts_json, ''), '$.issuer'), '')
            and coalesce({{ name_rule_part('c.label', 'r.pattern', 'r.parts', 'instrument_text') }}, '') = coalesce(json_extract_string(nullif(c.parts_json, ''), '$.instrument_text'), '')
            and coalesce({{ name_rule_part('c.label', 'r.pattern', 'r.parts', 'rate_text') }}, '') = coalesce(json_extract_string(nullif(c.parts_json, ''), '$.rate_text'), '')
            and coalesce({{ name_rule_part('c.label', 'r.pattern', 'r.parts', 'maturity_text') }}, '') = coalesce(json_extract_string(nullif(c.parts_json, ''), '$.maturity_text'), '') as parts_equal
    from rule r
    join {{ ref('text_name_proposed_case') }} c on c.run_id = r.run_id and c.unit_key = r.unit_key and c.run_order = r.run_order
)

select
    run_id, unit_key, run_order
    , count(*) filter (where case_kind = 'match') as n_match
    , count(*) filter (where case_kind = 'match' and fits and parts_equal) as n_match_ok
    , count(*) filter (where case_kind = 'no_match') as n_no_match
    , count(*) filter (where case_kind = 'no_match' and not fits) as n_no_match_ok
from case_row
group by 1, 2, 3
