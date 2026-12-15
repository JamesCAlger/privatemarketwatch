-- Slice 6 S5 (2026-12-15; plan S5 "unresolved rows", spec 2.4): one row per context the role reader left unresolved
-- (int_source_row.role unresolved) that no correction made a position (int_row_corrected). The rows behind int_unresolved_row_finding.
-- A row a correction promoted has a decided role (position) and is not here; the warning test baseline_int_source_row_unresolved still
-- counts it (it reads int_source_row alone).
--   group_id     the role reader's reason as an id (seed check_group, check unresolved_row), from int_source_row's own columns:
--                  fair_value_facts_disagree        rules 0 to 3 or 10 left it unresolved (its fair-value facts carry no single number)
--                  aggregate_label_with_term_fact   rules 4 and 5: an aggregate label on a row with a term fact
--                  subtotal_with_term_fact          rule 6: a subtotal row with a term fact
--                  two_scopes                       rule 7: two scopes name the row
--                  position_rules_conflict          no term fact and more than one fund rule position_without_term_fact matches
--                  scope_no_term_fact               rule 7, no term fact, not released
--                  no_term_fact                     rule 9, no term fact, not released
--                  other                            none of these: not in the seed, so test check_draft_findings_cover_detail fails
--   reason       int_source_row's reason text (it may hold counts; display only, never in an id or seen)
--   fair_value   the context's filed fair value (int_context_feature.fair_value), for the finding's size only. It is the number as
--                filed, not normalised (a fund in a foreign unit is in that unit); an aggregate row's fair value is a sum
-- Every row is listed whether or not its scope is the fund (a JV row is never published, as int_source_row decides).
-- Reads the role reader, the corrected row set and the filed context features only; no production value, id or file.
with promoted as (
    select accession, context_id from {{ ref('int_row_corrected') }}
)

select
    s.accession
    , s.context_id
    , s.cik
    , s.report_date
    , case
        when s.role_rule <= 3 or s.role_rule = 10 then 'fair_value_facts_disagree'
        when s.role_rule in (4, 5) then 'aggregate_label_with_term_fact'
        when s.role_rule = 6 then 'subtotal_with_term_fact'
        when s.held_for_two_scopes then 'two_scopes'
        when s.reason like '%fund rules position_without_term_fact match' then 'position_rules_conflict'
        when s.role_rule = 7 then 'scope_no_term_fact'
        when s.role_rule = 9 then 'no_term_fact'
        else 'other'
      end as group_id
    , s.role_rule
    , s.rule_id
    , s.reason
    , s.scope
    , cf.identifier_label
    , cf.fair_value
    , s.reason || ' | ' || coalesce(cf.identifier_label, '(no identifier)') || ' | ' || s.accession || ' ' || s.context_id as example
from {{ ref('int_source_row') }} s
left join {{ ref('int_context_feature') }} cf on cf.accession = s.accession and cf.context_id = s.context_id
where s.role = 'unresolved'
  and not exists (select 1 from promoted p where p.accession = s.accession and p.context_id = s.context_id)
